#include "WeaponScoutService.hpp"
#include "WeaponScoutDrawData.hpp"
#include "WeaponScoutWitness.hpp"
#include "WeaponScoutCatalog.hpp"
#include "WeaponScoutState.hpp"
#include "ArchivedWeaponCatalog.hpp"
#include "ScoutDrawDelivery.hpp"
#include "NativeJSON.hpp"
#include "NativeProfileSnapshot.hpp"
#include "NativeAppDefaults.hpp"
#include "GameplayData.hpp"
#include "GameplayRuntime.h"
#include "MedalScoutData.hpp"
#include "PublicNoticePage.h"
#import "../backend/SAOWeaponScoutJournal.h"
#include <memory>
namespace {
BOOL(^__strong checkpointProfile)(NSDictionary *);
NSError *unavailable(){return [NSError errorWithDomain:@"org.saomd.weapon-scout-action" code:1
 userInfo:@{NSLocalizedDescriptionKey:@"Weapon Scout is unavailable or delivery is pending"}];}
class WeaponCrystalDraw final {
 saomd::ScoutDrawDelivery reply_;
 std::uintptr_t image_;
 void *api_;
 const void *user_;
 std::uint64_t uid_;
 std::uint32_t banner_,route_;
public:
 WeaponCrystalDraw(const void *container,std::uintptr_t image,std::uint32_t banner,bool selectable)
  :reply_(container,reinterpret_cast<void *>(image+0x11bad78)),image_(image),banner_(banner),route_(selectable?16:14){
  const auto target=saomd::scoutRead<const void *>(container,24);
  api_=saomd::scoutRead<void *>(target,8);
  if(saomd::scoutRead<std::uint32_t>(target,0x10)!=route_||
     saomd::scoutRead<std::uint32_t>(target,0x14)!=banner_||
     saomd::scoutRead<std::uint32_t>(target,0x18)!=1||!api_||
     reinterpret_cast<void *(*)()>(image_+0x3fbe0c)()!=api_)
   throw std::invalid_argument("Unexpected Weapon Record Crystal draw");
  user_=saomd::scoutRead<const void *>(api_,0x60);
  uid_=saomd::scoutRead<std::uint64_t>(api_,0x80);
  if(!uid_||!user_)throw std::invalid_argument("Weapon Record Crystal owner unavailable");
 }
 bool live()const{return reinterpret_cast<void *(*)()>(image_+0x3fbe0c)()==api_&&
  saomd::scoutRead<const void *>(api_,0x60)==user_&&saomd::scoutRead<std::uint64_t>(api_,0x80)==uid_;}
 bool matchesLottery(std::uint32_t currency)const{
  if(!live())return false;
  const auto begin=saomd::scoutRead<std::uintptr_t>(api_,0x340),end=saomd::scoutRead<std::uintptr_t>(api_,0x348);
  if(!begin||end<begin||(end-begin)%8||(end-begin)/8>128)return false;
  bool found=false;
  for(auto at=begin;at<end;at+=8){
   const auto lottery=saomd::scoutRead<const void *>(reinterpret_cast<const void *>(at),0);
   if(!lottery)return false;
   if(saomd::scoutRead<std::uint32_t>(lottery,0x30)!=banner_)continue;
   const auto price=saomd::scoutRead<std::uintptr_t>(lottery,0x18),priceEnd=saomd::scoutRead<std::uintptr_t>(lottery,0x20);
   if(found||saomd::scoutRead<std::uint32_t>(lottery,0x34)!=route_||!price||priceEnd<price||priceEnd-price<0x2c)return false;
   const auto first=reinterpret_cast<const void *>(price);
   if(saomd::scoutRead<std::uint32_t>(first,0)!=route_||saomd::scoutRead<std::uint32_t>(first,0x28)!=currency)return false;
   found=true;
  }
  return found;
 }
 void fail(){if(live())reply_.fail(reinterpret_cast<saomd::ScoutDrawParser>(image_+0x5c453c));}
 bool present(NSDictionary *receipt,NSDictionary *offer,NSDictionary *selection,NSString *owner){
  const auto award=receipt[@"awards"][@"weapon_crystal"];
  const auto master=award[@"master_equipment_id"],native=award[@"native_id"],currency=offer[@"item_id"];
  if(![receipt[@"operation"]isEqual:@"weapon-crystal"]||![receipt[@"request"][@"selection"]isEqual:selection]||
     !SAOValidGameplayReceipt(receipt,owner)||![award[@"item_id"]isEqual:currency]||![award[@"cost"]isEqual:offer[@"cost"]]||
     !matchesLottery([currency unsignedIntValue]))return false;
  bool featured=false;
  for(NSDictionary *choice in offer[@"choices"])if([choice[@"master_equipment_id"]isEqual:master])featured=true;
  if(!featured)return false;
  const auto observed=SAONativeProfileSnapshot(image_,api_,SAONativeAppDefaults(image_));
  if(![SAOGameplayReceiptWitness(observed,receipt)isEqual:receipt[@"after"]])return false;
  NSNumber *balance=@0;
  for(NSDictionary *item in receipt[@"after"][@"items"])if([item[@"master_item_id"]isEqual:currency])balance=item[@"amount"];
  BOOL isNew=YES;
  for(NSDictionary *item in receipt[@"before"][@"equipment"])if([item[@"master_equipment_id"]isEqual:master])isNew=NO;
  // The server's Weapon Record Crystal catalog accepts only verified four-star weapons.
  NSDictionary *result=@{@"master_data_id":master,@"user_data_id":native,@"id":native,
   @"character_replace_item_id":@0,@"replace_item_amount":@0,@"item_type":@2,@"amount":@1,@"total":@1,
   @"animation_rarity":@4,@"level":@1,@"is_new":@(isNew),@"is_evolution":@NO};
  auto body=saomd::nativeJSONMap(@{@"data":@{@"items":@[result],@"remain_resource":balance}});
  // Gameplay already granted and checkpointed the equipment and debited the crystal wallet.
  // Replay only the stock result event, bypassing the ownership consumer at 0x434230.
  return reply_.present(body.asMap(),reinterpret_cast<saomd::ScoutDrawParser>(image_+0x5c453c),
   [this](saomd::OriginalLotteryResult &result,bool ok,std::int32_t code,const std::string &message){
    if(!ok)throw std::runtime_error("Weapon Record Crystal result parser rejected the receipt");
    const std::uint32_t identity[2]={banner_,1};
    std::memcpy(reinterpret_cast<unsigned char *>(&result)+0x28,identity,sizeof(identity));
    const std::string event("GameApiEvent::drawLotteryEventName");
    reinterpret_cast<void(*)(void *,const std::string &,saomd::OriginalLotteryResult *,bool,bool,const std::string &,std::int32_t)>
     (image_+0x4026a4)(nullptr,event,&result,true,false,message,code);
   });
 }
};
class WeaponDraw {
 saomd::ScoutDrawDelivery callback_;
 const void *user_;std::uint64_t uid_;
public:
 std::uintptr_t image;void *api;std::uint32_t count,banner,route;bool tutorial=false;
 WeaponDraw(const void *container,std::uintptr_t base):callback_(container,reinterpret_cast<void *>(base+0x11bad78)),image(base){
  auto target=saomd::scoutRead<const void *>(container,24);api=saomd::scoutRead<void *>(target,8);
  auto type=saomd::scoutRead<std::uint32_t>(target,0x10),banner=saomd::scoutRead<std::uint32_t>(target,0x14),kind=saomd::scoutRead<std::uint32_t>(target,0x18);
  tutorial=type==5&&banner==555105&&kind==1;this->banner=banner;route=type;
  if((!tutorial&&(type!=1||(banner!=555101&&!saomd::archivedWeaponRotation(banner))||(kind!=1&&kind!=2)))||!api||reinterpret_cast<void *(*)()>(image+0x3fbe0c)()!=api)
    throw std::invalid_argument("Unsupported weapon selection");
  if(tutorial){auto manager=saomd::scoutRead<const void *>(reinterpret_cast<void *>(image),0x139d758);
   if(!manager||saomd::scoutRead<std::uint32_t>(manager,0x18)!=15)throw std::invalid_argument("Equipment tutorial is not active");}
  count=kind==1?1:11;uid_=saomd::scoutRead<std::uint64_t>(api,0x80);user_=saomd::scoutRead<const void *>(api,0x60);
  if(!uid_||!user_)throw std::invalid_argument("Weapon native owner unavailable");
 }
 bool live()const{return reinterpret_cast<void *(*)()>(image+0x3fbe0c)()==api&&
   saomd::scoutRead<std::uint64_t>(api,0x80)==uid_&&saomd::scoutRead<const void *>(api,0x60)==user_;}
 void fail(){if(live())callback_.fail(reinterpret_cast<saomd::ScoutDrawParser>(image+0x5c453c));}
 NSDictionary *read()const{if(!live())return nil;return SAOWeaponScoutWitness(SAONativeProfileSnapshot(image,api,SAONativeAppDefaults(image)));}
 bool mastersReady()const{if(!live())return false;auto master=reinterpret_cast<void *(*)()>(image+0x66409c)();if(!master)return false;
  auto find=reinterpret_cast<void *(*)(void *,std::uint32_t)>(image+0xca94);
  for(auto row:saomd::ArchivedWeaponMasters)if(!find(master,row.master))return false;
  if(auto rotation=saomd::archivedWeaponRotation(banner))
   for(std::size_t i=0;i<rotation->featuredCount;++i)if(!find(master,rotation->featured[i].master))return false;
  return true;}
 bool deliver(NSDictionary *tx){
  auto observed=read();if(!observed||[tx[@"request"][@"count"] unsignedIntValue]!=count||tutorial!=[tx[@"request"][@"mode"]isEqual:@"tutorial-equipment-v1"])return false;
  // The original result consumer dereferences its selected Lottery. Never
  // invoke it with an unloaded or differently typed catalogue entry.
  auto b=saomd::scoutRead<std::uintptr_t>(api,0x340),e=saomd::scoutRead<std::uintptr_t>(api,0x348);
  if(!b||e<b||(e-b)%8||(e-b)/8>128)return false;unsigned found=0;
  for(auto at=b;at<e;at+=8){auto lottery=saomd::scoutRead<const void *>(reinterpret_cast<void *>(at),0);if(!lottery)return false;
   if(saomd::scoutRead<std::uint32_t>(lottery,0x30)==banner){if(saomd::scoutRead<std::uint32_t>(lottery,0x34)!=route)return false;++found;}}
  if(found!=1||!mastersReady())return false;
  auto roster=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
  auto oldEquipment=saomd::readNativeEquipment(api,roster);
  auto data=SAOWeaponScoutDrawData(tx[@"request"],tx[@"receipt"],tx[@"owner"],observed);
  auto value=saomd::nativeJSONMap(data);
  if(!callback_.deliver(value.asMap(),reinterpret_cast<saomd::ScoutDrawParser>(image+0x5c453c))||!live())return false;
  std::vector<saomd::NativeEquipmentRecord> granted;
  for(NSDictionary *row in tx[@"receipt"][@"results"])granted.push_back({[row[@"native_id"] unsignedIntValue],[row[@"master_equipment_id"] unsignedIntValue],1,false});
  auto now=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
  return saomd::scoutRosterPreserved(roster,now)&&saomd::weaponScoutReadback(oldEquipment,saomd::readNativeEquipment(api,now),granted)&&
    [read() isEqual:SAOWeaponScoutExpectedWitness(tx[@"request"],tx[@"receipt"],tx[@"owner"])];
 }
 bool resume(NSDictionary *tx){
  if(!tutorial||![tx[@"request"][@"mode"]isEqual:@"tutorial-equipment-v1"]||!live())return false;
  auto expected=SAOWeaponScoutExpectedWitness(tx[@"request"],tx[@"receipt"],tx[@"owner"]);
  if(!expected||![read()isEqual:expected])return false;
  auto before=[expected mutableCopy];before[@"wallet"]=tx[@"request"][@"expected_balance"];before[@"equipment"]=tx[@"request"][@"equipment"];
  auto body=saomd::nativeJSONMap(SAOWeaponScoutDrawData(tx[@"request"],tx[@"receipt"],tx[@"owner"],before));
  return callback_.present(body.asMap(),reinterpret_cast<saomd::ScoutDrawParser>(image+0x5c453c),[this](saomd::OriginalLotteryResult &result,bool ok,std::int32_t code,const std::string &message){
   if(!ok)throw std::runtime_error("Equipment tutorial recovery parser failed");
   std::uint32_t id[2]={banner,1};std::memcpy(reinterpret_cast<unsigned char *>(&result)+0x28,id,sizeof(id));
   std::string event("GameApiEvent::drawLotteryEventName");
   reinterpret_cast<void(*)(void *,const std::string &,saomd::OriginalLotteryResult *,bool,bool,const std::string &,std::int32_t)>(image+0x4026a4)(nullptr,event,&result,true,false,message,code);
  });
 }
};

}
extern "C" void sao_set_weapon_scout_profile_commit(BOOL(^commit)(NSDictionary *)){if(NSThread.isMainThread)checkpointProfile=[commit copy];}
extern "C" bool sao_request_original_weapon_crystal_draw(SAOBackendClient *client,const void *container,
    std::uintptr_t image,NSDictionary *quote,std::uint32_t selectedMaster,BOOL(^current)(void),BOOL(^resourcesReady)(void),
    SAOReply completion)noexcept{
 if(!NSThread.isMainThread||!client||!container||!image||!current||!resourcesReady||!completion||
    ![quote isKindOfClass:NSDictionary.class]||![quote[@"kind"]isEqual:@"weapon"]||
    !SAOMedalNumber(quote[@"banner_id"],1))return false;
 @try{try{
  const bool selectable=selectedMaster!=0;
  auto draw=std::make_shared<WeaponCrystalDraw>(container,image,[quote[@"banner_id"]unsignedIntValue],selectable);
  NSDictionary *boundOwner=[[client existingPublicOwner:nil]copy];
  NSString *owner=boundOwner[@"player_id"];
  BOOL(^live)(void)=^BOOL{return NSThread.isMainThread&&current()&&draw->live()&&
   owner&&[[client existingPublicOwner:nil]isEqual:boundOwner];};
  SAOReply fail=^(__unused NSDictionary *receipt,NSError *error){
   @try{try{if(live())draw->fail();}catch(...){}}@catch(NSException *){}
   completion(nil,error?:unavailable());
  };
  NSNumber *event=quote[@"event_id"];
  NSDictionary *catalog=SAOMedalNumber(event,1)?sao_weapon_crystal_catalog(quote[@"catalog"],[event unsignedIntValue],owner):nil;
  NSDictionary *offer=quote[@"offer"];
  NSString *mode=selectable?@"selectable":@"weighted-random";
  if(!catalog||![quote[@"owner"]isEqual:owner]||![offer isKindOfClass:NSDictionary.class]||
     ![catalog[@"offers"]containsObject:offer]||![offer[@"mode"]isEqual:mode]||
     !live()||!resourcesReady()||!draw->matchesLottery([offer[@"item_id"]unsignedIntValue])){
   fail(nil,nil);return true;
  }
  if(selectable){
   NSUInteger matches=0;
   for(NSDictionary *choice in offer[@"choices"])if([choice[@"master_equipment_id"]isEqual:@(selectedMaster)])++matches;
   if(matches!=1){fail(nil,nil);return true;}
  }
  NSDictionary *window=catalog[@"window"];
  NSDictionary *selection=@{@"event_id":event,@"pack_id":window[@"pack_id"],@"revision":window[@"revision"],
   @"offer_id":offer[@"offer_id"],@"master_equipment_id":@(selectedMaster)};
  sao_perform_weapon_crystal(selection,offer[@"choices"],owner,^(NSDictionary *receipt,NSError *error){
   BOOL presented=NO;
   @try{try{
    presented=!error&&live()&&resourcesReady()&&draw->present(receipt,offer,selection,owner);
   }catch(...){}}@catch(NSException *){}
   if(presented)completion(receipt,nil);else fail(nil,error);
  });
  return true;
 }catch(...){return false;}}@catch(NSException *){return false;}
}
extern "C" bool sao_request_original_weapon_draw(SAOBackendClient *client,const void *container,std::uintptr_t image,
    BOOL(^current)(void),BOOL(^resourcesReady)(void),SAOReply completion)noexcept{
 if(!NSThread.isMainThread||!client||!container||!image||!current||!resourcesReady||!completion)return false;
 try{
  auto draw=std::shared_ptr<WeaponDraw>(new WeaponDraw(container,image),[](WeaponDraw *p){if(NSThread.isMainThread)delete p;else dispatch_async(dispatch_get_main_queue(),^{delete p;});});
  NSDictionary *owner=[[client existingPublicOwner:nil] copy];BOOL(^commit)(NSDictionary *)=[checkpointProfile copy];
  __block BOOL completed=NO;SAOReply finish=^(NSDictionary *result,NSError *error){if(completed)return;completed=YES;
   // A recovered grant cannot replay the original equipment consumer merely
   // for animation. Release the pending UI through its failure continuation.
   if(!error&&[result[@"ui_resume_required"]boolValue]&&draw->tutorial){try{if(!draw->resume(result[@"transaction"]))error=unavailable();}catch(...){error=unavailable();}}
   if([result[@"rotation_ended"]isEqual:@YES])error=unavailable();
   if(error||([result[@"ui_resume_required"] boolValue]&&!draw->tutorial))try{draw->fail();}catch(...){}completion(result,error);};
  BOOL(^live)(void)=^BOOL{return NSThread.isMainThread&&current()&&draw->live()&&owner&&[[client existingPublicOwner:nil] isEqual:owner];};
  if(!commit||!live()||!resourcesReady()||!draw->mastersReady()){finish(nil,unavailable());return true;}
  SAOWeaponScoutCoordinator *coordinator=[SAOWeaponScoutCoordinator new];
  void(^recover)(void)=^{[coordinator finishWithClient:client readWitness:^NSDictionary *{return live()?draw->read():nil;}
    apply:^BOOL(NSDictionary *tx){return live()&&resourcesReady()&&draw->deliver(tx);}
    commit:^BOOL(NSDictionary *profile){return live()&&commit(profile);}
    completion:finish];};
  [client pendingWeaponScoutWithCompletion:^(NSDictionary *pending,NSError *error){
   @try{try{
    if(error||!live()){finish(nil,error?:unavailable());return;}
    if(draw->tutorial&&[pending[@"transaction"][@"phase"]isEqual:@"DELIVERED"]&&[pending[@"transaction"][@"request"][@"mode"]isEqual:@"tutorial-equipment-v1"]){
     finish(@{@"ui_resume_required":@YES,@"transaction":pending[@"transaction"]},nil);return;}
    if([pending[@"pending"] boolValue]){
     auto request=pending[@"transaction"][@"request"];
     const auto rotation=saomd::archivedWeaponRotation(draw->banner);
     auto expected=rotation?rotation->digest:saomd::ArchivedWeaponCatalogueDigest;
     if([request[@"count"]unsignedIntValue]!=draw->count||
        ![request[@"catalog_digest"]isEqual:[NSString stringWithUTF8String:expected]]){finish(nil,unavailable());return;}
     recover();return;
    }
    [client readPath:@"/saomd-weapon-scout/catalog" completion:^(NSDictionary *baseCatalog,NSError *catalogError){
     @try{try{
      NSDictionary *catalog=baseCatalog;
      if(saomd::archivedWeaponRotation(draw->banner)){
       catalog=nil;
       for(NSDictionary *candidate in SAOWeaponScoutRotations(baseCatalog,owner[@"player_id"]))
        if([candidate[@"clientId"]isEqual:@(draw->banner)]){catalog=candidate;break;}
      }
      if(catalogError||![catalog[@"clientId"]isEqual:@(draw->tutorial?555101:draw->banner)]||!live()||(draw->tutorial?(!SAOEquipmentTutorialCatalogReady(catalog,owner[@"player_id"])||[catalog[@"tutorial"][@"claimed"]boolValue]):!SAOWeaponScoutCatalogReady(catalog,owner[@"player_id"],draw->count))){finish(nil,catalogError?:unavailable());return;}
      NSDictionary *step=catalog[@"step_up"];
      if(step&&![step isEqual:SAOShownWeaponStepQuote(owner[@"player_id"],draw->banner)]){finish(nil,unavailable());return;}
      NSDictionary *w=draw->read();if(!w||!resourcesReady()||!live())throw std::invalid_argument("Weapon preflight changed");
      NSMutableDictionary *request=[w mutableCopy];request[@"expected_balance"]=w[@"wallet"];[request removeObjectForKey:@"wallet"];
      request[@"version"]=@1;request[@"build"]=@555;request[@"request_key"]=NSUUID.UUID.UUIDString.lowercaseString;
      request[@"catalog_digest"]=catalog[@"catalogDigest"];request[@"count"]=@(draw->count);
      if(draw->tutorial)request[@"mode"]=@"tutorial-equipment-v1";
      if(step)request[@"step_up"]=step;
      if(!SAOWeaponScoutRequestFingerprint(request))throw std::invalid_argument("Weapon funds or capacity unavailable");
      [client prepareWeaponScout:request completion:^(NSDictionary *prepared,NSError *prepareError){
       if(prepareError||!live()){finish(nil,prepareError?:unavailable());return;}recover();
      }];
     }catch(...){finish(nil,unavailable());}}@catch(NSException *e){finish(nil,unavailable());}
    }];
   }catch(...){finish(nil,unavailable());}}@catch(NSException *e){finish(nil,unavailable());}
  }];return true;
 }catch(...){return false;}
}
