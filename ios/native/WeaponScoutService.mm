#include "WeaponScoutService.hpp"
#include "WeaponScoutDrawData.hpp"
#include "WeaponScoutWitness.hpp"
#include "WeaponScoutState.hpp"
#include "ArchivedWeaponCatalog.hpp"
#include "ScoutDrawDelivery.hpp"
#include "NativeJSON.hpp"
#include "NativeProfileSnapshot.hpp"
#include "NativeAppDefaults.hpp"
#import "../backend/SAOWeaponScoutJournal.h"
#include <memory>
namespace {
BOOL(^__strong checkpointProfile)(NSDictionary *);
NSError *unavailable(){return [NSError errorWithDomain:@"org.saomd.weapon-scout-action" code:1
 userInfo:@{NSLocalizedDescriptionKey:@"Weapon Scout is unavailable or delivery is pending"}];}
class WeaponDraw {
 saomd::ScoutDrawDelivery callback_;
 const void *user_;std::uint64_t uid_;
public:
 std::uintptr_t image;void *api;std::uint32_t count;
 WeaponDraw(const void *container,std::uintptr_t base):callback_(container,reinterpret_cast<void *>(base+0x11bad78)),image(base){
  auto target=saomd::scoutRead<const void *>(container,24);api=saomd::scoutRead<void *>(target,8);
  auto type=saomd::scoutRead<std::uint32_t>(target,0x10),banner=saomd::scoutRead<std::uint32_t>(target,0x14),kind=saomd::scoutRead<std::uint32_t>(target,0x18);
  if(type!=1||banner!=555101||(kind!=1&&kind!=2)||!api||reinterpret_cast<void *(*)()>(image+0x3fbe0c)()!=api)
    throw std::invalid_argument("Unsupported weapon selection");
  count=kind==1?1:11;uid_=saomd::scoutRead<std::uint64_t>(api,0x80);user_=saomd::scoutRead<const void *>(api,0x60);
  if(!uid_||!user_)throw std::invalid_argument("Weapon native owner unavailable");
 }
 bool live()const{return reinterpret_cast<void *(*)()>(image+0x3fbe0c)()==api&&
   saomd::scoutRead<std::uint64_t>(api,0x80)==uid_&&saomd::scoutRead<const void *>(api,0x60)==user_;}
 void fail(){if(live())callback_.fail(reinterpret_cast<saomd::ScoutDrawParser>(image+0x5c453c));}
 NSDictionary *read()const{if(!live())return nil;return SAOWeaponScoutWitness(SAONativeProfileSnapshot(image,api,SAONativeAppDefaults(image)));}
 bool mastersReady()const{if(!live())return false;auto master=reinterpret_cast<void *(*)()>(image+0x66409c)();if(!master)return false;
  for(auto row:saomd::ArchivedWeaponMasters)if(!reinterpret_cast<void *(*)(void *,std::uint32_t)>(image+0xca94)(master,row.master))return false;return true;}
 bool deliver(NSDictionary *tx){
  auto observed=read();if(!observed||[tx[@"request"][@"count"] unsignedIntValue]!=count)return false;
  // The original result consumer dereferences its selected Lottery. Never
  // invoke it with an unloaded or differently typed catalogue entry.
  auto b=saomd::scoutRead<std::uintptr_t>(api,0x340),e=saomd::scoutRead<std::uintptr_t>(api,0x348);
  if(!b||e<b||(e-b)%8||(e-b)/8>128)return false;unsigned found=0;
  for(auto at=b;at<e;at+=8){auto lottery=saomd::scoutRead<const void *>(reinterpret_cast<void *>(at),0);if(!lottery)return false;
   if(saomd::scoutRead<std::uint32_t>(lottery,0x30)==555101){if(saomd::scoutRead<std::uint32_t>(lottery,0x34)!=1)return false;++found;}}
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
};
bool catalogReady(NSDictionary *c,NSString *owner,unsigned count){
 id enabled=c[@"drawsEnabled"],maximum=c[@"maxCount"];
 return [c[@"scope"] isEqual:@"registered-weapon-scout-catalog"]&&[c[@"version"] isEqual:@1]&&[c[@"build"] isEqual:@555]&&
  [c[@"owner"] isEqual:owner]&&[c[@"clientId"] isEqual:@555101]&&
  [c[@"catalogDigest"] isEqual:[NSString stringWithUTF8String:saomd::ArchivedWeaponCatalogueDigest]]&&
  [c[@"ruleStatus"] isEqual:@"archived-reconstruction-not-verified-official-server"]&&
  [enabled isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)enabled)==CFBooleanGetTypeID()&&[enabled boolValue]&&
  [maximum isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)maximum)!=CFBooleanGetTypeID()&&([maximum isEqual:@1]||[maximum isEqual:@11])&&count<=[maximum unsignedIntValue]&&
  [c[@"prices"] isEqual:@[@{@"count":@1,@"cost":@15},@{@"count":@11,@"cost":@150}]];
}
}
extern "C" void sao_set_weapon_scout_profile_commit(BOOL(^commit)(NSDictionary *)){if(NSThread.isMainThread)checkpointProfile=[commit copy];}
extern "C" bool sao_request_original_weapon_draw(SAOBackendClient *client,const void *container,std::uintptr_t image,
    BOOL(^current)(void),BOOL(^resourcesReady)(void),SAOReply completion)noexcept{
 if(!NSThread.isMainThread||!client||!container||!image||!current||!resourcesReady||!completion)return false;
 try{
  auto draw=std::shared_ptr<WeaponDraw>(new WeaponDraw(container,image),[](WeaponDraw *p){if(NSThread.isMainThread)delete p;else dispatch_async(dispatch_get_main_queue(),^{delete p;});});
  NSDictionary *owner=[[client existingPublicOwner:nil] copy];BOOL(^commit)(NSDictionary *)=[checkpointProfile copy];
  __block BOOL completed=NO;SAOReply finish=^(NSDictionary *result,NSError *error){if(completed)return;completed=YES;
   // A recovered grant cannot replay the original equipment consumer merely
   // for animation. Release the pending UI through its failure continuation.
   if(error||[result[@"ui_resume_required"] boolValue])try{draw->fail();}catch(...){}completion(result,error);};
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
    if([pending[@"pending"] boolValue]){
     if([pending[@"transaction"][@"request"][@"count"] unsignedIntValue]!=draw->count){finish(nil,unavailable());return;}
     recover();return;
    }
    [client readPath:@"/saomd-weapon-scout/catalog" completion:^(NSDictionary *catalog,NSError *catalogError){
     @try{try{
      if(catalogError||!live()||!catalogReady(catalog,owner[@"player_id"],draw->count)){finish(nil,catalogError?:unavailable());return;}
      NSDictionary *w=draw->read();if(!w||!resourcesReady()||!live())throw std::invalid_argument("Weapon preflight changed");
      NSMutableDictionary *request=[w mutableCopy];request[@"expected_balance"]=w[@"wallet"];[request removeObjectForKey:@"wallet"];
      request[@"version"]=@1;request[@"build"]=@555;request[@"request_key"]=NSUUID.UUID.UUIDString.lowercaseString;
      request[@"catalog_digest"]=catalog[@"catalogDigest"];request[@"count"]=@(draw->count);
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
