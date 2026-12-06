#include "GameplayRuntime.h"
#include "PhotonRuntime.h"
#include "GameplayData.hpp"
#include "ItemExchangeOffer.hpp"
#include "NativeProfileSnapshot.hpp"
#include "NativeAppDefaults.hpp"
#include "NativeJSON.hpp"
#include "NativeCallback.hpp"
#include "ClaimDelivery.hpp"
#include "NativeEquipment.hpp"
#include "QuestRankData.hpp"
#include "frida-gum.h"
#include <algorithm>
#include <cstddef>
#include <memory>
#include <functional>
namespace {
constexpr size_t resultDropVector=0xa8;
struct ResultDrop {uint32_t group,content;};
bool resultDrops(const void *result,uintptr_t image,uintptr_t &begin,uintptr_t &end){
 if(!result||saomd::scoutRead<uintptr_t>(result,0)!=image+0x112b5a0)return false;
 begin=saomd::scoutRead<uintptr_t>(result,resultDropVector);
 end=saomd::scoutRead<uintptr_t>(result,resultDropVector+8);
 auto capacity=saomd::scoutRead<uintptr_t>(result,resultDropVector+16);
 if(!begin)return !end&&!capacity;
 return !(begin%alignof(ResultDrop))&&begin<=end&&end<=capacity&&
  (end-begin)%sizeof(ResultDrop)==0&&(capacity-begin)%sizeof(ResultDrop)==0&&
  (end-begin)/sizeof(ResultDrop)<=512;
}
using MapReply=std::function<void(const saomd::NativeValueMap &,bool,int32_t)>;
using Strengthen=void(*)(void *,const std::string &,const std::string &,uint64_t,const saomd::NativeValueMap &,MapReply,bool);
using Sell=void(*)(void *,const std::string &,const std::string &,uint64_t,const saomd::NativeValueMap &,MapReply);
using Evolve=Sell;
struct PotionCharacters {const void *begin,*end,*capacity;};
using PotionReply=std::function<void(bool,const PotionCharacters &,uint32_t,int32_t,int32_t)>;
using Potion=void(*)(void *,const std::string &,const std::string &,uint64_t,const saomd::NativeValueMap &,PotionReply);
using SlotReply=std::function<void(uint32_t,uint32_t,int32_t,const saomd::NativeValueVector &,bool,int32_t)>;
using Slot=void(*)(void *,const std::string &,const std::string &,uint64_t,const saomd::NativeValueMap &,int32_t,SlotReply);
using TreasureFetchReply=std::function<void(void *,bool,const std::string &)>;
using TreasureFetch=void(*)(void *,const std::string &,const std::string &,uint64_t,TreasureFetchReply);
using TreasureOpenReply=std::function<void(uint32_t,bool,const std::string &,int32_t)>;
using TreasureOpen=void(*)(void *,const std::string &,const std::string &,uint64_t,const saomd::NativeValueMap &,TreasureOpenReply);
using EvolutionConfirmation=void(*)(void *);
NSError *failure(){return [NSError errorWithDomain:@"org.saomd.gameplay" code:1 userInfo:nil];}
bool integer(id n,long long low=0,long long high=INT32_MAX){return [n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&[n doubleValue]==[n longLongValue]&&[n longLongValue]>=low&&[n longLongValue]<=high;}
struct Runtime {
 uintptr_t image;GumInterceptor *gum;SAOBackendClient *__strong client;NSDictionary *__strong owner;BOOL(^__strong current)(void);
 Strengthen original=nullptr;Sell originalSell=nullptr;Evolve originalEvolve=nullptr;Potion originalPotion=nullptr;Slot originalSlot=nullptr;bool busy=false,restartRequired=false,inBattle=false;unsigned requests=0,deliveries=0,recoveries=0,failures=0;NSString *__strong phase=@"idle";NSTimer *__strong timer;
 EvolutionConfirmation originalEvolutionConfirmation=nullptr;
 bool evolutionTrace=false,evolutionBaseEligible=false;
 unsigned evolutionTaps=0,evolutionConfirms=0,evolutionRouted=0,evolutionBuilds=0,evolutionDrivers=0;
 NSString *__strong evolutionPhase=@"idle";GumInvocationListener *evolutionListeners[2]={};
 TreasureFetch originalTreasureFetch=nullptr;
 TreasureOpen originalTreasureOpen=nullptr;
 NSString *__strong treasureRun=nil;
 NSDictionary *__strong treasureOffer=nil;
 uint32_t treasureQuest=0;
 uint8_t treasureDifficulty=0;
 const void *treasureModel=nullptr;
 void *api(){return reinterpret_cast<void *(*)()>(image+0x3fbe0c)();}
 bool valid(){return NSThread.isMainThread&&current()&&[[client existingPublicOwner:nil]isEqual:owner];}
 bool currentTreasure(NSString *run,void *game,const void *user,uint64_t uid){
  if(!run||![run isEqual:treasureRun]||!valid()||!game||api()!=game||
     saomd::scoutRead<const void *>(game,0x60)!=user||saomd::scoutRead<uint64_t>(game,0x80)!=uid)return false;
  auto state=reinterpret_cast<const unsigned char *(*)()>(image+0x10b3c)();
  return state&&reinterpret_cast<uint32_t(*)(const void *)>(image+0x900c)(state+0x1a0)==treasureQuest&&
   reinterpret_cast<uint8_t(*)(const void *)>(image+0xac34)(state+0x1c8)==treasureDifficulty;
 }
 NSDictionary *snapshot(){if(!valid())return nil;return SAONativeProfileSnapshot(image,api(),SAONativeAppDefaults(image));}
 NSURL *file(){return SAOProfileStateURL([NSString stringWithFormat:@"gameplay-request-%@.json",owner[@"player_id"]]);}
 NSDictionary *pending(){auto url=file();auto a=[NSFileManager.defaultManager attributesOfItemAtPath:url.path error:nil];if(!a)return nil;
  if(![a[NSFileType]isEqual:NSFileTypeRegular]||[a fileSize]>2097152||![url.URLByResolvingSymlinksInPath.path isEqual:url.path])throw std::runtime_error("Invalid gameplay journal");
  NSData *raw=[NSData dataWithContentsOfURL:url];id r=raw?[NSJSONSerialization JSONObjectWithData:raw options:0 error:nil]:nil;
  if(![r isKindOfClass:NSDictionary.class]||![r[@"schema"]isEqual:@1]||![r[@"player_id"]isEqual:owner[@"player_id"]]||![r[@"request"]isKindOfClass:NSDictionary.class])throw std::runtime_error("Invalid gameplay journal owner");return r[@"request"];
 }
 bool prepare(NSDictionary *request){auto prior=pending();if(prior)return [prior isEqual:request];
  auto url=file();if(![url.URLByResolvingSymlinksInPath.path isEqual:url.path])return false;
  NSData *raw=[NSJSONSerialization dataWithJSONObject:@{@"schema":@1,@"player_id":owner[@"player_id"],@"request":request}options:NSJSONWritingSortedKeys error:nil];
  return raw.length&&raw.length<=2097152&&[NSFileManager.defaultManager createDirectoryAtURL:url.URLByDeletingLastPathComponent withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700}error:nil]&&
   [raw writeToURL:url options:NSDataWritingAtomic|NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication error:nil];
 }
 bool clear(NSString *key){auto p=pending();return !p||([p[@"request_key"]isEqual:key]&&[NSFileManager.defaultManager removeItemAtURL:file() error:nil]);}
 bool applyResources(NSDictionary *body){
  auto value=saomd::nativeJSONMap(body);unsigned calls=0;
  saomd::ClaimHTTPClosure closure;closure.completion=[&](void *reward,bool ok,int32_t response){if(++calls!=1||!reward||!ok||response!=200)throw std::runtime_error("Invalid original reward result");reinterpret_cast<void(*)(void *,void *)>(image+0x409d80)(api(),reward);};
  int32_t response=200;reinterpret_cast<void(*)()>(image+0x89140)();reinterpret_cast<saomd::ClaimParser>(image+0x5b549c)(&closure,nullptr,&value.asMap(),&response);return calls==1;
 }
 bool apply(NSDictionary *receipt){
  auto before=snapshot();auto projected=SAOGameplayProjectCheckpoint(before,receipt,owner[@"player_id"]);if(!projected)return false;
  if([SAOGameplayReceiptWitness(before,receipt)isEqual:receipt[@"after"]])return true;
  if([receipt[@"operation"]isEqual:@"sell-equipment"]){
   // The original sale consumer removes these objects, adds the Col delta
   // and notifies the Sell screen. Its closure only captures GameApi, so
   // recovery can use the same native path after the original request is gone.
   struct SaleClosure {uintptr_t vtable;void *game;};
   SaleClosure closure{image+0x11b9248,api()};
   auto value=saomd::nativeJSONMap(receipt[@"native"]);bool ok=true;int32_t response=200;
   using Invoke=void(*)(SaleClosure *,const saomd::NativeValueMap &,bool *,int32_t *);
   reinterpret_cast<Invoke>(image+0x42a12c)(&closure,value.asMap(),&ok,&response);
   auto observed=snapshot();
   return [SAOGameplayWitness(observed)isEqual:receipt[@"after"]]&&[observed[@"payload"]isEqual:projected[@"payload"]];
  }
  if([receipt[@"operation"]isEqual:@"evolve-equipment"]){
   // Recreate the original owned closure. Its vector contains only the
   // consumed copies, and the base keeps its native ID and assignment.
   struct EvolutionClosure {uintptr_t vtable;void *game;const uint32_t *begin,*end,*capacity;uint32_t base;bool diamonds;};
   static_assert(offsetof(EvolutionClosure,base)==0x28&&offsetof(EvolutionClosure,diamonds)==0x2c);
   auto selection=receipt[@"request"][@"selection"];std::vector<uint32_t> copies;
   for(NSNumber *id in selection[@"material_equipment"])copies.push_back(id.unsignedIntValue);
   auto end=copies.empty()?copies.data():copies.data()+copies.size();
   EvolutionClosure closure{image+0x11b9668,api(),copies.data(),end,end,[selection[@"equipment_id"]unsignedIntValue],false};
   auto value=saomd::nativeJSONMap(receipt[@"native"]);bool ok=true;int32_t response=200;
   using Invoke=void(*)(EvolutionClosure *,const saomd::NativeValueMap &,bool *,int32_t *);
   reinterpret_cast<Invoke>(image+0x42b710)(&closure,value.asMap(),&ok,&response);
   auto observed=snapshot();
   return [SAOGameplayWitness(observed)isEqual:receipt[@"after"]]&&[observed[@"payload"]isEqual:projected[@"payload"]];
  }
  auto body=SAOGameplayResourcePayload(receipt);if(!body||!applyResources(body))return false;
  auto number=reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74);auto setter=reinterpret_cast<void(*)(void *,int32_t)>(image+0x28680);
  auto user=saomd::scoutRead<void *>(api(),0x60);if(![receipt[@"after"][@"gold"]intValue])reinterpret_cast<void(*)(void *,int32_t)>(image+0x1d670c)(user,0);
  if(saomd::scoutRead<int32_t>(api(),0x620)!=[receipt[@"after"][@"diamond"]intValue])reinterpret_cast<void(*)(void *,int32_t)>(image+0x407734)(api(),[receipt[@"after"][@"diamond"]intValue]);
  // A reconciled quest can resume from a refreshed material baseline. Clear
  // stale positive balances from the live pre-application snapshot and leave
  // existing zero-count tutorial objects intact.
  NSArray *priorItems=receipt[@"reconciled_items"]?before[@"payload"][@"item"]:receipt[@"before"][@"items"];
  for(NSDictionary *item in priorItems){if(![item[@"amount"]intValue])continue;BOOL present=NO;for(NSDictionary *now in receipt[@"after"][@"items"])if([now[@"master_item_id"]isEqual:item[@"master_item_id"]])present=YES;
   if(!present)reinterpret_cast<void(*)(void *,uint32_t,int32_t)>(image+0x3ff644)(api(),[item[@"master_item_id"]unsignedIntValue],0);}
  auto roster=saomd::readScoutRoster(api(),reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),number);
  bool gearChanged=false;auto b=saomd::scoutRead<uintptr_t>(api(),0x188),e=saomd::scoutRead<uintptr_t>(api(),0x190);
  for(NSDictionary *row in receipt[@"after"][@"equipment"])for(auto p=b;p<e;p+=8){auto gear=saomd::scoutRead<void *>(reinterpret_cast<void *>(p),0);
   if(saomd::scoutRead<uint32_t>(gear,8)==[row[@"id"]unsignedIntValue]&&saomd::scoutRead<int32_t>(gear,12)!=[row[@"level"]intValue]){auto map=saomd::nativeJSONMap(row);reinterpret_cast<void(*)(void *,const saomd::NativeValueMap &)>(image+0x6d9db0)(gear,map.asMap());gearChanged=true;}}
  for(const auto &row:roster){NSDictionary *next=nil;for(NSDictionary *r in receipt[@"after"][@"characters"])if([r[@"id"]unsignedIntValue]==row.id)next=r;if(!next)return false;
   auto object=const_cast<unsigned char *>(static_cast<const unsigned char *>(row.object));bool changed=row.level!=[next[@"level"]unsignedIntValue]||number(object+0x98)!=[next[@"exp"]intValue]||saomd::scoutRead<int32_t>(object,0xc0)!=[next[@"max_exp"]intValue];
   if(changed){setter(object+0x70,[next[@"level"]intValue]);setter(object+0x98,[next[@"exp"]intValue]);int32_t max=[next[@"max_exp"]intValue];std::memcpy(object+0xc0,&max,4);}
   if(receipt[@"after"][@"attributes"]){NSDictionary *a=nil;for(NSDictionary *value in receipt[@"after"][@"attributes"])if([value[@"id"]unsignedIntValue]==row.id)a=value;if(!a)return false;
    for(NSUInteger i=0;i<3;++i){reinterpret_cast<void(*)(void *,uint32_t)>(image+0xb9a0)(object+0x330+i*40,[a[@"active"][i]unsignedIntValue]);reinterpret_cast<void(*)(void *,uint32_t)>(image+0x2b754)(object+0x3a8+i*40,[a[@"passive"][i]unsignedIntValue]);}
    for(NSUInteger i=0;i<10;++i)setter(object+0xc8+i*40,[a[@"values"][i]intValue]);changed=true;
   }
   auto slot=receipt[@"after"][@"slot_skill"];
   if([slot[@"character_id"]unsignedIntValue]==row.id)
    reinterpret_cast<void(*)(void *,uint32_t,int32_t)>(image+0x231d5c)(object,[slot[@"slot"]unsignedIntValue],[slot[@"level"]intValue]);
   if(changed||gearChanged)for(auto offset:{0x2306cc,0x2307b4,0x230a60})reinterpret_cast<void(*)(void *)>(image+offset)(object);
  }
  auto observed=snapshot();return [SAOGameplayReceiptWitness(observed,receipt)isEqual:receipt[@"after"]]&&[observed[@"payload"]isEqual:projected[@"payload"]];
 }
 void perform(NSDictionary *request,std::function<void(NSDictionary *)> deliver,SAOReply completion){
  if(busy||!valid()||restartRequired){completion(nil,failure());return;}busy=true;phase=@"saving-request";
  @try{try{if(!prepare(request))throw std::runtime_error("Another gameplay request is pending");}catch(...){busy=false;++failures;completion(nil,failure());return;}}@catch(NSException *){busy=false;++failures;completion(nil,failure());return;}
  ++requests;phase=@"settling";auto delivered=std::make_shared<std::function<void(NSDictionary *)>>(std::move(deliver));
  [client executeGameplay:request completion:^(NSDictionary *receipt,NSError *error){@try{try{
   if(error||!valid()||!SAOValidGameplayReceipt(receipt,owner[@"player_id"])){
    phase=@"pending-server";++failures;
    if(valid()&&[@[@"strengthen",@"ability",@"exchange",@"sell-equipment",@"evolve-equipment",@"potion",@"skill-slot",@"treasure",@"weapon-crystal"]containsObject:request[@"operation"]]){
     [client cancelUncommittedStrengthen:request completion:^(NSDictionary *cancel,NSError *cancelError){
      @try{try{if(!cancelError&&valid()&&[cancel[@"cancelled"]isEqual:@YES]&&clear(request[@"request_key"]))phase=@"idle";}catch(...){++failures;}}@catch(NSException *){++failures;}
      busy=false;completion(nil,error?:failure());
     }];
    }else {busy=false;completion(nil,error?:failure());}return;
   }
   if([receipt[@"acknowledged"]isEqual:@YES]){if(!clear(request[@"request_key"]))throw std::runtime_error("Gameplay journal clear failed");busy=false;phase=@"idle";completion(receipt,nil);return;}
   auto observed=SAOGameplayReceiptWitness(snapshot(),receipt);if(!SAOGameplayMatchesBefore(observed,receipt)&&![observed isEqual:receipt[@"after"]])throw std::runtime_error("Gameplay native state changed");
   phase=@"applying";
   const bool nativePotion=[request[@"operation"]isEqual:@"potion"]&&*delivered&&SAOGameplayMatchesBefore(observed,receipt);
   // The potion consumer sets the resulting level and reports completion to
   // the guide. Let it run against the pre-upgrade character.
   if(nativePotion)(*delivered)(receipt);
   if(!apply(receipt)){restartRequired=true;throw std::runtime_error("Original resource application failed");}
   // The original strengthening callback consumes a delta. Models are already
   // authoritative after application, so deliver a zero-cost/no-op update to
   // dismiss its UI while retaining the exact final gear and material balances.
   if(!nativePotion&&*delivered)(*delivered)(receipt);
   if(![SAOGameplayReceiptWitness(snapshot(),receipt)isEqual:receipt[@"after"]]){restartRequired=true;throw std::runtime_error("Native consumer changed reward state");}
   phase=@"checkpointing";
   [client readPath:@"/saomd-api/v1/owned-profile" completion:^(NSDictionary *profile,NSError *readError){@try{try{
    if(readError||!valid()||!sao_commit_gameplay_profile(profile)){busy=false;++failures;phase=@"pending-checkpoint";completion(nil,readError?:failure());return;}
    [client acknowledgeGameplay:request[@"request_key"]witness:receipt[@"after"]completion:^(NSDictionary *,NSError *ackError){
     busy=false;if(ackError||!valid()){++failures;phase=@"pending-ack";completion(nil,ackError?:failure());return;}
     @try{try{if(!clear(request[@"request_key"]))throw std::runtime_error("Journal acknowledgement failed");++deliveries;phase=@"idle";completion(receipt,nil);}catch(...){++failures;completion(nil,failure());}}@catch(NSException *){++failures;completion(nil,failure());}
    }];
   }catch(...){busy=false;++failures;completion(nil,failure());}}@catch(NSException *){busy=false;++failures;completion(nil,failure());}}];
  }catch(...){busy=false;++failures;phase=@"pending-recovery";completion(nil,failure());}}@catch(NSException *){busy=false;++failures;phase=@"pending-recovery";completion(nil,failure());}}];
 }
 void ability(uint32_t id,NSArray *nodes,std::function<void(NSDictionary *)> deliver,SAOReply completion){
  if(busy||!valid()||restartRequired||inBattle){completion(nil,failure());return;}
  @try{try{auto before=SAOGameplayWitness(snapshot(),YES);if(!before||pending())throw std::runtime_error("Ability witness unavailable");
   NSDictionary *selection=@{@"character_id":@(id),@"node_ids":nodes};
   auto request=@{@"version":@1,@"request_key":NSUUID.UUID.UUIDString.lowercaseString,@"operation":@"ability",@"before":before,@"selection":selection};
   perform(request,std::move(deliver),completion);
  }catch(...){completion(nil,failure());}}@catch(NSException *){completion(nil,failure());}
 }
 void recover(){if(busy||!valid()||restartRequired||inBattle)return;@try{try{auto p=pending();if(p){++recoveries;perform(p,{},^(NSDictionary *,NSError *){});}else{auto w=SAOGameplayWitness(snapshot(),YES);for(NSDictionary *a in w[@"attributes"]){BOOL zero=YES;for(NSNumber *n in a[@"active"])if(n.unsignedIntValue)zero=NO;if(zero){ability([a[@"id"]unsignedIntValue],@[],{},^(NSDictionary *,NSError *error){if(!error)dispatch_async(dispatch_get_main_queue(),^{recover();});});break;}}}}catch(...){++failures;}}@catch(NSException *){++failures;}}
};
Runtime *installed=nullptr;

bool projectTreasure(void *model,uintptr_t image,NSDictionary *offer){
 if(!model)return false;
 auto bytes=static_cast<unsigned char *>(model);
 // The original driver constructs six eight-byte rows and three fallback
 // groups. Preserve its unopened flags and replace the three free choices.
 auto rows=saomd::scoutRead<uintptr_t>(model,0x78);
 auto groups=saomd::scoutRead<uintptr_t>(model,0x90);
 if(!rows||!groups||saomd::scoutRead<uintptr_t>(model,0x80)!=rows+48||
    saomd::scoutRead<uintptr_t>(model,0x98)!=groups+12)return false;
 for(size_t i=0;i<3;++i){
  auto row=reinterpret_cast<const void *>(rows+8*i);
  if(saomd::scoutRead<uint16_t>(row,0)!=0x100||saomd::scoutRead<uint32_t>(row,4)!=19110)return false;
 }
 id opened=offer[@"opened"];
 for(size_t i=0;i<3;++i){
  auto box=offer[@"boxes"][i];
  auto row=reinterpret_cast<unsigned char *>(rows+8*i);
  uint32_t group=[box[@"master_reward_group_id"]unsignedIntValue];
  std::memcpy(row+4,&group,sizeof(group));
  std::memcpy(reinterpret_cast<void *>(groups+4*i),&group,sizeof(group));
  if([box isEqual:opened])row[0]=1;
 }
 reinterpret_cast<void(*)(void *,int32_t)>(image+0x28680)(model,[offer[@"free_open_count"]intValue]);
 reinterpret_cast<void(*)(void *,uint8_t)>(image+0x1e37e8)(bytes+0x50,[offer[@"clear_rank"]unsignedCharValue]);
 return true;
}

void fetchTreasure(void *driver,const std::string &prefix,const std::string &key,uint64_t uid,TreasureFetchReply reply){
 auto r=installed;if(!r)return;
 auto game=r->api();auto run=r->treasureRun;
 auto user=game?saomd::scoutRead<const void *>(game,0x60):nullptr;
 if(prefix!="quest/treasure-reward"||!game||driver!=saomd::scoutRead<void *>(game,0x10)||
    !r->currentTreasure(run,game,user,uid)){
  r->originalTreasureFetch(driver,prefix,key,uid,std::move(reply));return;
 }
 std::shared_ptr<saomd::NativeCallback> retained;
 try{retained=std::make_shared<saomd::NativeCallback>(&reply,reinterpret_cast<void *>(r->image+0x11b8228));}
 catch(...){if(reply)reply(nullptr,false,"Unable to load treasure rewards.");return;}
 auto route=std::make_shared<std::string>(prefix),session=std::make_shared<std::string>(key);
 [r->client readPath:[NSString stringWithFormat:@"/saomd-gameplay/treasure?run_id=%@",run]
  completion:^(NSDictionary *offer,NSError *error){
   if(!r->currentTreasure(run,game,user,uid))return;
   if(error||!SAOValidTreasureOffer(offer,r->owner[@"player_id"],run)){
    retained->invoke<void *,bool,const std::string &>(nullptr,false,"Unable to load treasure rewards.");return;
   }
   TreasureFetchReply project=[r,retained,offer](void *model,bool ok,const std::string &message){
    if(!ok||!projectTreasure(model,r->image,offer)){
     retained->invoke<void *,bool,const std::string &>(nullptr,false,"Unable to load treasure rewards.");return;
    }
    r->treasureOffer=offer;
    r->treasureModel=model;
    retained->invoke<void *,bool,const std::string &>(model,true,message);
   };
   r->originalTreasureFetch(driver,*route,*session,uid,std::move(project));
  }];
}

void openTreasure(void *driver,const std::string &prefix,const std::string &key,uint64_t uid,
                  const saomd::NativeValueMap &body,TreasureOpenReply reply){
 auto r=installed;if(!r)return;
 auto game=r->api();auto model=game?saomd::scoutRead<const void *>(game,0xb0):nullptr;
 if(prefix!="quest/treasure-reward/open"||!model||model!=r->treasureModel){
  r->originalTreasureOpen(driver,prefix,key,uid,body,std::move(reply));return;
 }
 auto user=saomd::scoutRead<const void *>(game,0x60);auto run=r->treasureRun;
 std::shared_ptr<saomd::NativeCallback> retained;
 try{retained=std::make_shared<saomd::NativeCallback>(&reply,reinterpret_cast<void *>(r->image+0x11b8348));}
 catch(...){if(reply)reply(0,false,"Unable to open treasure.",0);return;}
 auto fail=[retained]{retained->invoke<uint32_t,bool,const std::string &,int32_t>(0,false,"Unable to open treasure.",0);};
 @try{try{
  auto input=saomd::nativeJSONDictionary(body);auto offset=input[@"offset"],type=input[@"type"];
  if(!r->currentTreasure(run,game,user,uid)||driver!=saomd::scoutRead<void *>(game,0x10)||r->inBattle||
     input.count!=2||!integer(offset,0,2)||!integer(type,1,1)||![r->treasureOffer[@"free_open_count"]isEqual:@1]){
   fail();return;
  }
  NSDictionary *selection=@{@"run_id":run,@"offset":offset};
  auto request=r->pending();
  if(request){
   if(![request[@"operation"]isEqual:@"treasure"]||![request[@"selection"]isEqual:selection]){fail();return;}
  }else{
   auto before=SAOGameplayWitness(r->snapshot());if(!before){fail();return;}
   request=@{@"version":@1,@"request_key":NSUUID.UUID.UUIDString.lowercaseString,@"operation":@"treasure",
             @"before":before,@"selection":selection};
  }
  auto expected=r->treasureOffer[@"boxes"][[offset unsignedIntegerValue]];
  r->perform(request,{},^(NSDictionary *receipt,NSError *error){
   if(!r->currentTreasure(run,game,user,uid)||saomd::scoutRead<const void *>(game,0xb0)!=model)return;
   auto award=receipt[@"awards"][@"treasure"];
   if(error||![award isEqual:expected]||![receipt[@"request"][@"selection"]isEqual:selection]){fail();return;}
   auto offer=[r->treasureOffer mutableCopy];offer[@"free_open_count"]=@0;offer[@"opened"]=award;
   r->treasureOffer=offer;
   retained->invoke<uint32_t,bool,const std::string &,int32_t>([award[@"master_reward_group_id"]unsignedIntValue],true,"",0);
  });
 }catch(...){fail();}}@catch(NSException *){fail();}
}

void observeEvolutionTap(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 if(!NSThread.isMainThread||reinterpret_cast<uintptr_t>(gum_invocation_context_get_nth_argument(ctx,2))!=2)return;
 auto layer=gum_invocation_context_get_nth_argument(ctx,0);if(!layer)return;
 ++r->evolutionTaps;r->evolutionBaseEligible=saomd::scoutRead<uint8_t>(layer,0x728)!=0;
}
void confirmEvolution(void *confirmation){
 auto r=installed;
 if(!r||!r->originalEvolutionConfirmation)return;
 auto original=r->originalEvolutionConfirmation;
 if(!NSThread.isMainThread){original(confirmation);return;}
 ++r->evolutionConfirms;
 auto layer=confirmation?saomd::scoutRead<void *>(confirmation,8):nullptr;
 if(!layer||saomd::scoutRead<uintptr_t>(layer,0)!=r->image+0x11b26f0||!r->valid()||r->inBattle||
    !saomd::scoutRead<uint8_t>(layer,0x728)||!saomd::scoutRead<uint8_t>(layer,0x740)||
    !reinterpret_cast<bool(*)(void *)>(r->image+0x3ea668)(layer)){
  original(confirmation);return;
 }
 // The original confirmation has already closed. Use the selected materials
 // on this layer directly, so submission does not rely on UseDiamondEvent
 // reaching the original controller. Keep its Diamond branch on the stock path.
 auto base=saomd::scoutRead<uint32_t>(layer,0x70c);
 if(!base){original(confirmation);return;}
 auto bytes=static_cast<const unsigned char *>(layer);
 ++r->evolutionRouted;
 using BuildRequest=void(*)(void *,uint32_t,const void *,const void *,bool);
 reinterpret_cast<BuildRequest>(r->image+0x4080c0)(r->api(),base,bytes+0x710,bytes+0x748,false);
}
void observeEvolutionBuild(GumInvocationContext *,gpointer data){
 if(NSThread.isMainThread)++static_cast<Runtime *>(data)->evolutionBuilds;
}
bool installEvolutionTrace(Runtime *r){
 const uintptr_t sites[]={0x3ea51c,0x4080c0};
 const auto callbacks={observeEvolutionTap,observeEvolutionBuild};
 unsigned i=0;
 gum_interceptor_begin_transaction(r->gum);
 for(auto cb:callbacks){
  auto listener=gum_make_call_listener(cb,nullptr,r,nullptr);
  if(!listener||gum_interceptor_attach(r->gum,reinterpret_cast<void *>(r->image+sites[i]),listener,nullptr)!=GUM_ATTACH_OK){
   if(listener)g_object_unref(listener);
   for(unsigned j=0;j<i;++j){gum_interceptor_detach(r->gum,r->evolutionListeners[j]);g_object_unref(r->evolutionListeners[j]);r->evolutionListeners[j]=nullptr;}
   gum_interceptor_end_transaction(r->gum);return false;
  }
  r->evolutionListeners[i++]=listener;
 }
 gum_interceptor_end_transaction(r->gum);
 return true;
}
void strengthen(void *driver,const std::string &prefix,const std::string &key,uint64_t uid,const saomd::NativeValueMap &body,MapReply reply,bool extra){
 auto r=installed;if(!r)return;
 const bool tutorial=prefix=="equipment/tutorial-strengthen";
 if((!tutorial&&prefix!="equipment/strengthen")||!r->valid()||driver!=saomd::scoutRead<void *>(r->api(),0x10)||uid!=saomd::scoutRead<uint64_t>(r->api(),0x80)){
  r->original(driver,prefix,key,uid,body,std::move(reply),extra);return;
 }
 std::shared_ptr<saomd::NativeCallback> retained;auto did=std::make_shared<bool>(false);
 @try{try{
  // Both routes call the same native result consumer, but use separate callback
  // tables. The tutorial sends only the owned gear ID and target level.
  const auto callbackTable=tutorial?0x11b93e0:0x11b9348;
  retained=std::make_shared<saomd::NativeCallback>(&reply,reinterpret_cast<void *>(r->image+callbackTable));auto input=saomd::nativeJSONDictionary(body);
  auto id=input[@"equipment_id"],level=input[@"level"],diamond=input[@"use_diamond"];
  if(![id isKindOfClass:NSString.class]||![id length]||!integer(level,2,1000)||[diamond boolValue])throw std::runtime_error("Unsupported strengthen request");
  NSScanner *scanner=[NSScanner scannerWithString:id];long long equipment=0;if(![scanner scanLongLong:&equipment]||!scanner.isAtEnd||equipment<1||equipment>INT32_MAX)throw std::runtime_error("Invalid equipment identity");
  auto before=SAOGameplayWitness(r->snapshot());if(!before)throw std::runtime_error("Native strengthening witness unavailable");
  auto request=@{@"version":@1,@"request_key":NSUUID.UUID.UUIDString.lowercaseString,@"operation":@"strengthen",@"before":before,@"selection":@{@"equipment_id":@(equipment),@"level":level,@"use_diamond":@NO}};
  r->perform(request,[retained,did](NSDictionary *receipt){NSMutableDictionary *value=[receipt[@"native"]mutableCopy];value[@"gold_cost"]=@0;auto map=saomd::nativeJSONMap(value);*did=true;retained->invoke<const saomd::NativeValueMap &,bool,int32_t>(map.asMap(),true,200);},
   ^(NSDictionary *,NSError *error){if(r->valid()&&error&&!*did){*did=true;saomd::NativeValueMap empty;retained->invoke<const saomd::NativeValueMap &,bool,int32_t>(empty,false,-1);}});
 }catch(...){if(retained&&!*did){*did=true;saomd::NativeValueMap empty;retained->invoke<const saomd::NativeValueMap &,bool,int32_t>(empty,false,-1);}else if(!retained)reply(body,false,-1);}}@catch(NSException *){if(retained&&!*did){*did=true;saomd::NativeValueMap empty;retained->invoke<const saomd::NativeValueMap &,bool,int32_t>(empty,false,-1);}else if(!retained)reply(body,false,-1);}
}
void sell(void *driver,const std::string &prefix,const std::string &key,uint64_t uid,const saomd::NativeValueMap &body,MapReply reply){
 auto r=installed;if(!r)return;
 if(prefix!="equipment/sell"||!r->valid()||driver!=saomd::scoutRead<void *>(r->api(),0x10)||uid!=saomd::scoutRead<uint64_t>(r->api(),0x80)){
  r->originalSell(driver,prefix,key,uid,body,std::move(reply));return;
 }
 @try{try{
  auto retained=std::make_shared<saomd::NativeCallback>(&reply,reinterpret_cast<void *>(r->image+0x11b9248));
  auto ids=saomd::nativeJSONDictionary(body)[@"equipment_id"];
  if(![ids isKindOfClass:NSArray.class]||![ids count]||[ids count]>200)throw std::runtime_error("Invalid sale selection");
  for(id equipmentId in ids)if(!integer(equipmentId,1))throw std::runtime_error("Invalid sale equipment identity");
  auto before=SAOGameplayWitness(r->snapshot());if(!before||r->inBattle)throw std::runtime_error("Equipment sale is unavailable");
  auto request=@{@"version":@1,@"request_key":NSUUID.UUID.UUIDString.lowercaseString,@"operation":@"sell-equipment",@"before":before,@"selection":@{@"equipment_ids":ids}};
  auto applied=std::make_shared<bool>(false);
  r->perform(request,[applied](NSDictionary *){*applied=true;},^(NSDictionary *,NSError *error){
   if(error&&!*applied&&r->valid()&&!r->restartRequired){saomd::NativeValueMap empty;retained->invoke<const saomd::NativeValueMap &,bool,int32_t>(empty,false,-1);}
  });
 }catch(...){reply(body,false,-1);}}@catch(NSException *){reply(body,false,-1);}
}
void evolve(void *driver,const std::string &prefix,const std::string &key,uint64_t uid,const saomd::NativeValueMap &body,MapReply reply){
 auto r=installed;if(!r)return;
 if(NSThread.isMainThread){++r->evolutionDrivers;r->evolutionPhase=@"driver"; }
 if(prefix!="equipment/evolve"||!r->valid()||driver!=saomd::scoutRead<void *>(r->api(),0x10)||uid!=saomd::scoutRead<uint64_t>(r->api(),0x80)){
  if(NSThread.isMainThread)r->evolutionPhase=@"driver-context-rejected";
  r->originalEvolve(driver,prefix,key,uid,body,std::move(reply));return;
 }
 @try{try{
  r->evolutionPhase=@"retaining-callback";
  auto retained=std::make_shared<saomd::NativeCallback>(&reply,reinterpret_cast<void *>(r->image+0x11b9668));
  r->evolutionPhase=@"reading-selection";
  auto input=saomd::nativeJSONDictionary(body);auto raw=input[@"base_equipment_id"],copies=input[@"material_equipment"],items=input[@"material_item"];
  if(![raw isKindOfClass:NSString.class]||![copies isKindOfClass:NSArray.class]||[copies count]>4||
     ![items isKindOfClass:NSArray.class]||[items count]>1||![input[@"use_diamond"]isEqual:@NO])throw std::runtime_error("Invalid evolution selection");
  NSScanner *scanner=[NSScanner scannerWithString:raw];long long base=0;
  if(![scanner scanLongLong:&base]||!scanner.isAtEnd||base<1||base>INT32_MAX)throw std::runtime_error("Invalid evolution base identity");
  r->evolutionPhase=@"reading-inventory";
  auto before=SAOGameplayWitness(r->snapshot());if(!before||r->inBattle)throw std::runtime_error("Equipment evolution is unavailable");
  auto request=@{@"version":@1,@"request_key":NSUUID.UUID.UUIDString.lowercaseString,@"operation":@"evolve-equipment",@"before":before,
   @"selection":@{@"equipment_id":@(base),@"material_equipment":copies,@"material_item":items,@"use_diamond":@NO}};
  auto applied=std::make_shared<bool>(false);
  r->evolutionPhase=@"submitting";
  r->perform(request,[applied](NSDictionary *){*applied=true;},^(NSDictionary *,NSError *error){
   if(r->valid())r->evolutionPhase=error?@"settlement-failed":@"settled";
   if(error&&!*applied&&r->valid()&&!r->restartRequired){saomd::NativeValueMap empty;retained->invoke<const saomd::NativeValueMap &,bool,int32_t>(empty,false,-1);}
  });
 }catch(...){reply(body,false,-1);}}@catch(NSException *){reply(body,false,-1);}
}
void potion(void *driver,const std::string &route,const std::string &key,uint64_t uid,const saomd::NativeValueMap &body,PotionReply reply){
 auto r=installed;if(!r)return;
 if(route!="item/consume/add-exp-character"||!r->valid()||driver!=saomd::scoutRead<void *>(r->api(),0x10)||uid!=saomd::scoutRead<uint64_t>(r->api(),0x80)){
  r->originalPotion(driver,route,key,uid,body,std::move(reply));return;
 }
 @try{try{
  auto held=std::make_shared<saomd::NativeCallback>(&reply,reinterpret_cast<void *>(r->image+0x11ba568));
  auto input=saomd::nativeJSONDictionary(body);
  if(!integer(input[@"item_id"],3001,3003)||![input[@"consumption"]isKindOfClass:NSArray.class]||r->inBattle)throw std::runtime_error("Invalid EXP potion request");
  auto before=SAOGameplayWitness(r->snapshot());if(!before)throw std::runtime_error("Invalid EXP potion witness");
  auto selection=@{@"item_id":input[@"item_id"],@"consumption":input[@"consumption"]};
  auto request=@{@"version":@1,@"request_key":NSUUID.UUID.UUIDString.lowercaseString,@"operation":@"potion",@"before":before,@"selection":selection};
  auto done=std::make_shared<bool>(false);
  r->perform(request,[r,held,done](NSDictionary *receipt){
   // The original parser constructs the native Character vector. Its
   // consumer receives absolute EXP and potion quantities, so replay is safe.
   struct Closure {void *a=nullptr,*b=nullptr;PotionReply completion;};static_assert(sizeof(Closure)==48);
   Closure closure;unsigned calls=0;
   closure.completion=[&](bool ok,const PotionCharacters &characters,uint32_t item,int32_t amount,int32_t status){
    if(++calls!=1||!ok||status!=200)throw std::runtime_error("Original EXP potion parser rejected");
    *done=true;held->invoke<bool,const PotionCharacters &,uint32_t,int32_t,int32_t>(true,characters,item,amount,status);
   };
   auto map=saomd::nativeJSONMap(receipt[@"native"]);int32_t status=200;
   reinterpret_cast<saomd::ClaimParser>(r->image+0x5bed7c)(&closure,nullptr,&map.asMap(),&status);
   if(calls!=1)throw std::runtime_error("Original EXP potion result missing");
  },^(NSDictionary *,NSError *error){
   if(error&&!*done&&r->valid()&&!r->restartRequired){PotionCharacters empty{};held->invoke<bool,const PotionCharacters &,uint32_t,int32_t,int32_t>(false,empty,0,0,-1);}
  });
 }catch(...){PotionCharacters empty{};reply(false,empty,0,0,-1);}}@catch(NSException *){PotionCharacters empty{};reply(false,empty,0,0,-1);}
}
void skillSlot(void *driver,const std::string &route,const std::string &key,uint64_t uid,const saomd::NativeValueMap &body,int32_t mode,SlotReply reply){
 auto r=installed;if(!r)return;
 if(route.find("/slot-skill/")==std::string::npos||!r->valid()||driver!=saomd::scoutRead<void *>(r->api(),0x10)||uid!=saomd::scoutRead<uint64_t>(r->api(),0x80)){
  r->originalSlot(driver,route,key,uid,body,mode,std::move(reply));return;
 }
 uint32_t slot=0;
 @try{try{
  auto held=std::make_shared<saomd::NativeCallback>(&reply,reinterpret_cast<void *>(r->image+0x11ba338));
  auto input=saomd::nativeJSONDictionary(body);auto character=input[@"character_id"],index=input[@"slot"],choice=input[@"choose_master_item_id"]?:@0;
  if(!integer(character,1)||!integer(index,1,100)||!integer(choice)||r->inBattle)throw std::runtime_error("Invalid skill slot request");
  slot=[index unsignedIntValue];
  auto selection=@{@"character_id":character,@"slot":index,@"choose_master_item_id":choice};
  auto before=SAOGameplayWitness(r->snapshot(),NO,selection);if(!before)throw std::runtime_error("Invalid owned skill slot witness");
  auto request=@{@"version":@1,@"request_key":NSUUID.UUID.UUIDString.lowercaseString,@"operation":@"skill-slot",@"before":before,@"selection":selection};
  auto done=std::make_shared<bool>(false);
  r->perform(request,[held,done](NSDictionary *receipt){
   auto result=receipt[@"native"][@"data"];saomd::NativeValueVector consumed;
   // The receipt already debited materials and set the level. The original
   // callback refreshes the slot and dismisses the connecting indicator.
   *done=true;held->invoke<uint32_t,uint32_t,int32_t,const saomd::NativeValueVector &,bool,int32_t>(
    [result[@"character_id"]unsignedIntValue],[result[@"slot"]unsignedIntValue],[result[@"level"]intValue],consumed,true,200);
  },^(NSDictionary *,NSError *error){
   if(error&&!*done&&r->valid()&&!r->restartRequired){saomd::NativeValueVector empty;held->invoke<uint32_t,uint32_t,int32_t,const saomd::NativeValueVector &,bool,int32_t>(0,slot,0,empty,false,-1);}
  });
 }catch(...){saomd::NativeValueVector empty;reply(0,slot,0,empty,false,-1);}}@catch(NSException *){saomd::NativeValueVector empty;reply(0,slot,0,empty,false,-1);}
}

}
extern "C" void *sao_install_gameplay_runtime(void *gum,uintptr_t image,SAOBackendClient *client,BOOL(^current)(void)){
 if(installed)return installed;if(!gum||!image||!client||!current||!NSThread.isMainThread||!current())return nullptr;
 auto r=new Runtime;r->gum=static_cast<GumInterceptor *>(gum);r->image=image;r->client=client;r->current=[current copy];r->owner=[client existingPublicOwner:nil];
 GumReplaceOptions options{};options.replacement_data=r;gpointer original=nullptr,originalSell=nullptr,originalEvolve=nullptr,originalPotion=nullptr,originalSlot=nullptr;
 auto strengthenSite=reinterpret_cast<void *>(image+0x1d8e7c),saleSite=reinterpret_cast<void *>(image+0x1d8e78),evolveSite=reinterpret_cast<void *>(image+0x1d92c0);
 gum_interceptor_begin_transaction(r->gum);
 auto status=gum_interceptor_replace(r->gum,strengthenSite,reinterpret_cast<void *>(strengthen),&original,&options);
 auto saleStatus=gum_interceptor_replace(r->gum,saleSite,reinterpret_cast<void *>(sell),&originalSell,&options);
 auto potionSite=reinterpret_cast<void *>(image+0x1dd770),slotSite=reinterpret_cast<void *>(image+0x1dcf1c);
 auto potionStatus=gum_interceptor_replace(r->gum,potionSite,reinterpret_cast<void *>(potion),&originalPotion,&options);
 auto slotStatus=gum_interceptor_replace(r->gum,slotSite,reinterpret_cast<void *>(skillSlot),&originalSlot,&options);
 auto evolveStatus=gum_interceptor_replace(r->gum,evolveSite,reinterpret_cast<void *>(evolve),&originalEvolve,&options);
 if(status!=GUM_REPLACE_OK||!original||saleStatus!=GUM_REPLACE_OK||!originalSell||evolveStatus!=GUM_REPLACE_OK||!originalEvolve||potionStatus!=GUM_REPLACE_OK||!originalPotion||slotStatus!=GUM_REPLACE_OK||!originalSlot){
  if(status==GUM_REPLACE_OK)gum_interceptor_revert(r->gum,strengthenSite);
  if(saleStatus==GUM_REPLACE_OK)gum_interceptor_revert(r->gum,saleSite);
  if(evolveStatus==GUM_REPLACE_OK)gum_interceptor_revert(r->gum,evolveSite);
  if(potionStatus==GUM_REPLACE_OK)gum_interceptor_revert(r->gum,potionSite);
  if(slotStatus==GUM_REPLACE_OK)gum_interceptor_revert(r->gum,slotSite);
  gum_interceptor_end_transaction(r->gum);delete r;return nullptr;
 }
 r->original=reinterpret_cast<Strengthen>(original);r->originalSell=reinterpret_cast<Sell>(originalSell);r->originalEvolve=reinterpret_cast<Evolve>(originalEvolve);
 r->originalPotion=reinterpret_cast<Potion>(originalPotion);r->originalSlot=reinterpret_cast<Slot>(originalSlot);installed=r;
 gum_interceptor_end_transaction(r->gum);
 GumReplaceOptions confirmationOptions{};confirmationOptions.replacement_data=r;gpointer originalConfirmation=nullptr;
 gum_interceptor_begin_transaction(r->gum);
 auto confirmationStatus=gum_interceptor_replace(r->gum,reinterpret_cast<void *>(image+0x3ea92c),
  reinterpret_cast<void *>(confirmEvolution),&originalConfirmation,&confirmationOptions);
 if(confirmationStatus==GUM_REPLACE_OK&&originalConfirmation)
  r->originalEvolutionConfirmation=reinterpret_cast<EvolutionConfirmation>(originalConfirmation);
 else if(confirmationStatus==GUM_REPLACE_OK)
  gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+0x3ea92c));
 gum_interceptor_end_transaction(r->gum);
 r->evolutionTrace=installEvolutionTrace(r);
 gpointer fetch=nullptr,open=nullptr;
 auto fetchSite=reinterpret_cast<void *>(image+0x1dc7fc),openSite=reinterpret_cast<void *>(image+0x1dca5c);
 gum_interceptor_begin_transaction(r->gum);
 auto fetchStatus=gum_interceptor_replace(r->gum,fetchSite,reinterpret_cast<void *>(fetchTreasure),&fetch,&options);
 auto openStatus=gum_interceptor_replace(r->gum,openSite,reinterpret_cast<void *>(openTreasure),&open,&options);
 if(fetchStatus==GUM_REPLACE_OK&&fetch&&openStatus==GUM_REPLACE_OK&&open){
  r->originalTreasureFetch=reinterpret_cast<TreasureFetch>(fetch);
  r->originalTreasureOpen=reinterpret_cast<TreasureOpen>(open);
 }else{
  if(fetchStatus==GUM_REPLACE_OK)gum_interceptor_revert(r->gum,fetchSite);
  if(openStatus==GUM_REPLACE_OK)gum_interceptor_revert(r->gum,openSite);
 }
 gum_interceptor_end_transaction(r->gum);
 r->timer=[NSTimer scheduledTimerWithTimeInterval:15 repeats:YES block:^(NSTimer *){r->recover();}];return r;
}
extern "C" NSDictionary *sao_gameplay_quest_context(uint32_t quest){auto r=installed;if(!r||!r->valid())return nil;r->inBattle=true;
 r->treasureRun=nil;r->treasureModel=nullptr;r->treasureOffer=nil;
 @try{try{
  NSMutableArray *party=[NSMutableArray array];
  if(saomd::guildCastleEventForQuest(quest)){
   const auto members=sao_guild_castle_battle_members(quest);
   return members.count?@{@"player_id":r->owner[@"player_id"],@"party":members,
      @"treasure_offer":@(r->originalTreasureFetch!=nullptr)}:nil;
  }
  if(saomd::shadowyCastleQuest(quest)){
   auto api=r->api();
   if(!api)return nil;
   auto formation=reinterpret_cast<const void *(*)(const void *,uint32_t)>(r->image+0x403cf4)(api,saomd::shadowyCastlePartyId);
   auto owner=saomd::scoutRead<uint64_t>(api,0x80);
   if(!formation||saomd::scoutRead<uint64_t>(formation,8)!=owner)return nil;
   auto roster=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(r->image+0x900c),
                                     reinterpret_cast<saomd::ScoutLevelGetter>(r->image+0xcc74));
   for(size_t i=0;i<3;++i){
    auto character=saomd::scoutRead<uint32_t>(formation,0x10+4*i);
    if(!character)continue;
    if([party containsObject:@(character)]||std::none_of(roster.begin(),roster.end(),
       [character,owner](const auto &row){return row.id==character&&row.owner==owner;}))return nil;
    [party addObject:@(character)];
   }
   return party.count?@{@"player_id":r->owner[@"player_id"],@"party":party,@"treasure_offer":@(r->originalTreasureFetch!=nullptr)}:nil;
  }
  auto s=r->snapshot();auto f=s[@"formation"];
  for(NSDictionary *row in f[@"formations"])if([row[@"id"]isEqual:f[@"selected_formation"]])for(NSNumber *id in row[@"characters"])if(id.unsignedIntValue)[party addObject:id];
  if(!party.count||party.count>3)return nil;return @{@"player_id":r->owner[@"player_id"],@"party":party,@"formation_digest":f[@"formation_digest"],@"treasure_offer":@(r->originalTreasureFetch!=nullptr)};
 }catch(...){return nil;}}@catch(NSException *){return nil;}}
extern "C" BOOL sao_gameplay_delivery_pending(void){auto r=installed;if(!r||!r->valid())return NO;@try{try{return r->busy||r->restartRequired||r->pending()!=nil;}catch(...){return YES;}}@catch(NSException *){return YES;}}
extern "C" NSDictionary *sao_gameplay_material_refresh_witness(void){
 auto r=installed;if(!r||!r->valid()||r->inBattle||sao_gameplay_delivery_pending())return nil;
 @try{try{return SAOGameplayWitness(r->snapshot());}catch(...){return nil;}}@catch(NSException *){return nil;}
}
extern "C" void sao_refresh_saved_gameplay_materials(NSArray *saved,NSDictionary *witness){
 auto r=installed;if(!r||!saved||!witness||![sao_gameplay_material_refresh_witness()isEqual:witness])return;
 @try{try{
  auto before=r->snapshot();NSArray *local=before[@"payload"][@"item"],*restored=SAOGameplayMaterialRecovery(local,saved);
  if(!restored||[local isEqual:restored])return;
  NSMutableDictionary *counts=[NSMutableDictionary dictionary];
  for(NSDictionary *row in local)counts[row[@"master_item_id"]]=row[@"amount"];
  NSMutableArray *changes=[NSMutableArray array];
  for(NSDictionary *row in restored){id key=row[@"master_item_id"],amount=row[@"amount"];
   if(![counts[key]isEqual:amount])[changes addObject:@{@"id":key,@"master_item_id":key,@"amount":amount}];}
  if(!r->applyResources(@{@"gold":@0,@"diamond":@0,@"item":changes,@"equipment":@[],@"title":@[],@"received_gift_count":@0,@"cannot_receive_gifts":@[]}))return;
  auto after=r->snapshot();auto payload=[before[@"payload"]mutableCopy];payload[@"item"]=restored;
  if(![after[@"payload"]isEqual:payload]||![after[@"wallet"]isEqual:before[@"wallet"]]||![after[@"formation"]isEqual:before[@"formation"]])++r->failures;
 }catch(...){++r->failures;}}@catch(NSException *){++r->failures;}
}
extern "C" NSNumber *sao_gameplay_exchange_balance(void){
 auto r=installed;if(!r||!r->valid())return nil;
 @try{try{auto witness=SAOGameplayWitness(r->snapshot());if(!witness)return nil;
  for(NSDictionary *row in witness[@"items"])if([row[@"master_item_id"]isEqual:@13002])return row[@"amount"];
  return @0;
 }catch(...){return nil;}}@catch(NSException *){return nil;}
}
extern "C" void sao_perform_gameplay_exchange(NSNumber *offer,SAOReply completion){
 auto r=installed;if(!r||!r->valid()||r->inBattle||!saomd::itemExchangeOffer(offer).quantity||sao_gameplay_delivery_pending()){completion(nil,failure());return;}
 @try{try{
  auto before=SAOGameplayWitness(r->snapshot());
  if(!before||[sao_gameplay_exchange_balance()intValue]<100){completion(nil,failure());return;}
  auto request=@{@"version":@1,@"request_key":NSUUID.UUID.UUIDString.lowercaseString,@"operation":@"exchange",@"before":before,@"selection":@{@"offer_id":offer}};
  r->perform(request,{},completion);
 }catch(...){completion(nil,failure());}}@catch(NSException *){completion(nil,failure());}
}
extern "C" void sao_perform_weapon_crystal(NSDictionary *selection,NSArray *choices,NSString *owner,SAOReply completion){
 auto r=installed;
 if(!r||!r->valid()||r->inBattle||sao_gameplay_delivery_pending()||
    ![r->owner[@"player_id"]isEqual:owner]||![selection isKindOfClass:NSDictionary.class]||
    ![choices isKindOfClass:NSArray.class]||!choices.count||choices.count>128){completion(nil,failure());return;}
 @try{try{
  auto before=SAOGameplayWitness(r->snapshot());
  auto master=reinterpret_cast<void *(*)()>(r->image+0x66409c)();
  auto findMaster=reinterpret_cast<const void *(*)(void *,uint32_t)>(r->image+0xca94);
  id selected=selection[@"master_equipment_id"];
  if(!master||!before||!integer(selected)||[before[@"equipment"]count]>=[before[@"capacity"]unsignedIntegerValue]){
   completion(nil,failure());return;
  }
  BOOL found=[selected longLongValue]==0;
  for(NSDictionary *row in choices){
   id idValue=row[@"master_equipment_id"];
   if(!integer(idValue,1)||!findMaster(master,[idValue unsignedIntValue])){completion(nil,failure());return;}
   if([selected isEqual:idValue])found=YES;
  }
  if(!found){completion(nil,failure());return;}
  auto request=@{@"version":@1,@"request_key":NSUUID.UUID.UUIDString.lowercaseString,
   @"operation":@"weapon-crystal",@"before":before,@"selection":selection};
  r->perform(request,{},completion);
 }catch(...){completion(nil,failure());}}@catch(NSException *){completion(nil,failure());}
}
extern "C" void sao_settle_gameplay_quest(NSDictionary *row,SAOReply completion){auto r=installed;if(!r||!r->valid()){completion(nil,failure());return;}
 r->inBattle=false;
 auto context=row[@"gameplay_context"];if(!context){completion(@{@"legacy_run_skipped":@YES},nil);return;}
 @try{try{
  if(![context[@"player_id"]isEqual:r->owner[@"player_id"]])throw std::runtime_error("Quest owner changed");auto prior=r->pending();NSDictionary *request=nil;
  if(prior){if(![prior[@"request_key"]isEqual:row[@"start"][@"run_id"]])throw std::runtime_error("Previous gameplay request pending");request=prior;}
  else {auto before=SAOGameplayWitness(r->snapshot());if(!before)throw std::runtime_error("Quest party unavailable");
   NSMutableDictionary *selection=[@{@"run_id":row[@"start"][@"run_id"],@"party":context[@"party"],@"defeated":row[@"save"][@"defeated"]?:@[]}mutableCopy];
   if(row[@"save"][@"native_drops"])selection[@"native_drops"]=row[@"save"][@"native_drops"];
   if(row[@"save"][@"objective_evidence"])selection[@"objective_evidence"]=row[@"save"][@"objective_evidence"];
   if(row[@"save"][@"guild_combat"])selection[@"guild_combat"]=row[@"save"][@"guild_combat"];
   if([context[@"treasure_offer"]isEqual:@YES]&&[row[@"completion"][@"outcome"]isEqual:@"success"])selection[@"treasure_offer"]=@YES;
   request=@{@"version":@1,@"request_key":row[@"start"][@"run_id"],@"operation":@"quest",@"before":before,@"selection":selection};}
  r->perform(request,{},completion);
 }catch(...){completion(nil,failure());}}@catch(NSException *){completion(nil,failure());}}
extern "C" void sao_gameplay_prepare_treasure(NSDictionary *row,NSDictionary *receipt){
 auto r=installed;if(!r||!r->originalTreasureFetch||!r->valid())return;
 auto start=row[@"start"],selection=receipt[@"request"][@"selection"],run=start[@"run_id"];
 if(!run||![selection[@"run_id"]isEqual:run]||![selection[@"treasure_offer"]isEqual:@YES]||
    ![receipt[@"player_id"]isEqual:r->owner[@"player_id"]])return;
 r->treasureQuest=[start[@"quest_id"]unsignedIntValue];
 r->treasureDifficulty=[start[@"difficulty"]unsignedCharValue];
 r->treasureOffer=nil;
 r->treasureModel=nullptr;
 r->treasureRun=run;
}
extern "C" NSDictionary *sao_gameplay_runtime_status(void *runtime){auto r=static_cast<Runtime *>(runtime);if(!r||r!=installed)return @{@"active":@NO};
 return @{@"active":@YES,@"requests":@(r->requests),@"deliveries":@(r->deliveries),@"recoveries":@(r->recoveries),@"failures":@(r->failures),@"phase":r->phase,@"busy":@(r->busy),@"in_battle":@(r->inBattle),@"restart_required":@(r->restartRequired),@"treasure_hook":@(r->originalTreasureFetch!=nullptr),
  @"evolution":@{@"trace_active":@(r->evolutionTrace),@"taps":@(r->evolutionTaps),@"base_eligible":@(r->evolutionBaseEligible),
   @"confirm_hook_active":@(r->originalEvolutionConfirmation!=nullptr),@"confirmations":@(r->evolutionConfirms),
   @"routed_confirmations":@(r->evolutionRouted),@"request_builds":@(r->evolutionBuilds),@"driver_calls":@(r->evolutionDrivers),@"phase":r->evolutionPhase}};}
extern "C" NSArray<NSNumber *> *sao_native_quest_result_drops(const void *result,uintptr_t image){
 uintptr_t begin=0,end=0;
 if(!resultDrops(result,image,begin,end)||begin==end)return nil;
 NSMutableArray<NSNumber *> *ids=[NSMutableArray arrayWithCapacity:(end-begin)/sizeof(ResultDrop)];
 for(auto p=begin;p<end;p+=sizeof(ResultDrop)){
  auto row=saomd::scoutRead<ResultDrop>(reinterpret_cast<const void *>(p),0);
  if(!row.group||!row.content||row.content>INT32_MAX)return nil;
  [ids addObject:@(row.content)];
 }
 return [ids copy];
}
extern "C" BOOL sao_project_gameplay_result(void *result,uintptr_t image,NSDictionary *r){@try{try{
 uintptr_t dropBegin=0,dropEnd=0;
 if(!resultDrops(result,image,dropBegin,dropEnd)||![r[@"operation"]isEqual:@"quest"]||!SAOValidGameplayReceipt(r,r[@"player_id"]))return NO;
 auto awards=r[@"awards"];int32_t xp=[awards[@"character_exp"]intValue],gold=[awards[@"gold"]intValue];std::memcpy(static_cast<unsigned char *>(result)+0x84,&xp,4);std::memcpy(static_cast<unsigned char *>(result)+0x88,&gold,4);
 for(auto pair:{std::pair<size_t,NSString *>{0x130,@"before"},{0x148,@"after"}}){auto b=saomd::scoutRead<uintptr_t>(result,pair.first),e=saomd::scoutRead<uintptr_t>(result,pair.first+8),cap=saomd::scoutRead<uintptr_t>(result,pair.first+16);
  if(e<b||cap<e||(e-b)%48||(e-b)/48>3)return NO;
  for(auto p=b;p<e;p+=48){auto owner=saomd::scoutRead<uint64_t>(reinterpret_cast<void *>(p),0);auto id=saomd::scoutRead<uint32_t>(reinterpret_cast<void *>(p),8);if(owner!=[r[@"before"][@"native_owner"]longLongValue])continue;
   for(NSDictionary *c in r[pair.second][@"characters"])if([c[@"id"]unsignedIntValue]==id){int32_t fields[]={[c[@"level"]intValue],[c[@"exp"]intValue],[c[@"max_exp"]intValue]};std::memcpy(reinterpret_cast<void *>(p+12),fields,sizeof(fields));}
   if([pair.second isEqual:@"after"])for(NSDictionary *c in awards[@"characters"])if([c[@"id"]unsignedIntValue]==id)for(NSDictionary *level in c[@"increased_level_exp"]){
    if(!integer(level[@"level"],2,100)||!integer(level[@"exp"],1))return NO;int32_t value[]={[level[@"level"]intValue],[level[@"exp"]intValue]};
    reinterpret_cast<void(*)(void *,const void *,const void *)>(image+0x360c00)(reinterpret_cast<void *>(p+24),value,value);
   }
  }
 }
 // The result vector contains trivial pairs. Keep its allocation and rebuild
 // its visible rows from the exact same receipt that updated inventory.
 if(r[@"request"][@"selection"][@"native_drops"])std::memcpy(static_cast<unsigned char *>(result)+resultDropVector+8,&dropBegin,sizeof(dropBegin));
 for(NSDictionary *chest in awards[@"chests"])for(NSDictionary *item in chest[@"contents"]){ResultDrop drop{[chest[@"reward_group_id"]unsignedIntValue],[item[@"content_id"]unsignedIntValue]};reinterpret_cast<void(*)(void *,const void *)>(image+0x599080)(result,&drop);}
 for(NSDictionary *bonus in awards[@"quest_bonuses"])for(NSDictionary *item in bonus[@"contents"]){ResultDrop drop{[bonus[@"reward_group_id"]unsignedIntValue],[item[@"content_id"]unsignedIntValue]};reinterpret_cast<void(*)(void *,const void *)>(image+0x599080)(result,&drop);}
 return YES;
 }catch(...){return NO;}}@catch(NSException *){return NO;}}

void sao_perform_gameplay_ability(uint32_t id,NSArray *nodes,std::function<void(NSDictionary *)> deliver,SAOReply completion){auto r=installed;if(!r||!r->valid()){completion(nil,failure());return;}r->ability(id,nodes,std::move(deliver),completion);}
