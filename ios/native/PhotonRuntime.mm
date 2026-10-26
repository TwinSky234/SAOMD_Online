#include "PhotonRuntime.h"
#include "PhotonClientRouteService.hpp"
#include "ScoutRoster.hpp"
#include "PhotonOwnership.hpp"
#include "PhotonPeerTeam.hpp"
#include "NativeFormationData.hpp"
#import "../backend/SAOCoopContract.h"
#include "frida-gum.h"
#include <array>
#include <atomic>
#include <unordered_map>
#include <unordered_set>
#include <vector>
#include <stdexcept>

namespace {
struct Runtime;
Runtime *installed=nullptr;
enum class Listen {BaseConstructor,ConnectReturn,DisconnectReturn,Destructor};
struct Tag {Runtime *runtime;Listen kind;};
struct Invocation {void *object;std::uint64_t generation;bool entered;};
using Constructor=void *(*)(void *,void *,const void *,const void *,std::uint8_t,std::uint8_t,std::uint8_t);
using Connect=bool (*)(void *,const void *,const void *,const void *,std::uint8_t);
using Region=bool (*)(void *,const void *);
using Properties=void (*)(void *,const void *);
using Publish=bool (*)(void *,const void *,bool);
using Actor=std::uint64_t (*)(void *,std::int32_t);
struct Runtime {
  struct Parent {void *network;bool town;};
  GumInterceptor *gum;std::uintptr_t image;void *routes=nullptr;
  SAOBackendClient *__strong client;SAOStartupLedger *__strong ledger;
  NSDictionary *__strong owner;NSDictionary *__strong identity;NSString *__strong enrollment;
  BOOL(^__strong proof)(void);const void *api;std::uint64_t local;
  std::vector<Parent> parents;std::unordered_map<void *,std::uint64_t> clients;
  std::unordered_map<std::uint32_t,std::uint32_t> ownedIDs;
  std::unordered_set<void *> denied;
  std::array<GumInvocationListener *,4> listeners{};std::array<Tag,4> tags{};
  std::vector<std::uintptr_t> replacements;std::atomic<unsigned> depth{0};unsigned connected=0,rejected=0;
  bool active=false;unsigned peerTeamsPublished=0;
  Constructor originalConstructor=nullptr;Connect originalConnect=nullptr;Region originalRegion=nullptr;
  Properties originalProperties=nullptr;Publish originalPublish=nullptr;Actor originalActor=nullptr;
  Runtime(GumInterceptor *g,std::uintptr_t b,SAOBackendClient *c,SAOStartupLedger *l,NSDictionary *id,
      NSDictionary *profile,NSArray *mapping,BOOL(^p)(void)):
    gum(g),image(b),client(c),ledger(l),identity([id copy]),proof([p copy]){
    owner=[[client existingPublicOwner:nil]copy];
    if(!SAOValidMultiplayerIdentity(identity,owner)||!proof())throw std::invalid_argument("Photon owner not ready");
    NSDictionary *state=[ledger snapshotForOwner:owner[@"player_id"]];enrollment=[state[@"enrollment"]copy];
    if(!enrollment||![state[@"original_registration"][@"player_id"]isEqual:owner[@"player_id"]])
      throw std::invalid_argument("Photon fresh enrollment unavailable");
    api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();if(!api)throw std::invalid_argument("Native API unavailable");
    local=saomd::scoutRead<std::uint64_t>(api,0x80);
    if(local!=[identity[@"native_user_id"]unsignedLongLongValue])
      throw std::invalid_argument("Fresh native profile/wire identity not hydrated");
    // A matching numeric UID alone cannot turn the offline unlocked roster into
    // backend ownership. Require the authenticated full roster and durable ID
    // mapping to match every actual native character before installing hooks.
    auto roster=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
    if(!SAOPhotonOwnedRoster(profile,mapping,owner,local,[identity[@"native_user_id"]unsignedIntValue],roster)||!sao_read_original_formation_witness(image))
      throw std::invalid_argument("Native owned roster/formation incomplete");
    for(const auto &character:roster){
      ownedIDs.emplace(character.master,character.id);
    }
    routes=sao_create_private_photon_clients(image);if(!routes)throw std::invalid_argument("SDK functions unavailable");
    g_object_ref(gum);
  }
  ~Runtime(){if(routes)sao_release_private_photon_clients(routes);g_object_unref(gum);}
  bool ready(){
    try{
    if(!NSThread.isMainThread||!active||!proof()||![[client existingPublicOwner:nil]isEqual:owner])return false;
    NSDictionary *s=[ledger snapshotForOwner:owner[@"player_id"]];
    if(![s[@"enrollment"]isEqual:enrollment]||![@[@"ACCOUNT_BOUND",@"COMPLETE"]containsObject:s[@"phase"]]||
      reinterpret_cast<void *(*)()>(image+0x3fbe0c)()!=api||saomd::scoutRead<std::uint64_t>(api,0x80)!=local)return false;
    auto roster=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
    if(roster.size()!=ownedIDs.size())return false;
    for(const auto &row:roster){auto at=ownedIDs.find(row.master);if(row.owner!=local||at==ownedIDs.end()||at->second!=row.id)return false;}
    return sao_read_original_formation_witness(image)!=nil;
    }catch(...){return false;}
  }
  bool publishSelectedTeam(void *sdk){
    // Original10c8e4 writes the account UID into this local player's properties
    // before invoking SDK connect. Add the same ten v1 fields Android reads.
    // Town clients keep their existing profile path. No formation is selected
    // or edited here, and no remote peer is inserted into the owned roster.
    auto network=static_cast<unsigned char *>(sdk)-8;
    if(saomd::scoutRead<std::uintptr_t>(network,0)!=image+0x1193bf8)return true;
    try{
      auto roster=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
      auto state=saomd::readNativeFormations(api,roster);auto team=saomd::selectedPhotonTeam(state,roster);
      auto player=reinterpret_cast<void *(*)(void *)>(image+0x7905c4)(sdk);
      if(!player||saomd::scoutRead<void *>(player,0x80)!=sdk)return false;
      auto source=reinterpret_cast<const void *(*)(const void *)>(image+0x79fa38)(player);
      saomd::PhotonTableFunctions tables{reinterpret_cast<void *(*)(void *,const void *)>(image+0x772f1c),reinterpret_cast<void (*)(void *)>(image+0x772e7c)};
      saomd::PhotonRoomFunctions functions{reinterpret_cast<saomd::PhotonRoomKey(*)(const char *)>(image+0x7766f8),reinterpret_cast<void (*)(void *)>(image+0x773ccc),
        reinterpret_cast<void *(*)(void *,const void *,std::uint8_t,std::uint8_t,unsigned,const int *,bool)>(image+0x7738a0),reinterpret_cast<void (*)(void *)>(image+0x773a40),
        reinterpret_cast<void (*)(void *,const void *,const void *)>(image+0x773214),reinterpret_cast<const void *(*)(const void *,const char *const *)>(image+0x385608),
        reinterpret_cast<const std::uint64_t *(*)(const void *)>(image+0x10d630)};
      saomd::PhotonPeerProperties properties(tables,functions,source,team);if(!properties.valid()||!ready())return false;
      reinterpret_cast<void (*)(void *,const void *)>(image+0x79a8e0)(player,properties.data());
      saomd::PhotonPeerTeam stored;
      if(!saomd::readPhotonPeerTeam(functions,source,local,stored))return false;
      for(unsigned i=0;i<3;++i){auto a=team.characters[i],b=stored.characters[i];if(a.id!=b.id||a.master!=b.master||a.level!=b.level)return false;}
      ++peerTeamsPublished;return true;
    }catch(...){return false;}
  }
  std::uint64_t token(void *c){auto at=clients.find(c);return at==clients.end()?0:at->second;}
  void retire(void *c,std::uint64_t n){if(token(c)==n)clients.erase(c);denied.erase(c);}
  void rollback(){
    active=false;gum_interceptor_begin_transaction(gum);
    for(auto offset:replacements)gum_interceptor_revert(gum,reinterpret_cast<void *>(image+offset));
    for(auto &listener:listeners)if(listener)gum_interceptor_detach(gum,listener);
    gum_interceptor_end_transaction(gum);
    for(auto &listener:listeners)if(listener){g_object_unref(listener);listener=nullptr;}
    replacements.clear();
  }
};
struct Depth {Runtime *r;explicit Depth(Runtime *v):r(v){++r->depth;}~Depth(){--r->depth;}};
Runtime *replacement(){
  auto context=gum_interceptor_get_current_invocation();
  return context?static_cast<Runtime *>(gum_invocation_context_get_replacement_data(context)):nullptr;
}
std::uintptr_t caller(){auto context=gum_interceptor_get_current_invocation();return context?reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(context)):0;}

void *construct(void *self,void *listener,const void *app,const void *version,std::uint8_t protocol,std::uint8_t serialization,std::uint8_t autoLobby){
  auto r=replacement();Depth depth(r);auto address=caller();std::uint64_t generation=0;
  bool scoped=NSThread.isMainThread&&!r->parents.empty()&&r->parents.back().network==listener&&
    static_cast<unsigned char *>(self)==static_cast<unsigned char *>(listener)+8&&address==r->image+0x10c798;
  if(scoped){
    r->denied.insert(self); // Construction may continue, but connect stays blocked on any failed preflight.
    if(r->ready()){
      generation=sao_bind_private_photon_client(r->routes,self,listener,address,r->identity,r->owner,r->parents.back().town,true,true);
      void *privateApp=nullptr,*privateVersion=nullptr;
      if(generation&&sao_route_photon_constructor(r->routes,self,generation,address,&privateApp,&privateVersion)==1){
        r->clients.emplace(self,generation);r->denied.erase(self);app=privateApp;version=privateVersion;
      }else ++r->rejected;
    }
  }
  auto result=r->originalConstructor(self,listener,app,version,protocol,serialization,autoLobby);
  if(generation)sao_observe_photon_constructor_return(r->routes,self,generation);
  return result;
}
bool connect(void *self,const void *auth,const void *nickname,const void *server,std::uint8_t type){
  auto r=replacement();Depth depth(r);auto generation=NSThread.isMainThread?r->token(self):0;
  if(NSThread.isMainThread&&r->denied.count(self))return false;
  if(!generation)return r->originalConnect(self,auth,nickname,server,type);
  if(!r->ready())return false;
  saomd::PhotonRoute::ConnectArguments args{};
  int decision=sao_route_photon_connect(r->routes,self,caller(),&args);
  if(decision!=1){++r->rejected;return false;}
  if(!r->publishSelectedTeam(self)){
    ++r->rejected;
    // The route is already Connecting. Retire that attempted transition just
    // as for an SDK rejection, so correcting the team permits a later retry.
    sao_observe_photon_client_return(r->routes,self,generation,0,false);return false;
  }
  bool accepted=r->originalConnect(self,args.authentication,args.nickname,args.nameServer,args.serverType);
  sao_observe_photon_client_return(r->routes,self,generation,0,accepted);return accepted;
}
bool region(void *self,const void *name){
  auto r=replacement();Depth depth(r);
  if(!NSThread.isMainThread||!r->token(self))return r->originalRegion(self,name);
  if(!r->ready())return false;void *selected=nullptr;
  if(sao_route_photon_region(r->routes,self,caller(),&selected)!=1){++r->rejected;return false;}
  return r->originalRegion(self,selected);
}
void properties(void *network,const void *table){
  auto r=replacement();Depth depth(r);auto client=static_cast<unsigned char *>(network)+8;
  auto generation=NSThread.isMainThread?r->token(client):0;
  if(!generation){r->originalProperties(network,table);return;}
  if(!r->ready())return;
  const void *translated=nullptr;void *handle=nullptr;unsigned slot=0;
  int result=sao_prepare_private_party_properties(r->routes,client,generation,r->identity,r->owner,table,r->image,r->image+0x38545c,
    ^BOOL{return r->ready();},&translated,&handle,&slot);
  if(result<0){++r->rejected;return;}
  try{r->originalProperties(network,translated);}catch(...){sao_release_private_party_properties(handle);throw;}
  sao_release_private_party_properties(handle);
}
bool publish(void *room,const void *table,bool forward){
  auto r=replacement();Depth depth(r);auto address=caller();
  if(!NSThread.isMainThread||address!=r->image+0x3869b8)return r->originalPublish(room,table,forward);
  if(!r->ready())return false;
  for(const auto &entry:r->clients){
    auto client=entry.first;auto network=static_cast<unsigned char *>(client)-8;
    if(saomd::scoutRead<std::uintptr_t>(network,0)!=r->image+0x1193bf8||network[0x298]!=5)continue;
    if(reinterpret_cast<const void *(*)(const void *)>(r->image+0x7904e0)(client)!=room)continue;
    const void *translated=nullptr;void *handle=nullptr;unsigned slot=0;
    int result=sao_prepare_private_party_publish(r->routes,client,entry.second,r->identity,r->owner,room,table,r->image,address,
      ^BOOL{return r->ready();},&translated,&handle,&slot);
    if(result<0){++r->rejected;return false;}
    bool accepted=false;
    try{accepted=r->originalPublish(room,translated,forward);}catch(...){sao_release_private_party_properties(handle);throw;}
    sao_release_private_party_properties(handle);return accepted;
  }
  ++r->rejected;return false;
}
std::uint64_t actor(void *network,std::int32_t number){
  auto r=replacement();Depth depth(r);auto address=caller();
  auto value=r->originalActor(network,number);auto client=static_cast<unsigned char *>(network)+8;
  auto generation=NSThread.isMainThread?r->token(client):0;
  if(!generation||address!=r->image+0x38a9b0)return value;
  if(!r->ready())return 0;
  std::uint64_t translated=value;
  int result=sao_translate_private_party_actor(r->routes,client,generation,r->identity,r->owner,r->image,r->image+0x10d8c8,address,value,&translated);
  if(result<0){++r->rejected;return 0;}return translated;
}
void entered(GumInvocationContext *ctx,gpointer data){
  auto tag=static_cast<Tag *>(data);auto r=tag->runtime;
  auto invocation=static_cast<Invocation *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(Invocation)));*invocation={};
  if(!NSThread.isMainThread)return;
  invocation->entered=true;++r->depth;auto object=gum_invocation_context_get_nth_argument(ctx,0);
  invocation->object=object;
  if(tag->kind==Listen::BaseConstructor){
    auto address=reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(ctx));
    if(address!=r->image+0x384604&&address!=r->image+0x36bd0)return;
    r->parents.push_back({object,address==r->image+0x36bd0});invocation->generation=1;
  }else if(tag->kind==Listen::Destructor){
    invocation->generation=sao_observe_photon_client_destructing(r->routes,object,r->image+0x790a34);
  }else{
    invocation->object=static_cast<unsigned char *>(object)+8;invocation->generation=r->token(invocation->object);
    // Observe the actual native listener error, never an HTTP directory result.
    if(invocation->generation){
      auto status=static_cast<std::int32_t>(reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_nth_argument(ctx,1)));
      if(tag->kind==Listen::ConnectReturn){
        if(sao_observe_photon_client_return(r->routes,invocation->object,invocation->generation,1,status)&&status==0)++r->connected;
      }else sao_observe_photon_client_return(r->routes,invocation->object,invocation->generation,2,0);
    }
  }
}
void left(GumInvocationContext *ctx,gpointer data){
  auto tag=static_cast<Tag *>(data);auto r=tag->runtime;
  auto invocation=static_cast<Invocation *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(Invocation)));
  if(!invocation->entered)return;
  if(tag->kind==Listen::BaseConstructor&&invocation->generation){
    if(!r->parents.empty()&&r->parents.back().network==invocation->object)r->parents.pop_back();
  }else if(tag->kind==Listen::Destructor){
    if(invocation->generation&&sao_observe_photon_client_destructed(r->routes,invocation->object,invocation->generation))
      r->retire(invocation->object,invocation->generation);
    else r->denied.erase(invocation->object);
  }
  --r->depth;
}
template<class F>void replace(Runtime *r,std::uintptr_t offset,F callback,F &original){
  GumReplaceOptions options{};options.replacement_data=r;gpointer trampoline=nullptr;
  auto result=gum_interceptor_replace(r->gum,reinterpret_cast<void *>(r->image+offset),reinterpret_cast<void *>(callback),&trampoline,&options);
  if(result!=GUM_REPLACE_OK)throw std::runtime_error("Required signed replacement unavailable");
  r->replacements.push_back(offset);
  if(!trampoline)throw std::runtime_error("Original signed trampoline unavailable");
  original=reinterpret_cast<F>(trampoline);
}
}
extern "C" void *sao_install_photon_runtime(void *interceptor,uintptr_t image,SAOBackendClient *client,
    SAOStartupLedger *ledger,NSDictionary *identity,NSDictionary *profile,NSArray *mapping,BOOL(^ready)(void)){
  if(!interceptor||!image||!client||!ledger||!identity||![profile isKindOfClass:NSDictionary.class]||
    ![profile[@"player"]isKindOfClass:NSDictionary.class]||![mapping isKindOfClass:NSArray.class]||!ready||!NSThread.isMainThread||installed)return nullptr;
  Runtime *r=nullptr;
  try{
    r=new Runtime(static_cast<GumInterceptor *>(interceptor),image,client,ledger,identity,profile,mapping,ready);
    r->replacements.reserve(6);
    gum_interceptor_begin_transaction(r->gum);
    try{
      replace(r,0x790650,construct,r->originalConstructor);replace(r,0x790dac,connect,r->originalConnect);
      replace(r,0x7925d8,region,r->originalRegion);replace(r,0x38545c,properties,r->originalProperties);
      replace(r,0x79ad3c,publish,r->originalPublish);replace(r,0x10d8c8,actor,r->originalActor);
      const std::uintptr_t offsets[]={0x10c6e8,0x10dab0,0x10db98,0x790a34};
      for(unsigned i=0;i<4;++i){
        r->tags[i]={r,static_cast<Listen>(i)};r->listeners[i]=gum_make_call_listener(entered,left,&r->tags[i],nullptr);
        if(!r->listeners[i]||gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+offsets[i]),r->listeners[i],nullptr)!=GUM_ATTACH_OK)
          throw std::runtime_error("Required signed listener unavailable");
      }
    }catch(...){
      // Revert the queued partial install BEFORE committing the transaction.
      // No other native thread may observe a half-installed route dispatcher.
      for(auto offset:r->replacements)gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+offset));
      for(auto listener:r->listeners)if(listener)gum_interceptor_detach(r->gum,listener);
      gum_interceptor_end_transaction(r->gum);throw;
    }
    gum_interceptor_end_transaction(r->gum);r->active=true;installed=r;return r;
  }catch(...){if(r){r->rollback();delete r;}return nullptr;}
}
extern "C" BOOL sao_uninstall_photon_runtime(void *runtime){
  auto r=static_cast<Runtime *>(runtime);
  if(!r||r!=installed||!NSThread.isMainThread||r->depth.load()||!r->parents.empty()||!r->clients.empty()||!r->denied.empty())return NO;
  r->rollback();if(!gum_interceptor_flush(r->gum))return NO;installed=nullptr;delete r;return YES;
}
extern "C" NSDictionary *sao_photon_runtime_status(void *runtime){
  auto r=static_cast<Runtime *>(runtime);if(!r||r!=installed||!NSThread.isMainThread)return nil;
  return @{@"hooks_installed":@(r->active),@"hook_count":@10,@"native_clients":@(r->clients.size()),
    @"native_connect_successes":@(r->connected),@"rejected_calls":@(r->rejected),
    @"peer_team_publications":@(r->peerTeamsPublished),@"peer_profile_consumer_installed":@NO,
    @"battle_packet_hooks_installed":@NO,@"native_and_wire_uid_equal":@(r->local==[r->identity[@"native_user_id"]unsignedLongLongValue]),
    @"startup_driver_hooks_installed":@NO,@"live_battle_verified":@NO};
}
