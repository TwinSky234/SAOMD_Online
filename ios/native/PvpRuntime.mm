#include "PvpRuntime.h"
#include "ExternalAssetRuntime.h"
#include "NativeCallback.hpp"
#include "ScoutRoster.hpp"
#include "NativeJSON.hpp"
#include "NativeFormationData.hpp"
#include "NativeUserInfo.hpp"
#include "PhotonDiagnosticText.hpp"
#include "PhotonPeerRequest.hpp"
#include "PhotonTownSnapshot.hpp"
#include "frida-gum.h"
#import "../backend/SAOBackendClient.h"
#import <dispatch/dispatch.h>
#include <algorithm>
#include <array>
#include <cmath>
#include <cstring>
#include <memory>

namespace {
struct PvpRequestSite {
 std::uintptr_t entry,callbackTable;
 bool npcProfile;
};
constexpr std::array<PvpRequestSite,5> pvpRequestSites{{
 {0x1e0a94,0x11bde98,false}, // matchingPvp
 {0x1e0a98,0x11bdf18,false}, // updateMatchingPvp
 {0x1e0a9c,0x11bdf98,false}, // cancelMatchingPvp
 {0x1e0aa0,0x11be018,true},  // fetchPvpNpcProfile
 {0x1e0aa4,0x11be098,false}, // availablePvp
}};
std::uintptr_t pvpImage=0;
unsigned pvpHooks=0,pvpUnavailableReplies=0,pvpRejectedCallbacks=0;
int pvpHookError=0;

using SelectPeriodPanel=void(*)(void *,std::uint32_t,std::uintptr_t);
SelectPeriodPanel originalSelectPanel=nullptr;
constexpr std::uintptr_t periodSceneVtable=0x10c0850;
constexpr std::uintptr_t multiSelectionVtable=0x10c7728;
constexpr std::uintptr_t pvpTopVtable=0x1155da8;
constexpr std::uintptr_t pvpMatchingVtable=0x125c550;
constexpr std::uint32_t fourthBulletOfBullets=460401;
constexpr unsigned crownsPerRank=3;
constexpr std::uint32_t multiSelectionTag=0x32b;
constexpr std::uint32_t pvpTopTag=0x32c;
constexpr std::uint32_t pvpMatchingTag=0x32d;
unsigned pvpSelectionRestored=0,pvpSelectionUnavailable=0;
unsigned pvpTopRestored=0,pvpTopUnavailable=0;
int pvpSelectionHook=-999;
SAOBackendClient *__strong pvpBackend;
constexpr std::uint32_t battleQuest=4604001;
constexpr std::uint8_t battleDifficulty=2;
void *launchingScene=nullptr;
unsigned pvpSearches=0,pvpPairs=0,pvpSearchFailures=0,pvpRoomReports=0,pvpDepartures=0;
unsigned pvpAvailabilityRequests=0,pvpAvailabilityAcknowledgements=0;
std::uint32_t pvpLastUnavailableSite=0,pvpLastUnavailableStatus=0;
unsigned pvpSaveObservations=0;
unsigned pvpResultDeliveries=0,pvpResultFailures=0,pvpResultRequests=0;
unsigned pvpRankRefreshes=0,pvpExpCompletions=0;
std::uint64_t pvpRankRefreshGeneration=0;
bool pvpScoreCrownHook=false,pvpLobbyCrownHook=false,pvpExpShowHook=false,pvpSkillOrderHook=false;
unsigned pvpSkillReorders=0;
using FinishExp=void(*)(void *);
FinishExp originalFinishExp=nullptr;
NSDictionary *__strong pvpLastSave;
NSString *__strong pvpResultEvidenceStatus;
GumInvocationListener *pvpSaveListener=nullptr;
std::array<GumInvocationListener *,4> pvpUiListeners{};
bool pvpSoloSaveObserved=false,pvpMultiSaveObserved=false;

struct Battle {
 SAOBackendClient *__strong client;
 NSDictionary *__strong owner;
 NSUUID *__strong session;
 void *scene;
 std::uint64_t local,peer=0;
 std::uint32_t ticket=0;
 unsigned localRank=1,localStars=0,peerRank=1;
 std::string key,name;
 NSTimeInterval expires, nextRoomReport=0;
 bool host=false, boardDelivered=false, roomReported=false, reportPending=false;
 const void *network=nullptr;
 std::shared_ptr<saomd::NativeCallback> matchReply;
 NSDictionary *__strong resultEvidence=nil,*__strong settledResult=nil;
 saomd::PhotonPeerTeam peerTeam;
 NSTimeInterval completedAt=0;
 bool resultPending=false,localAlive=false;
 void *nativeResult=nullptr,*finishedExpLayer=nullptr;

 Battle(SAOBackendClient *c,NSDictionary *o,void *s,std::uint64_t uid,
        std::shared_ptr<saomd::NativeCallback> reply):
    client(c),owner(o),session(NSUUID.UUID),scene(s),local(uid),
    expires(NSProcessInfo.processInfo.systemUptime+23),matchReply(std::move(reply)){
  reinterpret_cast<void(*)(void *)>(pvpImage+0xb6a9a4)(scene);
 }
 ~Battle(){reinterpret_cast<void(*)(void *)>(pvpImage+0xb6a9b4)(scene);}
};
std::shared_ptr<Battle> activeBattle;
std::shared_ptr<Battle> resultBattle;

bool integer(id value,uint64_t min,uint64_t max);
bool boolean(id value);

bool isFourthBulletOfBullets() {
 auto state=reinterpret_cast<unsigned char *(*)()>(pvpImage+0x10b3c)();
 auto eventId=reinterpret_cast<std::uint32_t (*)(const void *)>(pvpImage+0x900c);
 return state&&eventId(state+0x88)==fourthBulletOfBullets;
}

bool samePlayer(SAOBackendClient *client,NSDictionary *owner,uint64_t userID) {
 if(!owner||userID<100000000||userID>INT32_MAX||![[client existingPublicOwner:nil]isEqual:owner])return false;
 auto api=reinterpret_cast<void *(*)()>(pvpImage+0x3fbe0c)();
 return api&&saomd::scoutRead<uint64_t>(api,0x80)==userID;
}

const void *apiNow(){return reinterpret_cast<void *(*)()>(pvpImage+0x3fbe0c)();}
bool ownsBattle(const Battle &battle) {
 return samePlayer(battle.client,battle.owner,battle.local);
}

bool applyBoBRank(const void *api,unsigned rank,unsigned stars) {
 auto findEvent=reinterpret_cast<unsigned char *(*)(const void *,std::uint32_t)>(pvpImage+0x40a6a8);
 auto event=findEvent(api,fourthBulletOfBullets);
 if(!event||saomd::scoutRead<std::uint32_t>(event,8)!=fourthBulletOfBullets)return false;
 std::memcpy(event+0xdc,&rank,sizeof(rank));
 std::memcpy(event+0xe4,&stars,sizeof(stars));
 return true;
}

void refreshLobbyRank(void *scene,void *panel) {
 auto client=pvpBackend;
 auto api=apiNow();
 if(!client||!api)return;
 auto owner=[client existingPublicOwner:nil];
 auto uid=saomd::scoutRead<std::uint64_t>(api,0x80);
 if(!samePlayer(client,owner,uid))return;
 auto battle=resultBattle;
 if(battle&&battle->local==uid&&battle->settledResult&&ownsBattle(*battle))
  applyBoBRank(api,[battle->settledResult[@"pvp_rank"] unsignedIntValue],[battle->settledResult[@"star"] unsignedIntValue]);
 const auto generation=++pvpRankRefreshGeneration;
 reinterpret_cast<void(*)(void *)>(pvpImage+0xb6a9a4)(scene);
 const std::shared_ptr<void> sceneRef(scene,[](void *value){
  reinterpret_cast<void(*)(void *)>(pvpImage+0xb6a9b4)(value);
 });
 [client requestFourthBoB:@"rank" session:NSUUID.UUID completion:^(NSDictionary *reply,NSError *error){
  if(error||generation!=pvpRankRefreshGeneration||api!=apiNow()||!samePlayer(client,owner,uid)||
     !isFourthBulletOfBullets()||![reply[@"protocol"]isEqual:@1]||
     ![reply[@"event_id"]isEqual:@(fourthBulletOfBullets)]||![reply[@"user_id"]isEqual:@(uid)]||
     !integer(reply[@"pvp_rank"],1,100)||!integer(reply[@"star"],0,crownsPerRank-1))return;
  auto retainedScene=sceneRef.get();
  if(saomd::scoutRead<std::uint32_t>(retainedScene,0x318)!=pvpTopTag||
     reinterpret_cast<void *(*)(void *,std::uint32_t)>(pvpImage+0x9f57ac)(retainedScene,pvpTopTag)!=panel||
     !saomd::scoutRead<std::uint8_t>(panel,0x211))return;
  if(applyBoBRank(api,[reply[@"pvp_rank"] unsignedIntValue],[reply[@"star"] unsignedIntValue])){
   reinterpret_cast<void(*)(void *)>(pvpImage+0x2c5c54)(panel);
   ++pvpRankRefreshes;
  }
 }];
}

void observeBattleSave(GumInvocationContext *context,gpointer) {
 if(!NSThread.isMainThread||!sao_pvp_is_battle_result_context(pvpImage))return;
 const auto caller=reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(context))-pvpImage;
 if(caller!=0x19d0c&&caller!=0x19d1c)return;
 auto battle=activeBattle;
 auto api=gum_invocation_context_get_nth_argument(context,0);
 auto body=static_cast<const saomd::NativeValueMap *>(gum_invocation_context_get_nth_argument(context,1));
 if(!battle||!battle->boardDelivered||!battle->network||!api||api!=apiNow()||!body||!ownsBattle(*battle))return;
 try{
  auto fields=saomd::nativeJSONDictionary(*body);
  const bool multi=caller==0x19d1c;
  NSMutableDictionary *evidence=[@{@"route":multi?@"quest/multi/save":@"quest/save",
     @"host":@(battle->host),@"room_reported":@(battle->roomReported)} mutableCopy];
  for(NSString *key in @[@"quest_clear",@"elapsed_time",@"limit_time",@"dead_count",@"last_stage_id",@"mode",
     @"enemy_damage_amount",@"player_damage_amount",@"is_crash",@"is_resume"]){
   id value=fields[key];
   if([value isKindOfClass:NSNumber.class]&&std::isfinite([value doubleValue]))evidence[key]=value;
  }
  for(NSString *key in @[@"room_user_id_list_on_clear",@"cooperative_party",@"player_exist",@"stage_status"]){
   id value=fields[key];
   if([value isKindOfClass:NSArray.class])evidence[[key stringByAppendingString:@"_count"]]=@([value count]);
  }
  if([fields[@"player_exist"] isKindOfClass:NSArray.class]){
   for(id participant in fields[@"player_exist"]){
    if(![participant isKindOfClass:NSDictionary.class])continue;
    id user=participant[@"user_id"];
    NSString *slot=[user isEqual:@(battle->local)]?@"local":[user isEqual:@(battle->peer)]?@"opponent":nil;
    if(!slot)continue;
    NSMutableDictionary *observed=[NSMutableDictionary dictionary];
    for(NSString *key in @[@"status",@"is_last_attack",@"enemy_damage_amount",@"player_damage_amount",@"parry_count"]){
     id value=participant[key];
     if([value isKindOfClass:NSNumber.class]&&std::isfinite([value doubleValue]))observed[key]=value;
    }
    evidence[slot]=observed;
   }
  }
  ++pvpSaveObservations;
  pvpLastSave=[evidence copy];
  if(battle->resultEvidence)return;
  pvpResultEvidenceStatus=@"ineligible-clear";
  if(!multi||![evidence[@"quest_clear"] isEqual:@1]||
     ![evidence[@"mode"] isEqual:@2]||![evidence[@"last_stage_id"] isEqual:@460400102]||
     ![evidence[@"is_crash"] isEqual:@0]||![evidence[@"is_resume"] isEqual:@NO])return;
  pvpResultEvidenceStatus=@"invalid-clear-roster";
  auto roster=fields[@"room_user_id_list_on_clear"];
  if(![roster isKindOfClass:NSArray.class]||[roster count]!=2||
     ![roster containsObject:@(battle->local)]||![roster containsObject:@(battle->peer)]||
     ![evidence[@"player_exist_count"] isEqual:@2]||![evidence[@"stage_status_count"] isEqual:@2])return;
  pvpResultEvidenceStatus=@"invalid-battle-stats";
  auto local=evidence[@"local"],peer=evidence[@"opponent"];
  auto dealt=local[@"enemy_damage_amount"],opponentDealt=peer[@"enemy_damage_amount"];
  auto elapsed=[evidence[@"elapsed_time"] doubleValue];
  if(!integer(dealt,0,INT32_MAX)||!integer(opponentDealt,0,INT32_MAX)||elapsed<0.001||elapsed>900)return;
  // The original one-on-one BoB HUD uses this getter for both players. The
  // save's player_exist rows omit damage taken, but this getter reads both
  // counters directly, applies the native coefficients and clamps at zero.
  auto gameplay=reinterpret_cast<const void *(*)()>(pvpImage+0x10b3c)();
  if(!gameplay)return;
  auto damage=reinterpret_cast<uint64_t(*)(const void *,uint64_t)>(pvpImage+0x21b5c);
  if(damage(gameplay,battle->local)!=[dealt unsignedLongLongValue]||
     damage(gameplay,battle->peer)!=[opponentDealt unsignedLongLongValue])return;
  auto score=reinterpret_cast<uint64_t(*)(const void *,uint64_t)>(pvpImage+0x21d94);
  const auto localScore=score(gameplay,battle->local),opponentScore=score(gameplay,battle->peer);
  if(localScore>INT32_MAX||opponentScore>INT32_MAX)return;
  evidence[@"native_score"]=@(localScore);
  evidence[@"opponent_native_score"]=@(opponentScore);
  pvpLastSave=[evidence copy];
  battle->localAlive=[local[@"status"] isEqual:@1];
  battle->resultEvidence=@{@"id":@(battle->ticket),@"room_key":@(battle->key.c_str()),
      @"stage_id":evidence[@"last_stage_id"],@"elapsed_ms":@(std::llround(elapsed*1000)),
      @"native_score":@(localScore),@"opponent_native_score":@(opponentScore)};
  resultBattle=battle;
  battle->completedAt=NSProcessInfo.processInfo.systemUptime;
  pvpResultEvidenceStatus=@"ready";
 }catch(...){++pvpRejectedCallbacks;}
}
bool waitingScene(const Battle &battle) {
 if(!isFourthBulletOfBullets()||!ownsBattle(battle)||
    saomd::scoutRead<std::uint32_t>(battle.scene,0x318)!=pvpMatchingTag)return false;
 auto panel=reinterpret_cast<void *(*)(void *,std::uint32_t)>(pvpImage+0x9f57ac)(battle.scene,pvpMatchingTag);
 return panel&&saomd::scoutRead<std::uint8_t>(panel,0x211);
}
bool prepareMatchingPanel(void *scene) {
 auto child=reinterpret_cast<void *(*)(void *,std::uint32_t)>(pvpImage+0x9f57ac);
 auto panel=child(scene,pvpMatchingTag);
 if(!panel){
  if(!child(scene,0x320)||!sao_original_pvp_matching_resources_ready())return false;
  panel=reinterpret_cast<void *(*)()>(pvpImage+0xaea14)();
  if(!panel||saomd::scoutRead<std::uintptr_t>(panel,0)!=pvpImage+pvpMatchingVtable)return false;
  reinterpret_cast<void (*)(void *,bool)>(pvpImage+0x9f5438)(panel,false);
  reinterpret_cast<void (*)(void *,void *,std::int32_t,std::uint32_t)>(pvpImage+0x9f612c)(scene,panel,0,pvpMatchingTag);
 }
 return child(scene,pvpMatchingTag)==panel&&saomd::scoutRead<std::uintptr_t>(panel,0)==pvpImage+pvpMatchingVtable;
}
bool joinedReservedRoom(const Battle &battle,const void *network) {
 auto sdk=static_cast<const unsigned char *>(network)+8;
 auto room=saomd::scoutRead<const unsigned char *>(sdk,0xd0);
 return room&&saomd::scoutRead<std::uint32_t>(sdk,0x1b0)==15&&
   saomd::scoutRead<std::uint8_t>(network,0x298)==5&&
   saomd::originalPhotonErrorText(room+8)==battle.name;
}
bool arenaEntryAvailable(const Battle &battle,const void *api) {
 auto network=battle.network;
 return network&&sao_pvp_room_peer(network,battle.local)==battle.peer&&joinedReservedRoom(battle,network)&&
   saomd::admittedPhotonActor(network,battle.peer,battle.local)&&
   reinterpret_cast<const void *(*)(const void *,std::uint32_t,std::uint8_t)>(pvpImage+0x4004e8)(api,battleQuest,battleDifficulty);
}

void retire(std::shared_ptr<Battle> battle,NSString *action) {
 if(!battle||activeBattle!=battle)return;
 activeBattle.reset();
 if(ownsBattle(*battle))
  [battle->client requestFourthBoB:action session:battle->session completion:^(NSDictionary *,NSError *){}];
}
void failureReply(const saomd::NativeCallback &reply) {
 const saomd::NativeValueMap empty;
 reply.invoke<const saomd::NativeValueMap &,bool,std::int32_t>(empty,false,-1);
}
void boardReply(const Battle &battle,const saomd::NativeCallback &reply,unsigned status) {
 auto data=saomd::nativeJSONMap(@{@"data":@{
  @"id":@(battle.ticket),@"user_id":@(battle.local),@"pvp_rank":@(battle.localRank),@"status":@(status),
  @"room_name":@(battle.name.c_str()),@"room_key":@(battle.key.c_str()),@"master_event_id":@(fourthBulletOfBullets),
  @"quest_key":@(battleQuest),@"quest_level":@(battleDifficulty),
  @"opponent_user_id":@(status==1?0:battle.peer),@"opponent_pvp_rank":@(status==1?0:battle.peerRank)}});
 reply.invoke<const saomd::NativeValueMap &,bool,std::int32_t>(data.asMap(),true,200);
}

bool integer(id value,uint64_t min,uint64_t max) {
 return [value isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)value)!=CFBooleanGetTypeID()&&
  [value doubleValue]>=min&&[value doubleValue]<=max&&[value doubleValue]==[value unsignedLongLongValue];
}
bool boolean(id value) {
 return [value isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)value)==CFBooleanGetTypeID();
}
bool ownedResponse(const Battle &battle,NSDictionary *reply) {
 return [reply[@"protocol"]isEqual:@1]&&[reply[@"event_id"]isEqual:@460401]&&
   [reply[@"user_id"]isEqual:@(battle.local)];
}

bool resultContext(const std::shared_ptr<Battle> &battle,const void *api,const void *user) {
 return resultBattle==battle&&api==apiNow()&&saomd::scoutRead<const void *>(api,0x60)==user&&
   ownsBattle(*battle)&&sao_pvp_is_battle_result_context(pvpImage);
}

// GameApi's result callback transfers the object into its cache at key zero.
// A retry can reuse that pointer while the cache still owns it.
void *cachedResult(const void *api) {
 auto node=saomd::scoutRead<const void *>(api,0x50);
 for(unsigned i=0;node&&i<64;++i){
  if(!saomd::scoutRead<uint32_t>(node,0x20))return saomd::scoutRead<void *>(node,0x28);
  node=saomd::scoutRead<const void *>(node,0);
 }
 return nullptr;
}

std::shared_ptr<Battle> displayedBattleResult() {
 if(!NSThread.isMainThread||!sao_pvp_is_battle_result_context(pvpImage))return {};
 auto battle=resultBattle;
 auto api=apiNow();
 if(!battle||!api||!battle->nativeResult||!battle->settledResult||
    cachedResult(api)!=battle->nativeResult||!ownsBattle(*battle))return {};
 return battle;
}

std::uintptr_t nativeCaller(GumInvocationContext *ctx) {
 return reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(ctx))-pvpImage;
}

void useScoreCrownCount(GumInvocationContext *ctx,gpointer) {
 if(nativeCaller(ctx)==0xdef8c&&displayedBattleResult())
  gum_invocation_context_replace_return_value(ctx,GUINT_TO_POINTER(crownsPerRank));
}

void useLobbyCrownCount(GumInvocationContext *ctx,gpointer) {
 if(nativeCaller(ctx)!=0x2c637c||!NSThread.isMainThread||!isFourthBulletOfBullets()||!pvpBackend)return;
 auto api=apiNow();
 if(api&&samePlayer(pvpBackend,[pvpBackend existingPublicOwner:nil],saomd::scoutRead<std::uint64_t>(api,0x80)))
  gum_invocation_context_replace_nth_argument(ctx,1,GUINT_TO_POINTER(crownsPerRank));
}

bool isBoBExpLayer(const void *layer) {
 return layer&&saomd::scoutRead<std::uintptr_t>(layer,0)==pvpImage+0x1152fb0;
}

void finishBoBExp(void *layer) {
 auto battle=isBoBExpLayer(layer)?displayedBattleResult():nullptr;
 if(battle){
  if(battle->finishedExpLayer==layer)return;
  battle->finishedExpLayer=layer;
  ++pvpExpCompletions;
 }
 originalFinishExp(layer);
}

void rememberExpLayer(GumInvocationContext *ctx,gpointer) {
 auto layer=static_cast<void **>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(void *)));
 *layer=nativeCaller(ctx)==0x72e53c?gum_invocation_context_get_nth_argument(ctx,0):nullptr;
}

void revealBoBContinue(GumInvocationContext *ctx,gpointer) {
 auto layer=*static_cast<void **>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(void *)));
 if(!originalFinishExp||!isBoBExpLayer(layer))return;
 auto battle=displayedBattleResult();
 if(!battle)return;
 auto result=battle->nativeResult;
 if(!saomd::scoutRead<std::uint32_t>(result,0x80)&&!saomd::scoutRead<std::uint32_t>(result,0x84)&&
    saomd::scoutRead<const void *>(result,0x130)==saomd::scoutRead<const void *>(result,0x138))
  finishBoBExp(layer);
}

struct HudPoint {float x,y;};

template<typename Fn> Fn hudMethod(const void *node,std::size_t offset) {
 return saomd::scoutRead<Fn>(saomd::scoutRead<const void *>(node,0),offset);
}

void orderBoBSkillRows(GumInvocationContext *ctx,gpointer) {
 if(!sao_pvp_is_battle_result_context(pvpImage)||!activeBattle||!activeBattle->boardDelivered)return;
 auto widget=static_cast<unsigned char *>(gum_invocation_context_get_nth_argument(ctx,0));
 if(!widget||saomd::scoutRead<std::uintptr_t>(widget,0)!=pvpImage+0x11173c8)return;
 auto controller=reinterpret_cast<void *(*)()>(pvpImage+0x5407c0)();
 auto player=controller?reinterpret_cast<void *(*)(void *)>(pvpImage+0x54563c)(controller):nullptr;
 if(!player)return;

 // Native rows carry their original touch callbacks and skill slot numbers.
 // Move the row's UI and its animation anchor together. The same widget
 // resolves the locally controlled character on either player's device.
 constexpr std::array<std::size_t,6> nodes{{0x320,0x2d8,0x308,0x338,0x350,0x368}};
 using Parent=void *(*)(void *);
 using Position=const HudPoint &(*)(void *);
 using SetPosition=void(*)(void *,const HudPoint &);
 auto parentOf=[](void *node){return hudMethod<Parent>(node,0x238)(node);};
 std::array<std::array<void *,nodes.size()>,3> roots{};
 std::array<HudPoint,3> anchors{};
 std::array<unsigned,3> mp{};
 auto firstButton=saomd::scoutRead<void *>(widget,nodes.front());
 if(!firstButton)return;
 auto rowParent=parentOf(firstButton);
 if(!rowParent)return;
 for(unsigned slot=0;slot<anchors.size();++slot){
  anchors[slot]=saomd::scoutRead<HudPoint>(widget,0x2c0+8*slot);
  if(!std::isfinite(anchors[slot].x)||!std::isfinite(anchors[slot].y))return;
  auto skill=hudMethod<unsigned(*)(void *,unsigned)>(player,0x818)(player,slot);
  auto level=hudMethod<unsigned(*)(void *,unsigned)>(player,0x820)(player,slot);
  mp[slot]=skill&&level?hudMethod<unsigned(*)(void *,unsigned,bool)>(player,0x828)(player,slot,false):UINT32_MAX;
 }
 auto lanes=anchors;
 std::sort(lanes.begin(),lanes.end(),[](HudPoint a,HudPoint b){return a.y>b.y;});
 if(lanes[0].y==lanes[1].y||lanes[1].y==lanes[2].y)return;
 std::array<unsigned,3> order{0,1,2};
 std::sort(order.begin(),order.end(),[&](unsigned a,unsigned b){
  return mp[a]!=mp[b]?mp[a]<mp[b]:anchors[a].y>anchors[b].y;
 });
 if(anchors[order[0]].y==lanes[0].y&&anchors[order[1]].y==lanes[1].y)return;
 for(unsigned slot=0;slot<anchors.size();++slot){
  for(unsigned part=0;part<nodes.size();++part){
   auto node=saomd::scoutRead<void *>(widget,nodes[part]+8*slot);
   if(!node)continue;
   for(unsigned depth=0;depth<8;++depth){
    auto parent=parentOf(node);
    if(!parent) return;
    if(parent==rowParent)break;
    node=parent;
   }
   if(parentOf(node)!=rowParent)return;
   for(unsigned previous=0;previous<slot;++previous)
    if(std::find(roots[previous].begin(),roots[previous].end(),node)!=roots[previous].end())return;
   if(std::find(roots[slot].begin(),roots[slot].end(),node)==roots[slot].end())roots[slot][part]=node;
  }
 }
 for(unsigned lane=0;lane<lanes.size();++lane){
  const auto slot=order[lane];
  auto from=anchors[slot],to=lanes[lane];
  for(auto node:roots[slot]){
   if(!node)continue;
   auto point=hudMethod<Position>(node,0xa8)(node);
   point.x+=to.x-from.x;
   point.y+=to.y-from.y;
   hudMethod<SetPosition>(node,0x98)(node,point);
  }
  std::memcpy(widget+0x2c0+8*slot,&to,sizeof(to));
 }
 widget[0x380]=1; // Rebuild the native animations around the reordered lanes.
 ++pvpSkillReorders;
}

void *makeBattleResult(const Battle &battle,const void *api) {
 auto receipt=battle.settledResult;
 auto payload=saomd::nativeJSONMap(@{@"master_event_id":@(fourthBulletOfBullets),
   @"pvp_result":@{@"result":receipt[@"result"],@"score":receipt[@"score"],
   @"star":receipt[@"star"],@"pvp_rank":receipt[@"pvp_rank"],@"opponent_result":receipt[@"opponent_result"],
   @"opponent_score":receipt[@"opponent_score"],@"opponent_user_id":@(battle.peer)}});
 // The original solo PvP score layer also initializes the shared EXP layer.
 // Its first gauge calculation divides by the past user's rank threshold.
 // Carry the current player rank into both snapshots without awarding EXP.
 const auto player=saomd::readNativeUserInfo(api,reinterpret_cast<saomd::ScoutLevelGetter>(pvpImage+0xcc74));
 const int32_t rankFields[]={player.rank,player.rankPoint,std::max({1,player.rankPoint,player.necessaryRankPoint})};
 auto allocatorContext=saomd::scoutRead<void *>(reinterpret_cast<const void *>(pvpImage+0x1090538),0);
 auto result=reinterpret_cast<unsigned char *(*)(size_t,void *)>(pvpImage+0xdaf40c)(0x330,allocatorContext);
 if(!result)return nullptr;
 std::memset(result,0,0x330);
 reinterpret_cast<void(*)(void *)>(pvpImage+0x1e0d58)(result);
 auto put=[&](size_t offset,auto value){std::memcpy(result+offset,&value,sizeof(value));};
 put(0x60,battle.ticket);
 put(0x64,std::uint8_t{2}); // Original ResultScene multiplayer type.
 put(0x68,battleQuest);
 put(0x6c,battleDifficulty);
 put(0x70,static_cast<float>([battle.resultEvidence[@"elapsed_ms"]doubleValue]/1000));
 std::memcpy(result+0xc0,rankFields,sizeof(rankFields)); // past_user
 std::memcpy(result+0xf8,rankFields,sizeof(rankFields)); // after_user
 put(0x1b8,fourthBulletOfBullets);
 put(0x1e0,std::uint8_t{battle.localAlive}); // is_alive, independent of the BoB winner.
 try{
  reinterpret_cast<void(*)(void *,const saomd::NativeValueMap *)>(pvpImage+0x3fa3c8)(result,&payload.asMap());
 }catch(...){
  reinterpret_cast<void(*)(void *)>(pvpImage+0x3f9f60)(result);
  reinterpret_cast<void(*)(void *)>(pvpImage+0xdaf3d0)(result);
  throw;
 }
 return result;
}

void presentResult(Battle &battle,void *api,const saomd::NativeCallback &reply) {
 void *result=nullptr;
 try{
  result=cachedResult(api);
  if(result&&result!=battle.nativeResult)throw std::runtime_error("Other quest result is cached");
  if(!result)result=makeBattleResult(battle,api);
  if(!result)throw std::runtime_error("Unable to construct BoB result");
  if(!battle.nativeResult)applyBoBRank(api,battle.localRank,battle.localStars);
  battle.nativeResult=result;
  reply.invoke<void *,bool,const std::string &>(result,true,std::string());
  ++pvpResultDeliveries;
 }catch(...){
  ++pvpResultFailures;
  if(!result||result!=battle.nativeResult){
   try{reply.invoke<void *,bool,const std::string &>(nullptr,false,"Could not open the Bullet of Bullets result.");}catch(...){}
  }
 }
}

void requestResult(std::shared_ptr<Battle> battle,void *api,const void *user,
                   std::shared_ptr<saomd::NativeCallback> reply,NSTimeInterval deadline) {
 if(!resultContext(battle,api,user)){battle->resultPending=false;return;}
 [battle->client submitFourthBoBResult:battle->resultEvidence session:battle->session completion:^(NSDictionary *response,NSError *error){
  if(!resultContext(battle,api,user)){battle->resultPending=false;return;}
  const bool valid=!error&&ownedResponse(*battle,response);
  auto state=response[@"state"];
  auto evidence=battle->resultEvidence;
  const int score=[evidence[@"native_score"]intValue];
  const int peerScore=[evidence[@"opponent_native_score"]intValue];
  if(valid&&[state isEqual:@"settled"]&&
     [response[@"id"]isEqual:@(battle->ticket)]&&[response[@"room_key"]isEqual:@(battle->key.c_str())]&&
     [response[@"opponent_user_id"]isEqual:@(battle->peer)]&&
     [response[@"score"]isEqual:@(score)]&&[response[@"opponent_score"]isEqual:@(peerScore)]&&
     boolean(response[@"result"])&&boolean(response[@"opponent_result"])&&
     [response[@"result"]boolValue]==(score>peerScore)&&[response[@"opponent_result"]boolValue]==(peerScore>score)&&
     integer(response[@"pvp_rank"],1,100)&&integer(response[@"star"],0,crownsPerRank-1)){
   battle->settledResult=[response copy];
   battle->resultPending=false;
   presentResult(*battle,api,*reply);
   return;
  }
  if((error||(valid&&[state isEqual:@"waiting"]))&&NSProcessInfo.processInfo.systemUptime<deadline){
   dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{
    requestResult(battle,api,user,reply,deadline);
   });
   return;
  }
  battle->resultPending=false;
  ++pvpResultFailures;
  const std::string message=valid&&[state isEqual:@"disputed"]?
    "The two Bullet of Bullets scores did not agree. Rank was not changed.":
    "Still waiting for both Bullet of Bullets results.";
  try{reply->invoke<void *,bool,const std::string &>(nullptr,false,message);}catch(...){++pvpRejectedCallbacks;}
 }];
}

void search(std::shared_ptr<Battle> battle,NSString *action) {
 if(activeBattle!=battle)return;
 if(!waitingScene(*battle)){retire(battle,@"cancel");return;}
 [battle->client requestFourthBoB:action session:battle->session completion:^(NSDictionary *response,NSError *error){
  if(activeBattle!=battle){
   // An in-flight initial create can arrive after a local Back tap.
   if([action isEqual:@"match"]&&ownsBattle(*battle))
    [battle->client requestFourthBoB:@"cancel" session:battle->session completion:^(NSDictionary *,NSError *){}];
   return;
  }
  if(!waitingScene(*battle)){retire(battle,@"cancel");return;}
  try{
   bool valid=!error&&ownedResponse(*battle,response);
   id state=response[@"state"];
   bool wait=valid&&[state isEqual:@"waiting"];
   if(valid&&[state isEqual:@"paired"]){
    id peer=response[@"opponent_user_id"],ticket=response[@"id"],key=response[@"room_key"];
    id host=response[@"host"],ready=response[@"host_room_ready"];
    NSUUID *room=[key isKindOfClass:NSString.class]?[[NSUUID alloc]initWithUUIDString:key]:nil;
    if(room&&integer(peer,100000000,INT32_MAX)&&[peer unsignedLongLongValue]!=battle->local&&
       integer(ticket,1,INT32_MAX)&&boolean(host)&&boolean(ready)&&
       integer(response[@"pvp_rank"],1,100)&&integer(response[@"star"],0,crownsPerRank-1)){
     wait=![host boolValue]&&![ready boolValue];
     if(!wait&&NSProcessInfo.processInfo.systemUptime<battle->expires){
      if(saomd::scoutRead<const void *>(apiNow(),0xb8))throw std::runtime_error("Party already active");
      battle->peer=[peer unsignedLongLongValue];battle->ticket=[ticket unsignedIntValue];
      battle->host=[host boolValue];battle->key=room.UUIDString.lowercaseString.UTF8String;
      battle->localRank=[response[@"pvp_rank"] unsignedIntValue];
      battle->localStars=[response[@"star"] unsignedIntValue];
      if(integer(response[@"opponent_pvp_rank"],1,100))battle->peerRank=[response[@"opponent_pvp_rank"] unsignedIntValue];
      battle->name="bob-"+battle->key;
      battle->boardDelivered=true;++pvpPairs;
      auto reply=std::move(battle->matchReply);
      boardReply(*battle,*reply,battle->host?1:4);
      dispatch_after(dispatch_time(DISPATCH_TIME_NOW,35*NSEC_PER_SEC),dispatch_get_main_queue(),^{
       if(activeBattle!=battle)return;
       if(!battle->network||!joinedReservedRoom(*battle,battle->network)||
          !saomd::photonRoomPeerActor(battle->network,battle->peer,battle->local))
        retire(battle,@"cancel");
      });
      return;
     }
    }
   }
   if(wait&&NSProcessInfo.processInfo.systemUptime<battle->expires){
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{search(battle,@"poll");});
    return;
   }
  }catch(...){++pvpRejectedCallbacks;}
  ++pvpSearchFailures;
  auto reply=std::move(battle->matchReply);
  retire(battle,@"cancel");
  if(reply)try{failureReply(*reply);}catch(...){++pvpRejectedCallbacks;}
 }];
}

void selectPeriodPanel(void *scene,std::uint32_t tag,std::uintptr_t context) {
 if(!NSThread.isMainThread||!scene||saomd::scoutRead<std::uintptr_t>(scene,0)!=pvpImage+periodSceneVtable){
  originalSelectPanel(scene,tag,context);
  return;
 }
 if(activeBattle&&activeBattle->scene==scene&&tag!=pvpMatchingTag&&!activeBattle->boardDelivered)
  retire(activeBattle,@"cancel");
 if(tag==pvpMatchingTag&&isFourthBulletOfBullets()&&pvpBackend){
  if(activeBattle)return;
  try{
   if(!sao_read_original_formation_witness(pvpImage)||!prepareMatchingPanel(scene)){++pvpSearchFailures;return;}
   launchingScene=scene;
   originalSelectPanel(scene,tag,context);
  }catch(...){++pvpSearchFailures;}
  launchingScene=nullptr;
  return;
 }
 if(tag!=multiSelectionTag&&tag!=pvpTopTag){
  originalSelectPanel(scene,tag,context);
  return;
 }
 const bool top=tag==pvpTopTag;
 const auto vtable=pvpImage+(top?pvpTopVtable:multiSelectionVtable);
 auto &restored=top?pvpTopRestored:pvpSelectionRestored;
 auto &unavailable=top?pvpTopUnavailable:pvpSelectionUnavailable;
 const auto childForTag=reinterpret_cast<void *(*)(void *,std::uint32_t)>(pvpImage+0x9f57ac);
 auto child=childForTag(scene,tag);
 if(!child){
  // PeriodScene::init skips this child in the offline build. Reproduce only
  // its own create/hide/attach sequence and keep the other offline gates.
  try{
   if(isFourthBulletOfBullets()&&(top?sao_original_pvp_top_resources_ready():sao_original_pvp_selection_resources_ready())){
    // PeriodScene::init creates tag 0x32c with factory aadf4 at z-order 0,
    // and tag 0x32b with factory ab048 at z-order 700.
    auto panel=reinterpret_cast<void *(*)()>(pvpImage+(top?0xaadf4:0xab048))();
    if(panel&&saomd::scoutRead<std::uintptr_t>(panel,0)==vtable){
     reinterpret_cast<void (*)(void *,bool)>(pvpImage+0x9f5438)(panel,false);
     reinterpret_cast<void (*)(void *,void *,std::int32_t,std::uint32_t)>(pvpImage+0x9f612c)(scene,panel,top?0:700,tag);
     child=childForTag(scene,tag);
     if(child==panel)++restored;
    }
   }
  }catch(...){child=nullptr;}
 }
 if(!child||saomd::scoutRead<std::uintptr_t>(child,0)!=vtable){
  // The original function dereferences the target before deciding whether
  // to animate it. Keep the current panel when construction is unavailable.
  ++unavailable;
  return;
 }
 originalSelectPanel(scene,tag,context);
 if(top&&isFourthBulletOfBullets())refreshLobbyRank(scene,child);
}

void pvpRequest(void *driver,const std::string &uri,const std::string &,std::uint64_t uid,
                const saomd::NativeValueMap &body,const void *callback) {
 auto context=gum_interceptor_get_current_invocation();
 auto site=context?static_cast<const PvpRequestSite *>(gum_invocation_context_get_replacement_data(context)):nullptr;
 if(!site||!pvpImage||!NSThread.isMainThread)return;
 try{
  auto expected=reinterpret_cast<const void *>(pvpImage+site->callbackTable);
  auto reply=std::make_shared<saomd::NativeCallback>(callback,expected);
  auto closure=saomd::scoutRead<const void *>(callback,0x18);
  auto api=saomd::scoutRead<const void *>(closure,8);
  if(!api||api!=apiNow()){++pvpRejectedCallbacks;return;}
  auto caller=reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(context))-pvpImage;
  if(uid==saomd::scoutRead<uint64_t>(api,0x80)&&driver==saomd::scoutRead<const void *>(api,0x10)&&isFourthBulletOfBullets()){
   auto fields=saomd::nativeJSONDictionary(body);
   if([fields[@"master_event_id"]isEqual:@460401]){
    if(site->entry==0x1e0a94&&caller==0x41ad24&&uri=="pvp-board"&&launchingScene&&!activeBattle&&pvpBackend&&
       !saomd::scoutRead<const void *>(api,0xb8)){
     auto owner=[pvpBackend existingPublicOwner:nil];
     if(samePlayer(pvpBackend,owner,uid)){
      auto battle=std::make_shared<Battle>(pvpBackend,owner,launchingScene,uid,reply);
      resultBattle.reset();
      pvpResultEvidenceStatus=nil;
      activeBattle=battle;++pvpSearches;
      dispatch_async(dispatch_get_main_queue(),^{search(battle,@"match");});
      return;
     }
    }
    auto battle=activeBattle;
    if(battle&&uid==battle->local&&ownsBattle(*battle)){
     // The native Ready sequence asks for availability before the host advances the board to status 3.
     if(site->entry==0x1e0aa4&&caller==0x41b680&&uri=="pvp-board/available"){
      ++pvpAvailabilityRequests;
      dispatch_async(dispatch_get_main_queue(),^{
       if(activeBattle!=battle||api!=apiNow()||!ownsBattle(*battle))return;
       try{
        if(!arenaEntryAvailable(*battle,api)){failureReply(*reply);return;}
        const saomd::NativeValueMap empty;
        reply->invoke<const saomd::NativeValueMap &,bool,std::int32_t>(empty,true,200);
        ++pvpAvailabilityAcknowledgements;
       }catch(...){++pvpRejectedCallbacks;}
      });
      return;
     }
     bool update=site->entry==0x1e0a98&&caller==0x41b0cc&&battle->boardDelivered&&
       uri=="pvp-board/"+std::to_string(battle->ticket);
     if(update&&[fields[@"status"]isEqual:@2])retire(battle,@"cancel");
     if(site->entry==0x1e0a9c&&caller==0x41b294&&uri=="pvp-board/cancel-matching"){
      retire(battle,@"cancel");
      dispatch_async(dispatch_get_main_queue(),^{
       if(api==apiNow()&&ownsBattle(*battle))try{
        const saomd::NativeValueMap empty;
        reply->invoke<const saomd::NativeValueMap &,bool,std::int32_t>(empty,true,200);
       }catch(...){++pvpRejectedCallbacks;}
      });
      return;
     }
     if(update&&integer(fields[@"status"],0,UINT8_MAX))
      pvpLastUnavailableStatus=[fields[@"status"] unsignedIntValue];
     if(update&&battle->host&&battle->network&&[fields[@"status"]isEqual:@3]&&
        sao_pvp_room_peer(battle->network,uid)==battle->peer&&joinedReservedRoom(*battle,battle->network)&&
        saomd::photonRoomPeerActor(battle->network,battle->peer,uid)){
      dispatch_async(dispatch_get_main_queue(),^{
       if(activeBattle!=battle||api!=apiNow()||!ownsBattle(*battle))return;
       try{
        if(sao_pvp_room_peer(battle->network,uid)==battle->peer&&joinedReservedRoom(*battle,battle->network)&&
           saomd::photonRoomPeerActor(battle->network,battle->peer,uid))
         boardReply(*battle,*reply,3);
        else failureReply(*reply);
       }catch(...){++pvpRejectedCallbacks;}
      });
      return;
     }
    }
   }
  }
  const bool npc=site->npcProfile;
  pvpLastUnavailableSite=static_cast<std::uint32_t>(site->entry);
  dispatch_async(dispatch_get_main_queue(),^{
   if(api!=apiNow())return;
   try{
    if(npc){
     const std::string reason;
     reply->invoke<void *,bool,const std::string &>(nullptr,false,reason);
    }else failureReply(*reply);
    ++pvpUnavailableReplies;
   }catch(...){++pvpRejectedCallbacks;}
  });
 }catch(...){++pvpRejectedCallbacks;}
}
}

extern "C" uint64_t sao_pvp_room_peer(const void *network,uint64_t local) {
 if(!NSThread.isMainThread||!network)return 0;
 auto battle=activeBattle;
 if(!battle||!battle->boardDelivered||battle->local!=local||
    (battle->network&&battle->network!=network)||!ownsBattle(*battle))return 0;
 try{
  auto bytes=static_cast<const unsigned char *>(network);
  if(saomd::scoutRead<std::uintptr_t>(network,0)!=pvpImage+0x1193bf8||bytes[0x324]!=2||!bytes[0x481]||
     bool(bytes[0x321])!=battle->host||saomd::scoutRead<uint32_t>(network,0x334)!=battleQuest||
     bytes[0x338]!=battleDifficulty||saomd::readNativeDarwinString(bytes+0x2a0)!=battle->name||
     saomd::readNativeDarwinString(bytes+0x340)!=battle->key)return 0;
  return battle->peer;
 }catch(...){return 0;}
}

void sao_pvp_remember_peer_team(const void *network,uint64_t local,const saomd::PhotonPeerTeam &team) {
 if(!NSThread.isMainThread||!team.valid()||team.name.empty()||sao_pvp_room_peer(network,local)!=team.owner)return;
 activeBattle->peerTeam=team;
}

bool sao_pvp_completed_peer_team(const void *api,uint64_t local,uint64_t peer,saomd::PhotonPeerTeam &team) {
 if(!NSThread.isMainThread||!api||!sao_pvp_is_battle_result_context(pvpImage))return false;
 auto battle=resultBattle;
 if(!battle||!battle->resultEvidence||battle->local!=local||battle->peer!=peer||
    battle->peerTeam.owner!=peer||!battle->peerTeam.valid()||battle->peerTeam.name.empty()||
    NSProcessInfo.processInfo.systemUptime-battle->completedAt>180||api!=apiNow()||!ownsBattle(*battle))return false;
 team=battle->peerTeam;
 return true;
}

extern "C" void sao_pvp_observe_room(const void *network,uint64_t local,BOOL sdkJoined) {
 if(!NSThread.isMainThread)return;
 auto battle=activeBattle;
 if(!battle||!sao_pvp_room_peer(network,local))return;
 battle->network=network;
 if(!sdkJoined||battle->roomReported||battle->reportPending||!joinedReservedRoom(*battle,network))return;
 auto now=NSProcessInfo.processInfo.systemUptime;
 if(now<battle->nextRoomReport)return;
 battle->reportPending=true;
 battle->nextRoomReport=now+1;
 [battle->client requestFourthBoB:(battle->host?@"room_ready":@"room_joined") session:battle->session completion:^(NSDictionary *reply,NSError *error){
  if(activeBattle!=battle)return;
  battle->reportPending=false;
  if(!error&&ownedResponse(*battle,reply)&&[reply[@"id"]isEqual:@(battle->ticket)]&&
     [reply[@"room_key"]isEqual:@(battle->key.c_str())]&&
     [reply[battle->host?@"host_room_ready":@"guest_room_joined"]isEqual:@YES]){
   battle->roomReported=true;++pvpRoomReports;
  }
 }];
}

extern "C" void sao_pvp_room_disconnected(const void *network) {
 if(!NSThread.isMainThread)return;
 auto battle=activeBattle;
 if(battle&&battle->network==network){
  ++pvpDepartures;
  retire(battle,battle->roomReported?@"finish":@"cancel");
 }
}

extern "C" BOOL sao_pvp_is_battle_test_quest(uint32_t quest) {
 return quest==battleQuest;
}

extern "C" BOOL sao_pvp_is_battle_result_context(uintptr_t image) {
 if(!image||!NSThread.isMainThread)return NO;
 auto state=reinterpret_cast<const unsigned char *(*)()>(image+0x10b3c)();
 auto readId=reinterpret_cast<std::uint32_t(*)(const void *)>(image+0x900c);
 auto readDifficulty=reinterpret_cast<std::uint8_t(*)(const void *)>(image+0xac34);
 return state&&readId(state+0x88)==fourthBulletOfBullets&&
   readId(state+0x1a0)==battleQuest&&readDifficulty(state+0x1c8)==battleDifficulty;
}

bool sao_pvp_fetch_result(void *api,const std::function<void(void *,bool,const std::string &)> &reply) {
 auto battle=resultBattle;
 if(!battle||!api||!battle->resultEvidence)return false;
 auto user=saomd::scoutRead<const void *>(api,0x60);
 if(!user||!resultContext(battle,api,user))return false;
 // Native retries target the same GameApi event while this request is pending.
 if(battle->resultPending)return true;
 try{
  auto callback=std::make_shared<saomd::NativeCallback>(&reply,reinterpret_cast<const void *>(pvpImage+0x11b8108));
  ++pvpResultRequests;
  if(battle->settledResult){
   presentResult(*battle,api,*callback);
  }else{
   battle->resultPending=true;
   dispatch_async(dispatch_get_main_queue(),^{
    requestResult(battle,api,user,callback,NSProcessInfo.processInfo.systemUptime+25);
   });
  }
  return true;
 }catch(...){++pvpResultFailures;return false;}
}

extern "C" void sao_bind_pvp_backend(SAOBackendClient *client) {
 if(NSThread.isMainThread)pvpBackend=client;
}

extern "C" void sao_install_pvp_runtime(void *interceptor,std::uintptr_t image) {
 if(!interceptor||!image||pvpHooks)return;
 auto gum=static_cast<GumInterceptor *>(interceptor);
 pvpImage=image;
 pvpHookError=0;
 gum_interceptor_begin_transaction(gum);
 for(const auto &site:pvpRequestSites){
  GumReplaceOptions options{};
  options.replacement_data=const_cast<PvpRequestSite *>(&site);
  auto target=reinterpret_cast<void *>(image+site.entry);
  auto result=gum_interceptor_replace(gum,target,reinterpret_cast<void *>(pvpRequest),nullptr,&options);
  if(result!=GUM_REPLACE_OK){
   pvpHookError=(int)result;
   break;
  }
  ++pvpHooks;
 }
 if(pvpHooks!=pvpRequestSites.size()){
  for(unsigned index=0;index<pvpHooks;++index)
   gum_interceptor_revert(gum,reinterpret_cast<void *>(image+pvpRequestSites[index].entry));
  pvpHooks=0;
 }
 pvpSaveListener=gum_make_call_listener(observeBattleSave,nullptr,nullptr,nullptr);
 if(pvpSaveListener){
  pvpSoloSaveObserved=gum_interceptor_attach(gum,reinterpret_cast<void *>(image+0x3ff82c),pvpSaveListener,nullptr)==GUM_ATTACH_OK;
  pvpMultiSaveObserved=gum_interceptor_attach(gum,reinterpret_cast<void *>(image+0x40e5a4),pvpSaveListener,nullptr)==GUM_ATTACH_OK;
 }
 auto panelTarget=reinterpret_cast<void *>(image+0xadac8);
 GumReplaceOptions panelOptions{};
 gpointer originalPanel=nullptr;
 pvpSelectionHook=(int)gum_interceptor_replace(gum,panelTarget,
  reinterpret_cast<void *>(selectPeriodPanel),&originalPanel,&panelOptions);
 if(pvpSelectionHook==GUM_REPLACE_OK&&originalPanel)
  originalSelectPanel=reinterpret_cast<SelectPeriodPanel>(originalPanel);
 else if(pvpSelectionHook==GUM_REPLACE_OK){
  gum_interceptor_revert(gum,panelTarget);
  pvpSelectionHook=-999;
 }
 auto attach=[&](GumInvocationListener *&slot,std::uintptr_t offset,
                 GumInvocationCallback enter,GumInvocationCallback leave){
  if(slot)return true;
  auto listener=gum_make_call_listener(enter,leave,nullptr,nullptr);
  if(!listener)return false;
  if(gum_interceptor_attach(gum,reinterpret_cast<void *>(image+offset),listener,nullptr)!=GUM_ATTACH_OK){
   g_object_unref(listener);
   return false;
  }
  // Gum borrows the listener. Keep our reference for the installed hook's lifetime.
  slot=listener;
  return true;
 };
 pvpScoreCrownHook=attach(pvpUiListeners[0],0xe00d8,nullptr,useScoreCrownCount);
 pvpLobbyCrownHook=attach(pvpUiListeners[1],0x6d88c8,useLobbyCrownCount,nullptr);
 auto finishTarget=reinterpret_cast<void *>(image+0x2bc900);
 GumReplaceOptions finishOptions{};
 gpointer finishOriginal=nullptr;
 if(gum_interceptor_replace(gum,finishTarget,reinterpret_cast<void *>(finishBoBExp),
                            &finishOriginal,&finishOptions)==GUM_REPLACE_OK){
  if(finishOriginal)originalFinishExp=reinterpret_cast<FinishExp>(finishOriginal);
  else gum_interceptor_revert(gum,finishTarget);
 }
 if(originalFinishExp)pvpExpShowHook=attach(pvpUiListeners[2],0x2bcc48,rememberExpLayer,revealBoBContinue);
 pvpSkillOrderHook=attach(pvpUiListeners[3],0x1a03f0,orderBoBSkillRows,nullptr);
 gum_interceptor_end_transaction(gum);
}

extern "C" NSDictionary *sao_pvp_runtime_status(void) {
 return @{@"hooks":@(pvpHooks),@"install_error":@(pvpHookError),
          @"unavailable_replies":@(pvpUnavailableReplies),@"rejected_callbacks":@(pvpRejectedCallbacks),
          @"last_unavailable_site":@(pvpLastUnavailableSite),@"last_unavailable_board_status":@(pvpLastUnavailableStatus),
          @"arena_availability_requests":@(pvpAvailabilityRequests),@"arena_availability_acknowledgements":@(pvpAvailabilityAcknowledgements),
          @"solo_save_observer":@(pvpSoloSaveObserved),@"multi_save_observer":@(pvpMultiSaveObserved),
          @"battle_save_observations":@(pvpSaveObservations),@"last_battle_save":pvpLastSave?:@{},
          @"result_evidence_ready":@(resultBattle&&resultBattle->resultEvidence!=nil),
          @"result_evidence_status":pvpResultEvidenceStatus?:@"not-observed",
          @"result_requests":@(pvpResultRequests),@"result_deliveries":@(pvpResultDeliveries),
          @"result_failures":@(pvpResultFailures),
          @"rank_refreshes":@(pvpRankRefreshes),@"score_crown_hook":@(pvpScoreCrownHook),
          @"lobby_crown_hook":@(pvpLobbyCrownHook),@"exp_show_hook":@(pvpExpShowHook),@"exp_completions":@(pvpExpCompletions),
          @"skill_order_hook":@(pvpSkillOrderHook),@"skill_reorders":@(pvpSkillReorders),
          @"selection_hook":@(pvpSelectionHook),@"selection_restored":@(pvpSelectionRestored),
          @"top_restored":@(pvpTopRestored),@"top_unavailable":@(pvpTopUnavailable),
          @"selection_unavailable":@(pvpSelectionUnavailable),@"searches":@(pvpSearches),
          @"pairs":@(pvpPairs),@"search_failures":@(pvpSearchFailures),@"room_reports":@(pvpRoomReports),@"departures":@(pvpDepartures)};
}
