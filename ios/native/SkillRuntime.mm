#include "SkillRuntime.h"
#include "GameplayRuntime.h"
#include "NativeProfileSnapshot.hpp"
#include "NativeAppDefaults.hpp"
#include "NativeCallback.hpp"
#include "ScoutRoster.hpp"
#include "NativeJSON.hpp"
#include "ClaimDelivery.hpp"
#include "CharacterHydrationState.hpp"
#include "AbilityBoardDelivery.hpp"
#include "frida-gum.h"
#include <algorithm>
#include <iterator>
#include <memory>
#include <vector>
namespace {
using BoardReply=std::function<void(void *,bool)>;
using AbilityReply=std::function<void(int32_t,const saomd::NativeValueVector &,const saomd::NativeValueMap &,const saomd::NativeValueVector &,const saomd::NativeValueVector &,int32_t,bool,int32_t)>;
using BulkReply=std::function<void(const saomd::NativeValueVector &,const saomd::NativeValueMap &,const saomd::NativeValueVector &,const saomd::NativeValueVector &,int32_t,bool,int32_t)>;
struct BulkClosure {void *a=nullptr,*b=nullptr;BulkReply completion;};
using Bulk=void(*)(void *,const std::string &,const std::string &,uint64_t,const saomd::NativeValueMap &,BulkReply);
using Fetch=void(*)(void *,const std::string &,const std::string &,uint64_t,BoardReply);
using Update=void(*)(void *,const std::string &,const std::string &,uint64_t,const saomd::NativeValueMap &,AbilityReply);
using BulkPreview=void(*)(void *,const std::vector<void *> &);
struct AbilityClosure {void *a=nullptr,*b=nullptr;AbilityReply completion;};
static_assert(sizeof(AbilityClosure)==48);
// The original offline initializer obtains this FlatBuffer vector from
// character_slot_skill.bin. Use the same lookup and preserve earned levels.
uint32_t slotField(const unsigned char *table,unsigned index){
 auto vtable=table-saomd::scoutRead<int32_t>(table,0);
 const size_t field=4+2*index;
 if(saomd::scoutRead<uint16_t>(vtable,0)<field+2)return 0;
 auto offset=saomd::scoutRead<uint16_t>(vtable,field);
 return offset?saomd::scoutRead<uint32_t>(table,offset):0;
}
struct Runtime {
 uintptr_t image;GumInterceptor *gum;SAOBackendClient *__strong client;NSDictionary *__strong owner;BOOL(^__strong current)(void);
 Fetch originalFetch=nullptr;Update originalUpdate=nullptr;Bulk originalBulk=nullptr;unsigned fetches=0,unlocks=0,failures=0;NSString *__strong fetchPhase=@"idle";NSInteger fetchErrorCode=0;
 BulkPreview originalBulkPreview=nullptr;unsigned bulkPreviewsRepaired=0;
 void *api(){return reinterpret_cast<void *(*)()>(image+0x3fbe0c)();}
 bool valid(void *driver,uint64_t uid){return NSThread.isMainThread&&current()&&[[client existingPublicOwner:nil]isEqual:owner]&&driver==saomd::scoutRead<void *>(api(),0x10)&&uid==saomd::scoutRead<uint64_t>(api(),0x80);}
 void seedSlots(uint32_t characterID=0){
  if(!NSThread.isMainThread||!current()||![[client existingPublicOwner:nil]isEqual:owner])return;
  auto getMaster=reinterpret_cast<void *(*)()>(image+0x66409c);
  auto findSlots=reinterpret_cast<const unsigned char *(*)(void *,uint32_t)>(image+0x1d7fe4);
  auto masterID=reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c);
  auto roster=saomd::readScoutRoster(api(),masterID,reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
  for(const auto &character:roster){
   if(characterID&&character.id!=characterID)continue;
   auto definitions=findSlots(getMaster(),character.master);if(!definitions)continue;
   auto count=saomd::scoutRead<uint32_t>(definitions,0);if(!count||count>64)continue;
   auto state=saomd::readCharacterHydrationState(character.object,masterID);
   auto originalSize=state.slots.size();
   for(uint32_t i=0;i<count;++i){
    auto entry=definitions+4+4*i;
    auto table=entry+saomd::scoutRead<uint32_t>(entry,0);
    auto slot=slotField(table,2),skill=slotField(table,3),cap=slotField(table,4);
    if(!slot||slot>100||!skill||!cap||cap>100)throw std::runtime_error("Invalid original skill slot definition");
    if(std::none_of(state.slots.begin(),state.slots.end(),[slot](const auto &saved){return saved.slot==slot;}))
     state.slots.push_back({slot,skill,0,static_cast<int32_t>(cap)});
   }
   if(state.slots.size()==originalSize)continue;
   std::sort(state.slots.begin(),state.slots.end(),[](const auto &a,const auto &b){return a.slot<b.slot;});
   auto slots=saomd::characterHydrationOverlay(state);
   reinterpret_cast<void(*)(void *,const saomd::NativeValueVector *)>(image+0x231d90)(
    const_cast<void *>(character.object),&slots.at("slot_skill").asVector());
  }
 }
 NSDictionary *character(uint32_t id){auto s=SAONativeProfileSnapshot(image,api(),SAONativeAppDefaults(image));for(NSDictionary *c in s[@"payload"][@"character"])if([c[@"id"]unsignedIntValue]==id)return c;return nil;}
 uint32_t target(const void *reply){auto f=saomd::scoutRead<void *>(reply,24);if(saomd::scoutRead<void *>(f,8)!=api())throw std::runtime_error("Ability callback owner changed");auto id=saomd::scoutRead<uint32_t>(f,16);if(!character(id))throw std::runtime_error("Unowned ability character");return id;}
};
Runtime *installed=nullptr;
void bulkPreview(void *layer,const std::vector<void *> &nodes){
 auto r=installed;
 auto isSwordSkill=reinterpret_cast<bool(*)(const void *)>(r->image+0x7458f8);
 auto isGlobalSwordSkill=[isSwordSkill](const void *node){
  if(!isSwordSkill(node))return false;
  auto vtable=saomd::scoutRead<const uintptr_t *>(node,0);
  auto skillSlot=reinterpret_cast<uint32_t(*)(const void *)>(vtable[0x550/8]);
  return skillSlot(node)==0;
 };
 if(!NSThread.isMainThread||!r->current()||std::none_of(nodes.begin(),nodes.end(),isGlobalSwordSkill)){
  r->originalBulkPreview(layer,nodes);
  return;
 }
 // The native preview has only three per-sword-skill rows. A global
 // upgrade's zero slot has no row. Keep it in the real purchase selection.
 std::vector<void *> preview;
 preview.reserve(nodes.size());
 std::remove_copy_if(nodes.begin(),nodes.end(),std::back_inserter(preview),isGlobalSwordSkill);
 ++r->bulkPreviewsRepaired;
 r->originalBulkPreview(layer,preview);
}
void fetch(void *driver,const std::string &a,const std::string &b,uint64_t uid,BoardReply reply){auto r=installed;if(!r)return;
 if(!r->valid(driver,uid)){r->originalFetch(driver,a,b,uid,std::move(reply));return;}
 std::shared_ptr<saomd::AbilityBoardDelivery> held;
 @try{try{held=std::make_shared<saomd::AbilityBoardDelivery>(&reply,reinterpret_cast<void *>(r->image+0x11ba068));auto characterID=r->target(&reply);r->seedSlots(characterID);auto c=r->character(characterID);++r->fetches;r->fetchErrorCode=0;
  auto load=^{r->fetchPhase=@"loading-saved-board";[r->client abilityProfile:c[@"master_character_id"]completion:^(NSDictionary *response,NSError *error){@try{try{
   if(held->consumed())return;if(error||!r->valid(driver,uid)||![response[@"master_character_id"]isEqual:c[@"master_character_id"]]||![response[@"native"]isKindOfClass:NSDictionary.class]){r->fetchErrorCode=error.code;throw std::runtime_error("Ability progress unavailable");}
   r->fetchPhase=@"decoding-original-board";auto value=saomd::nativeJSONMap(response[@"native"]);
   if(!held->deliver(value.asMap(),reinterpret_cast<saomd::ClaimParser>(r->image+0x5b8a78)))throw std::runtime_error("Original ability board rejected");r->fetchPhase=@"board-delivered";
  }catch(...){++r->failures;held->fail();}}@catch(NSException *){++r->failures;held->fail();}}];};
  BOOL empty=YES;for(NSNumber *level in c[@"native_active_skill_levels"])if(level.unsignedIntValue)empty=NO;
  if(empty){r->fetchPhase=@"repairing-starting-rank";sao_perform_gameplay_ability(characterID,@[],{},^(NSDictionary *,NSError *error){if(error){++r->failures;r->fetchErrorCode=error.code;held->fail();}else load();});}else load();
 }catch(...){++r->failures;if(held)held->fail();else reply(nullptr,false);}}@catch(NSException *){++r->failures;if(held)held->fail();else reply(nullptr,false);}
}
void reject(const std::shared_ptr<saomd::NativeCallback> &held){saomd::NativeValueVector empty;saomd::NativeValueMap map;
 held->invoke<int32_t,const saomd::NativeValueVector &,const saomd::NativeValueMap &,const saomd::NativeValueVector &,const saomd::NativeValueVector &,int32_t,bool,int32_t>(0,empty,map,empty,empty,0,false,-1);
}
void update(void *driver,const std::string &a,const std::string &b,uint64_t uid,const saomd::NativeValueMap &body,AbilityReply reply){auto r=installed;if(!r)return;
 if(!r->valid(driver,uid)){r->originalUpdate(driver,a,b,uid,body,std::move(reply));return;}
 std::shared_ptr<saomd::NativeCallback> held;auto done=std::make_shared<bool>(false);
 @try{try{held=std::make_shared<saomd::NativeCallback>(&reply,reinterpret_cast<void *>(r->image+0x11ba0f8));auto characterID=r->target(&reply);auto input=saomd::nativeJSONDictionary(body);auto node=input[@"local_node_id"];
  if(![node isKindOfClass:NSNumber.class]||[node longLongValue]<1||[node longLongValue]>INT32_MAX||[node doubleValue]!=[node longLongValue]||[input[@"use_diamond"]boolValue])throw std::runtime_error("Unsupported ability request");
  NSMutableArray *nodes=[NSMutableArray array];id other=input[@"other_nodes"];if(other&&![other isKindOfClass:NSArray.class])throw std::runtime_error("Invalid linked ability nodes");for(id value in other){if(![value isKindOfClass:NSNumber.class]||[value longLongValue]<1||[value longLongValue]>INT32_MAX||[value doubleValue]!=[value longLongValue]||[nodes containsObject:value]||[value isEqual:node])throw std::runtime_error("Invalid linked ability identity");[nodes addObject:value];}[nodes addObject:node];
  sao_perform_gameplay_ability(characterID,nodes,[r,held,done](NSDictionary *receipt){auto value=saomd::nativeJSONMap(receipt[@"native"]);AbilityClosure closure;unsigned calls=0;
   closure.completion=[&](int32_t n,const saomd::NativeValueVector &items,const saomd::NativeValueMap &total,const saomd::NativeValueVector &active,const saomd::NativeValueVector &passive,int32_t diamond,bool ok,int32_t status){
    if(++calls!=1||!ok||status!=200)throw std::runtime_error("Original ability unlock rejected");*done=true;
    held->invoke<int32_t,const saomd::NativeValueVector &,const saomd::NativeValueMap &,const saomd::NativeValueVector &,const saomd::NativeValueVector &,int32_t,bool,int32_t>(n,items,total,active,passive,diamond,true,status);};int32_t status=200;
   reinterpret_cast<saomd::ClaimParser>(r->image+0x5b9834)(&closure,nullptr,&value.asMap(),&status);if(calls!=1)throw std::runtime_error("Ability unlock did not complete");++r->unlocks;
  },^(NSDictionary *,NSError *error){if(error&&!*done){++r->failures;*done=true;reject(held);}});
 }catch(...){++r->failures;if(held&&!*done){*done=true;reject(held);}else if(!held){saomd::NativeValueVector empty;reply(0,empty,body,empty,empty,0,false,-1);}}}@catch(NSException *){++r->failures;if(held&&!*done){*done=true;reject(held);}else if(!held){saomd::NativeValueVector empty;reply(0,empty,body,empty,empty,0,false,-1);}}
}
void rejectBulk(const std::shared_ptr<saomd::NativeCallback> &held){saomd::NativeValueVector empty;saomd::NativeValueMap map;held->invoke<const saomd::NativeValueVector &,const saomd::NativeValueMap &,const saomd::NativeValueVector &,const saomd::NativeValueVector &,int32_t,bool,int32_t>(empty,map,empty,empty,0,false,-1);}
void bulk(void *driver,const std::string &a,const std::string &b,uint64_t uid,const saomd::NativeValueMap &body,BulkReply reply){auto r=installed;if(!r)return;
 if(!r->valid(driver,uid)){r->originalBulk(driver,a,b,uid,body,std::move(reply));return;}
 std::shared_ptr<saomd::NativeCallback> held;auto done=std::make_shared<bool>(false);
 @try{try{held=std::make_shared<saomd::NativeCallback>(&reply,reinterpret_cast<void *>(r->image+0x11ba2a8));auto characterID=r->target(&reply);auto input=saomd::nativeJSONDictionary(body);if([input[@"use_diamond"]boolValue])throw std::runtime_error("Diamond conversion is not enabled");
  auto f=saomd::scoutRead<void *>(&reply,24);auto begin=saomd::scoutRead<uintptr_t>(f,24),end=saomd::scoutRead<uintptr_t>(f,32),capacity=saomd::scoutRead<uintptr_t>(f,40);
  if(end<begin||capacity<end||(end-begin)%4||(end-begin)/4>100)throw std::runtime_error("Invalid bulk node selection");NSMutableArray *selected=[NSMutableArray array];for(auto p=begin;p<end;p+=4){auto n=saomd::scoutRead<uint32_t>(reinterpret_cast<void *>(p),0);if(!n||n>INT32_MAX||[selected containsObject:@(n)])throw std::runtime_error("Invalid bulk node identity");[selected addObject:@(n)];}if(!selected.count)throw std::runtime_error("No bulk nodes selected");
  sao_perform_gameplay_ability(characterID,selected,[r,held,done](NSDictionary *receipt){auto value=saomd::nativeJSONMap(@{@"data":receipt[@"native"]});BulkClosure closure;unsigned calls=0;
   closure.completion=[&](const saomd::NativeValueVector &nodes,const saomd::NativeValueMap &total,const saomd::NativeValueVector &active,const saomd::NativeValueVector &passive,int32_t diamond,bool ok,int32_t status){
    if(++calls!=1||!ok||status!=200)throw std::runtime_error("Original bulk unlock rejected");*done=true;held->invoke<const saomd::NativeValueVector &,const saomd::NativeValueMap &,const saomd::NativeValueVector &,const saomd::NativeValueVector &,int32_t,bool,int32_t>(nodes,total,active,passive,diamond,true,status);};int32_t status=200;
   reinterpret_cast<saomd::ClaimParser>(r->image+0x5f133c)(&closure,nullptr,&value.asMap(),&status);if(calls!=1)throw std::runtime_error("Bulk unlock did not complete");++r->unlocks;
  },^(NSDictionary *,NSError *error){if(error&&!*done){++r->failures;*done=true;rejectBulk(held);}});
 }catch(...){++r->failures;if(held&&!*done){*done=true;rejectBulk(held);}else if(!held){saomd::NativeValueVector empty;reply(empty,body,empty,empty,0,false,-1);}}}@catch(NSException *){++r->failures;if(held&&!*done){*done=true;rejectBulk(held);}else if(!held){saomd::NativeValueVector empty;reply(empty,body,empty,empty,0,false,-1);}}
}

}
extern "C" void *sao_install_skill_runtime(void *gum,uintptr_t image,SAOBackendClient *client,BOOL(^current)(void)){
 if(installed)return installed;if(!gum||!image||!client||!current||!NSThread.isMainThread||!current())return nullptr;
 auto r=new Runtime;r->image=image;r->gum=static_cast<GumInterceptor *>(gum);r->client=client;r->owner=[client existingPublicOwner:nil];r->current=[current copy];installed=r;
 GumReplaceOptions options{};options.replacement_data=r;gpointer f=nullptr,u=nullptr,b=nullptr,p=nullptr;gum_interceptor_begin_transaction(r->gum);
 auto fs=gum_interceptor_replace(r->gum,reinterpret_cast<void *>(image+0x1dcb74),reinterpret_cast<void *>(fetch),&f,&options);
 auto us=gum_interceptor_replace(r->gum,reinterpret_cast<void *>(image+0x1dcf0c),reinterpret_cast<void *>(update),&u,&options);auto bs=gum_interceptor_replace(r->gum,reinterpret_cast<void *>(image+0x1e0ca8),reinterpret_cast<void *>(bulk),&b,&options);
 auto ps=gum_interceptor_replace(r->gum,reinterpret_cast<void *>(image+0x5d4e8),reinterpret_cast<void *>(bulkPreview),&p,&options);
 if(fs!=GUM_REPLACE_OK||us!=GUM_REPLACE_OK||bs!=GUM_REPLACE_OK||ps!=GUM_REPLACE_OK||!f||!u||!b||!p){
  if(fs==GUM_REPLACE_OK)gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+0x1dcb74));
  if(us==GUM_REPLACE_OK)gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+0x1dcf0c));
  if(bs==GUM_REPLACE_OK)gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+0x1e0ca8));
  if(ps==GUM_REPLACE_OK)gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+0x5d4e8));
  gum_interceptor_end_transaction(r->gum);installed=nullptr;delete r;return nullptr;
 }
 r->originalBulk=reinterpret_cast<Bulk>(b);r->originalFetch=reinterpret_cast<Fetch>(f);r->originalUpdate=reinterpret_cast<Update>(u);
 r->originalBulkPreview=reinterpret_cast<BulkPreview>(p);
 gum_interceptor_end_transaction(r->gum);
 dispatch_async(dispatch_get_main_queue(),^{@try{try{r->seedSlots();}catch(...){++r->failures;}}@catch(NSException *){++r->failures;}});
 return r;
}
extern "C" NSDictionary *sao_skill_runtime_status(void *runtime){auto r=runtime?static_cast<Runtime *>(runtime):installed;if(!r||r!=installed)return @{@"active":@NO};return @{@"active":@YES,@"fetches":@(r->fetches),@"fetch_phase":r->fetchPhase,@"fetch_error_code":@(r->fetchErrorCode),@"unlocks":@(r->unlocks),@"failures":@(r->failures),@"bulk_previews_repaired":@(r->bulkPreviewsRepaired)};}
