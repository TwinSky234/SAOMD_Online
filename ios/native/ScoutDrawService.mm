#include "ScoutDrawData.hpp"
#include "ScoutDrawDelivery.hpp"
#include "NativeJSON.hpp"
#include "ScoutRoster.hpp"
#include "ScoutDrawService.hpp"
#include "CharacterHydrationState.hpp"
#include "NativeFormationData.hpp"
#include "NativeEquipment.hpp"
#include "NativeEquipmentData.hpp"
#include "ScoutCatalog.hpp"
#include "MedalScoutData.hpp"
#import "TutorialScoutCoordinator.h"
#include "TutorialScoutContract.hpp"
#include "TutorialScoutScreens.hpp"
#import "../backend/SAOScoutArt.h"
#include <memory>
namespace {
BOOL(^__strong scoutProfileCommit)(NSDictionary *);
bool matches(const std::vector<saomd::ScoutRosterRow> &rows,NSArray *mapping,NSDictionary *profile){
  if(![mapping isKindOfClass:NSArray.class]||rows.size()!=mapping.count||rows.size()!=[profile[@"inventory"] count])return false;
  for(const auto &row:rows){bool found=false;
    for(NSDictionary *entry in mapping)if([entry[@"native_user_id"] unsignedIntValue]==row.id){
      if(found||[entry[@"character_id"] unsignedIntValue]!=row.master)return false;found=true;
      bool owned=false;
      for(NSDictionary *item in profile[@"inventory"])if([item[@"character_id"] unsignedIntValue]==row.master){
        if(owned||![item[@"backend_owned_id"] isEqual:entry[@"backend_owned_id"]]||[item[@"level"] unsignedIntValue]!=row.level)return false;
        owned=true;
      }
      if(!owned)return false;
    }
    if(!found)return false;
  }
  return true;
}
// Receipt-only adapter: no network request, charge, grant or journal ack here.
// nativeAfter is a proposed stable-ID mapping, NOT proof of hydration. The
// original callback constructs the character; only its readback can confirm it.
// A new-character receipt already applied fails the before-state check. A
// duplicate-only receipt still needs the durable journal's replay decision;
// matching identity/level alone cannot prove duplicate-item delivery.
class CapturedDraw final {
  saomd::ScoutDrawDelivery reply;
public:
  std::uintptr_t image;void *api=nullptr;std::uint32_t banner=0,count=0,route=2;std::uint64_t uid=0;const void *user=nullptr;
  CapturedDraw(const void *container,std::uintptr_t image,bool tutorial=false):reply(container,reinterpret_cast<void *>(image+0x11bad78)),image(image){
    void *original=nullptr;
    std::memcpy(&original,static_cast<const unsigned char *>(container)+24,8);
    std::memcpy(&api,static_cast<const unsigned char *>(original)+8,8);
    std::memcpy(&banner,static_cast<const unsigned char *>(original)+0x14,4);
    if(!api||reinterpret_cast<void *(*)()>(image+0x3fbe0c)()!=api)throw std::invalid_argument("Scout API owner changed");
    auto type=saomd::scoutRead<std::uint32_t>(original,0x10),countType=saomd::scoutRead<std::uint32_t>(original,0x18);
    route=tutorial?4:type==11&&SAOMedalForScout(@(banner))?11:2;
    if(type!=route||(tutorial?(banner!=4005||countType!=1):route==11?countType!=1:(countType!=1&&countType!=2)))throw std::invalid_argument("Unsupported Scout selection");
    count=countType==1?1:11;uid=saomd::scoutRead<std::uint64_t>(api,0x80);user=saomd::scoutRead<const void *>(api,0x60);
    if(!uid||!user)throw std::invalid_argument("Scout native owner unavailable");
  }
  bool live()const{return reinterpret_cast<void *(*)()>(image+0x3fbe0c)()==api&&
    saomd::scoutRead<std::uint64_t>(api,0x80)==uid&&saomd::scoutRead<const void *>(api,0x60)==user;}
  void fail(){if(live())reply.fail(reinterpret_cast<saomd::ScoutDrawParser>(image+0x5c453c));}
  NSString *formation()const{return live()?sao_read_original_formation_witness(image)[@"formation_digest"]:nil;}
  bool selectedLottery()const{
    if(!live())return false;
    // The real GameApi consumer dereferences the selected catalogue entry.
    // Delivering before its list has loaded would crash even with valid JSON.
    std::uintptr_t begin=0,end=0;
    std::memcpy(&begin,static_cast<const unsigned char *>(api)+0x340,8);
    std::memcpy(&end,static_cast<const unsigned char *>(api)+0x348,8);
    if(!begin||end<begin||(end-begin)%8||(end-begin)/8>128)return false;
    bool found=false;
    for(auto at=begin;at<end;at+=8){const unsigned char *lottery=nullptr;std::memcpy(&lottery,reinterpret_cast<void *>(at),8);
      if(!lottery)return false;std::uint32_t id=0,type=0;std::memcpy(&id,lottery+0x30,4);std::memcpy(&type,lottery+0x34,4);
      if(id==banner){if(found||type!=route)return false;found=true;}}
    return found;
  }
  bool deliver(NSDictionary *receipt,NSDictionary *selection,NSDictionary *before,NSDictionary *after,NSArray *nativeBefore,NSArray *nativeAfter){
    if((route!=2&&route!=11)||((route==11)!=(selection[@"medal"]!=nil))||![selection[@"client_id"]isEqual:@(banner)]||
       ![selection[@"count"]isEqual:@(count)]||!selectedLottery())return false;
    return applyBody(SAOScoutDrawData(receipt,selection,before,after,nativeBefore,nativeAfter),before,after,nativeBefore,nativeAfter);
  }
  bool deliverTutorial(NSDictionary *receipt,NSDictionary *before,NSDictionary *after,NSArray *nativeBefore,NSArray *nativeAfter){
    if(route!=4||banner!=4005||count!=1||!selectedLottery())return false;
    return applyBody(SAOTutorialScoutDrawData(receipt,before,after,nativeBefore,nativeAfter),before,after,nativeBefore,nativeAfter);
  }
  bool resumeTutorial(NSDictionary *state){
    if(route!=4||banner!=4005||count!=1||!selectedLottery()||![state[@"phase"]isEqual:@"DELIVERED"]||
       ![formation()isEqual:state[@"formation_digest"]])return false;
    auto rows=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
    if(!matches(rows,state[@"native_after"],state[@"after"])||
      saomd::scoutRead<std::int32_t>(api,0x620)!=[state[@"after"][@"player"][@"diamonds"]intValue])return false;
    auto body=saomd::nativeJSONMap(SAOTutorialScoutDrawData(state[@"receipt"],state[@"before"],state[@"after"],state[@"native_before"],state[@"native_after"]));
    return reply.present(body.asMap(),reinterpret_cast<saomd::ScoutDrawParser>(image+0x5c453c),[this](saomd::OriginalLotteryResult &result,bool ok,std::int32_t code,const std::string &message){
      if(!ok)throw std::runtime_error("Tutorial result parser rejected recovery");
      // Original 43438c..434390 copies callback banner/countType into +28.
      // Type4 uses drawLotteryEventName, not the storage event (types17..19).
      std::uint32_t identity[2]={4005,1};std::memcpy(reinterpret_cast<unsigned char *>(&result)+0x28,identity,sizeof(identity));
      std::string event("GameApiEvent::drawLotteryEventName");
      reinterpret_cast<void(*)(void *,const std::string &,saomd::OriginalLotteryResult *,bool,bool,const std::string &,std::int32_t)>(image+0x4026a4)(nullptr,event,&result,true,false,message,code);
    });
  }
private:
  bool applyBody(NSDictionary *body,NSDictionary *before,NSDictionary *after,NSArray *nativeBefore,NSArray *nativeAfter){
    if(!live())return false;
    auto master=reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c);
    auto level=reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74);
    auto oldRoster=saomd::readScoutRoster(api,master,level);
    if(!matches(oldRoster,nativeBefore,before))return false;
    NSString *formationBefore=SAONativeFormationWitness(saomd::readNativeFormations(api,oldRoster))[@"formation_digest"];
    auto equipmentBefore=saomd::readNativeEquipment(api,oldRoster);
    if(!formationBefore)return false;
    std::unordered_map<std::uint32_t,saomd::CharacterHydrationState> preserved;
    for(const auto &row:oldRoster)preserved.emplace(row.id,saomd::readCharacterHydrationState(row.object,master));
    auto native=saomd::nativeJSONMap(body);
    // Original result items retain their full ValueMap. Preserve native-only
    // collections for existing characters; the backend's compact owned profile
    // has no authoritative replacement for these upgrade/color/quest records.
    saomd::NativeValueMap root=native.asMap(),data=root.at("data").asMap();
    saomd::NativeValueVector items=data.at("items").asVector();
    for(std::size_t i=0;i<items.size();++i){
      auto id=[body[@"data"][@"items"][i][@"user_data_id"] unsignedIntValue];auto found=preserved.find(id);
      if(found!=preserved.end()){
        auto map=items[i].asMap();for(auto &entry:saomd::characterHydrationOverlay(found->second))map.insert_or_assign(entry.first,std::move(entry.second));
        items[i]=saomd::NativeValue::map(std::move(map));
      }
    }
    data.insert_or_assign("items",saomd::NativeValue::vector(std::move(items)));root.insert_or_assign("data",saomd::NativeValue::map(std::move(data)));
    if(!reply.deliver(root,reinterpret_cast<saomd::ScoutDrawParser>(image+0x5c453c)))return false;
    auto newRoster=saomd::readScoutRoster(api,master,level);
    if(!saomd::scoutRosterPreserved(oldRoster,newRoster)||!matches(newRoster,nativeAfter,after))return false;
    if(!saomd::equipmentPreservedByCharacterScout(equipmentBefore,saomd::readNativeEquipment(api,newRoster)))return false;
    if(![SAONativeFormationWitness(saomd::readNativeFormations(api,newRoster))[@"formation_digest"] isEqual:formationBefore])return false;
    for(const auto &row:newRoster){auto found=preserved.find(row.id);
      if(found!=preserved.end()&&!(saomd::readCharacterHydrationState(row.object,master)==found->second))return false;}
    return true;
  }
};
}
extern "C" void sao_set_scout_profile_commit(BOOL(^commit)(NSDictionary *)){if(NSThread.isMainThread)scoutProfileCommit=[commit copy];}
extern "C" bool sao_request_original_tutorial_scout(SAOBackendClient *client,SAOStartupLedger *ledger,
 const void *container,std::uintptr_t image,BOOL(^current)(void),BOOL(^resources)(NSDictionary *),SAOReply completion) noexcept {
 if(!NSThread.isMainThread||!client||!ledger||!container||!image||!current||!resources||!completion||!scoutProfileCommit)return false;
 try{
  auto draw=std::shared_ptr<CapturedDraw>(new CapturedDraw(container,image,true),[](CapturedDraw *p){
   if(NSThread.isMainThread)delete p;else dispatch_async(dispatch_get_main_queue(),^{delete p;});
  });
  NSDictionary *owner=[[client existingPublicOwner:nil]copy];NSString *player=owner[@"player_id"],*formation=[draw->formation()copy];
  if(!SAOTutorialScoutEnrollment(ledger,player)){
    draw->fail();completion(nil,[NSError errorWithDomain:@"org.saomd.tutorial-screen" code:6 userInfo:nil]);return true;
  }
  BOOL(^live)(void)=^BOOL{return current()&&draw->live()&&[[client existingPublicOwner:nil]isEqual:owner]&&[draw->formation()isEqual:formation];};
  NSURL *support=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
  NSURL *directory=[support URLByAppendingPathComponent:@"SAOMDOnline/tutorial-scout-v1" isDirectory:YES];
  auto selection=saomd::tutorialScoutSelection(player);
  if(!player||!formation||!support||!live()||!draw->selectedLottery()||!resources(selection)){draw->fail();completion(nil,[NSError errorWithDomain:@"org.saomd.tutorial-screen" code:1 userInfo:nil]);return true;}
  SAOTutorialScoutCoordinator *coordinator=[[SAOTutorialScoutCoordinator alloc]initWithDirectory:directory];
  SAOScoutJournal *journal=[[SAOScoutJournal alloc]initForTutorialWithDirectory:directory];
  SAOReply finish=^(NSDictionary *result,NSError *error){
   try{if(!error&&[result[@"ui_resume_required"]boolValue]){
    NSError *readError=nil;NSDictionary *state=[journal snapshotForOwner:player error:&readError];
    if(readError||!live()||!draw->resumeTutorial(state))error=readError?:[NSError errorWithDomain:@"org.saomd.tutorial-screen" code:2 userInfo:nil];
   }if(error)draw->fail();}catch(...){error=[NSError errorWithDomain:@"org.saomd.tutorial-screen" code:3 userInfo:nil];draw->fail();}
   completion(error?nil:result,error);
  };
  void(^start)(NSDictionary *,NSArray *)=^(NSDictionary *before,NSArray *mapping){
   [coordinator startWithClient:client ledger:ledger before:before nativeBefore:mapping formationDigest:formation current:live
    readWitness:^NSDictionary *{return live()?sao_read_captured_scout_witness(draw.get(),formation):nil;}
    apply:^BOOL(NSDictionary *t,NSDictionary *p,NSArray *m){return live()&&resources(selection)&&draw->deliverTutorial(t[@"receipt"],t[@"before"],p,t[@"native_before"],m);}
    checkpoint:^BOOL(NSDictionary *p){return live()&&scoutProfileCommit(p);} completion:finish];
  };
  NSError *error=nil;NSDictionary *saved=[journal snapshotForOwner:player error:&error];
  if(error){finish(nil,error);return true;}if(saved){start(nil,nil);return true;}
  [client readPath:@"/saomd-api/v1/owned-profile" completion:^(NSDictionary *before,NSError *error){
   if(error||!live()){finish(nil,error?:[NSError errorWithDomain:@"org.saomd.tutorial-screen" code:4 userInfo:nil]);return;}
   try{
    auto rows=saomd::readScoutRoster(draw->api,reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
    NSMutableArray *mapping=[NSMutableArray array];
    for(const auto &row:rows){NSDictionary *found=nil;for(NSDictionary *item in before[@"inventory"])if([item[@"character_id"]unsignedIntValue]==row.master){if(found)throw std::invalid_argument("Ambiguous starter");found=item;}
     if(!found)throw std::invalid_argument("Missing starter");[mapping addObject:@{@"native_user_id":@(row.id),@"character_id":@(row.master),@"backend_owned_id":found[@"backend_owned_id"]}];}
    start(before,mapping);
   }catch(...){finish(nil,[NSError errorWithDomain:@"org.saomd.tutorial-screen" code:5 userInfo:nil]);}
  }];return true;
 }catch(...){return false;}
}
extern "C" bool sao_fail_original_scout_draw(const void *container,std::uintptr_t image) noexcept{
 if(!NSThread.isMainThread||!container||!image)return false;
 try{saomd::ScoutDrawDelivery reply(container,reinterpret_cast<void *>(image+0x11bad78));reply.fail(reinterpret_cast<saomd::ScoutDrawParser>(image+0x5c453c));return true;}catch(...){return false;}
}
extern "C" void *sao_capture_original_scout_draw(const void *container,std::uintptr_t image) noexcept {
  if(!container||!image||!NSThread.isMainThread)return nullptr;
  try{return new CapturedDraw(container,image);}catch(...){return nullptr;}
}
extern "C" void *sao_capture_original_tutorial_scout_draw(const void *container,std::uintptr_t image) noexcept {
  if(!container||!image||!NSThread.isMainThread)return nullptr;
  try{return new CapturedDraw(container,image,true);}catch(...){return nullptr;}
}
extern "C" bool sao_deliver_captured_tutorial_scout_draw(void *handle,NSDictionary *receipt,
    NSDictionary *before,NSDictionary *after,NSArray *nativeBefore,NSArray *nativeAfter) noexcept {
  if(!handle||!NSThread.isMainThread)return false;
  try{return static_cast<CapturedDraw *>(handle)->deliverTutorial(receipt,before,after,nativeBefore,nativeAfter);}catch(...){return false;}
}
extern "C" void sao_release_original_scout_draw(void *handle) noexcept {
  if(handle&&NSThread.isMainThread)delete static_cast<CapturedDraw *>(handle);
}
extern "C" bool sao_deliver_captured_scout_draw(void *handle,NSDictionary *receipt,NSDictionary *selection,
    NSDictionary *before,NSDictionary *after,NSArray *nativeBefore,NSArray *nativeAfter) noexcept {
  if(!handle||!NSThread.isMainThread)return false;
  try{return static_cast<CapturedDraw *>(handle)->deliver(receipt,selection,before,after,nativeBefore,nativeAfter);}catch(...){return false;}
}
extern "C" NSDictionary *sao_read_captured_scout_witness(void *handle,NSString *formation) noexcept {
  if(!handle||!NSThread.isMainThread||![formation isKindOfClass:NSString.class]||
    [formation rangeOfString:@"^[a-f0-9]{64}$" options:NSRegularExpressionSearch].location==NSNotFound)return nil;
  try{
    auto &draw=*static_cast<CapturedDraw *>(handle);auto api=draw.api;
    if(!draw.live())return nil;
    auto rows=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(draw.image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(draw.image+0xcc74));
    NSDictionary *actualFormation=SAONativeFormationWitness(saomd::readNativeFormations(api,rows));
    if(![actualFormation[@"formation_digest"] isEqual:formation])return nil;
    auto items=saomd::readScoutItems(api,reinterpret_cast<saomd::ScoutLevelGetter>(draw.image+0xcc74));
    auto wallet=saomd::scoutRead<std::int32_t>(api,0x620);if(wallet<0)return nil;
    NSMutableArray *roster=[NSMutableArray array],*balances=[NSMutableArray array];
    for(const auto &row:rows)[roster addObject:@{@"native_user_id":@(row.id),@"character_id":@(row.master),@"level":@(row.level)}];
    for(const auto &item:items)[balances addObject:@{@"master_item_id":@(item.master),@"amount":@(item.amount)}];
    return @{@"native_owner":[NSString stringWithFormat:@"%llu",static_cast<unsigned long long>(saomd::scoutRead<std::uint64_t>(api,0x80))],
      @"wallet":@(wallet),@"formation_digest":formation,@"roster":roster,@"items":balances};
  }catch(...){return nil;}
}
// Synchronous compatibility entry. Async callers must use the capture API.
extern "C" bool sao_deliver_original_scout_draw(const void *container,std::uintptr_t image,
    NSDictionary *receipt,NSDictionary *selection,NSDictionary *before,NSDictionary *after,
    NSArray *nativeBefore,NSArray *nativeAfter) noexcept {
  std::unique_ptr<CapturedDraw> draw(static_cast<CapturedDraw *>(sao_capture_original_scout_draw(container,image)));
  return draw&&sao_deliver_captured_scout_draw(draw.get(),receipt,selection,before,after,nativeBefore,nativeAfter);
}
extern "C" void sao_resume_captured_scout_draw(void *handle,SAOBackendClient *client,SAOScoutNativeJournal *journal,
    NSArray *mapping,NSString *(^formationRead)(void),SAOReply completion) noexcept {
  if(!NSThread.isMainThread)return; // Caller retains ownership off-thread.
  // Native callback clones may be released by HTTP block cleanup on another
  // queue. Dispatch their actual destruction back to the original render thread.
  std::shared_ptr<void> hold(handle,[](void *p){
    if(NSThread.isMainThread)sao_release_original_scout_draw(p);
    else dispatch_async(dispatch_get_main_queue(),^{sao_release_original_scout_draw(p);});
  });
  if(!handle||!client||!journal||!formationRead||!completion){
    if(completion)completion(nil,[NSError errorWithDomain:@"org.saomd.scout-native-coordinator" code:2 userInfo:nil]);return;
  }
  SAOScoutNativeCoordinator *coordinator=[[SAOScoutNativeCoordinator alloc]initWithJournal:journal];coordinator.profileReady=scoutProfileCommit;
  [coordinator finishWithClient:client mapping:mapping readWitness:^NSDictionary *{
    return sao_read_captured_scout_witness(hold.get(),formationRead());
  } apply:^BOOL(NSDictionary *transaction,NSDictionary *profile,NSArray *native){
    return sao_deliver_captured_scout_draw(hold.get(),transaction[@"receipt"],transaction[@"selection"],transaction[@"before"],profile,transaction[@"native_before"],native);
  } completion:completion];
}
extern "C" bool sao_request_original_scout_draw(SAOBackendClient *client,SAOScoutNativeJournal *journal,
    const void *container,std::uintptr_t image,NSDictionary *images,NSArray *nativeBefore,
    BOOL(^current)(void),BOOL(^resourcesReady)(NSDictionary *selection),SAOReply completion) noexcept {
  if(!NSThread.isMainThread||!client||!journal||!container||!image||!current||!resourcesReady||!completion)return false;
  try{
    if(![images isKindOfClass:NSDictionary.class]||![nativeBefore isKindOfClass:NSArray.class]||
       ![NSJSONSerialization isValidJSONObject:@[images,nativeBefore]])return false;
    NSData *bytes=[NSJSONSerialization dataWithJSONObject:@[images,nativeBefore] options:0 error:nil];
    if(!bytes||bytes.length>2097152)return false;
    NSArray *inputs=[NSJSONSerialization JSONObjectWithData:bytes options:0 error:nil];
    NSDictionary *owner=[[client existingPublicOwner:nil] copy];if(!owner||!current())return false;
    auto draw=std::shared_ptr<CapturedDraw>(new CapturedDraw(container,image),[](CapturedDraw *p){
      if(NSThread.isMainThread)delete p;else dispatch_async(dispatch_get_main_queue(),^{delete p;});
    });
    SAOReply downstream=[completion copy];
    completion=^(NSDictionary *result,NSError *error){
      // A failed preflight must release the ORIGINAL pending Scout UI as well.
      // Once the native success callback ran, fail() cannot invoke it again.
      if(error)try{draw->fail();}catch(...){}
      downstream(result,error);
    };
    NSString *formation=[draw->formation() copy];if(!formation)return false;
    BOOL(^live)(void)=^BOOL{return NSThread.isMainThread&&current()&&draw->live()&&
      [[client existingPublicOwner:nil] isEqual:owner]&&[draw->formation() isEqual:formation];};
    NSError *(^unavailable)(void)=^NSError *{return [NSError errorWithDomain:@"org.saomd.scout-action" code:1
      userInfo:@{NSLocalizedDescriptionKey:@"Scout delivery unavailable or pending"}];};
    // No POST before both reads and native/resource preflight. The backend
    // compares the saved catalogue digest again inside the draw transaction.
    [client pendingScoutWithCompletion:^(NSDictionary *pending,NSError *pendingError){
      if(pendingError||!live()){completion(nil,pendingError?:unavailable());return;}
      if([pending[@"pending"]boolValue]){
        NSDictionary *saved=pending[@"transaction"],*selection=saved[@"selection"];
        if(![saved[@"owner"]isEqual:owner[@"player_id"]]||![saved[@"formation_digest"]isEqual:formation]||
           [selection[@"client_id"]unsignedIntValue]!=draw->banner||[selection[@"count"]unsignedIntValue]!=draw->count||
           ((draw->route==11)!=(selection[@"medal"]!=nil))||!resourcesReady(selection)){
          completion(nil,unavailable());return;
        }
        SAOScoutNativeCoordinator *coordinator=[[SAOScoutNativeCoordinator alloc]initWithJournal:journal];coordinator.profileReady=scoutProfileCommit;
        [coordinator finishWithClient:client mappingForTransaction:^NSArray *(NSDictionary *transaction,NSDictionary *profile){
          return live()&&[transaction[@"request_key"]isEqual:saved[@"request_key"]]?SAOScoutNativeMapping(transaction[@"native_before"],profile):nil;
        } readWitness:^NSDictionary *{return live()?sao_read_captured_scout_witness(draw.get(),formation):nil;}
          apply:^BOOL(NSDictionary *transaction,NSDictionary *profile,NSArray *mapping){
            return live()&&resourcesReady(selection)&&draw->deliver(transaction[@"receipt"],selection,transaction[@"before"],profile,transaction[@"native_before"],mapping);
          } completion:completion];return;
      }
    [client readPath:draw->route==11?SAOMedalCatalogPath():@"/saomd-api/v1/scout/catalog?capability=step_up_v1" completion:^(NSDictionary *catalog,NSError *catalogError){
      if(catalogError||!live()){completion(nil,catalogError?:unavailable());return;}
      NSDictionary *selection=nil;
      try{
        if(draw->route==11){
         if(![catalog[@"scope"]isEqual:@"registered-medal-scout"])throw std::invalid_argument("Medal Scout catalog unavailable");
         for(NSDictionary *entry in catalog[@"banners"])if([entry[@"id"]isEqual:@(draw->banner)]){
          selection=SAOMedalScoutSelection(entry,owner[@"player_id"]);break;
         }
         auto medal=selection[@"medal"];auto witness=sao_read_captured_scout_witness(draw.get(),formation);
         bool matchesBalance=false;
         for(NSDictionary *row in witness[@"items"])
          if([row[@"master_item_id"]isEqual:medal[@"id"]]&&[row[@"amount"]isEqual:medal[@"before"]])matchesBalance=true;
         if(!selection||[medal[@"before"]unsignedIntValue]<10||!matchesBalance||!draw->selectedLottery())
          throw std::invalid_argument("Medal Scout balance mismatch");
        }else{
         NSMutableDictionary *resolved=[inputs[0]mutableCopy];for(NSDictionary *banner in catalog[@"banners"]){
          NSString *key=banner[@"art"][@"key"],*path=SAOScoutArtPath(key);if(path)resolved[key]=path;}
         selection=SAOScoutSelectionData(catalog,resolved,owner[@"player_id"],draw->banner,draw->count);
        }
        if(!resourcesReady(selection)||!live())throw std::invalid_argument("Scout resources unavailable");
      }catch(...){completion(nil,unavailable());return;}
      [client readPath:@"/saomd-api/v1/owned-profile" completion:^(NSDictionary *before,NSError *profileError){
        if(profileError||!live()){completion(nil,profileError?:unavailable());return;}
        NSArray *nativeBefore=inputs[1];
        try{
          auto rows=saomd::readScoutRoster(draw->api,reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
          if(!nativeBefore.count){NSMutableArray *observed=[NSMutableArray array];
            for(const auto &row:rows){NSDictionary *found=nil;for(NSDictionary *owned in before[@"inventory"])if([owned[@"character_id"]unsignedIntValue]==row.master){if(found)throw std::invalid_argument("Duplicate owned character");found=owned;}
              if(!found)throw std::invalid_argument("Missing owned character");
              [observed addObject:@{@"native_user_id":@(row.id),@"character_id":@(row.master),@"backend_owned_id":found[@"backend_owned_id"]}];}
            nativeBefore=[observed copy];
          }
          if(![before[@"player"][@"id"] isEqual:owner[@"player_id"]]||!matches(rows,nativeBefore,before)||
             [before[@"player"][@"diamonds"] longLongValue]!=saomd::scoutRead<std::int32_t>(draw->api,0x620))
            throw std::invalid_argument("Scout native profile mismatch");
        }catch(...){completion(nil,unavailable());return;}
        [client prepareScoutSelection:selection before:before nativeRoster:nativeBefore formationDigest:formation completion:^(NSDictionary *prepared,NSError *prepareError){
          if(prepareError||!live()){completion(nil,prepareError?:unavailable());return;}
          NSString *requestKey=prepared[@"request_key"];
          if(!requestKey){completion(nil,unavailable());return;}
          SAOScoutNativeCoordinator *coordinator=[[SAOScoutNativeCoordinator alloc]initWithJournal:journal];coordinator.profileReady=scoutProfileCommit;
          [coordinator finishWithClient:client mappingForTransaction:^NSArray *(NSDictionary *transaction,NSDictionary *profile){
            if(!live()||![transaction[@"request_key"] isEqual:requestKey]||![transaction[@"owner"] isEqual:owner[@"player_id"]]||
               ![transaction[@"selection"] isEqual:selection])return nil;
            return SAOScoutNativeMapping(transaction[@"native_before"],profile);
          } readWitness:^NSDictionary *{
            return live()?sao_read_captured_scout_witness(draw.get(),formation):nil;
          } apply:^BOOL(NSDictionary *transaction,NSDictionary *profile,NSArray *mapping){
            return live()&&resourcesReady(selection)&&live()&&draw->deliver(transaction[@"receipt"],selection,
              transaction[@"before"],profile,transaction[@"native_before"],mapping);
          } completion:completion];
        }];
      }];
    }];
    }];return true;
  }catch(...){return false;}
}
