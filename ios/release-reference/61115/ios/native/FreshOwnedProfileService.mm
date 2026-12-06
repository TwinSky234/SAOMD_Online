#include "FreshOwnedProfileService.hpp"
#include "FreshOwnedProfileData.hpp"
#include "StartupProfileImport.hpp"
#include "StartupProfileDisposal.hpp"
#include "StartupProfileActivation.hpp"
#include "NativeJSON.hpp"
#include "NativeAppDefaults.hpp"
#include "NativeProfileSnapshot.hpp"
#include "NativeFormationData.hpp"
#include "PhotonOwnership.hpp"
#include "ScoutDrawData.hpp"
#include "ExternalAssetRuntime.h"
#import "StartupOwnedBinding.h"
#import "../backend/SAOFreshEnrollment.h"
#import "../backend/SAOFreshOwnedImportJournal.h"
#import "../backend/SAOCoopContract.h"
#import "../backend/SAOFreshProfileOwner.h"
#include <memory>
namespace {
NSError *failure(){return [NSError errorWithDomain:@"org.saomd.fresh-owned-profile" code:1 userInfo:nil];}
void *callbackAPI(const void *container,std::uintptr_t image){
 if(!container)throw std::invalid_argument("Missing profile callback");
 auto target=saomd::scoutRead<void *>(container,24);
 if(!target||saomd::scoutRead<std::uintptr_t>(target,0)!=image+0x11b8668)throw std::invalid_argument("Wrong profile callback");
 auto api=saomd::scoutRead<void *>(target,8);if(!api)throw std::invalid_argument("Missing profile API");return api;
}
class FreshAction final {
 saomd::StartupProfileImport callback_;SAOBackendClient *__strong client_;SAOStartupLedger *__strong ledger_;
 SAOFreshOwnedImportJournal *__strong journal_;NSDictionary *__strong owner_;NSString *__strong enrollment_;
 BOOL(^__strong before_)(void);BOOL(^__strong adopted_)(std::uint64_t);std::uintptr_t image_;void *api_,*driver_;std::uint64_t initial_;
 bool sameOwner(){auto state=[ledger_ snapshotForOwner:owner_[@"player_id"]];return NSThread.isMainThread&&
  [[client_ existingPublicOwner:nil]isEqual:owner_]&&[state[@"enrollment"]isEqual:enrollment_]&&[state[@"phase"]isEqual:@"ACCOUNT_BOUND"]&&
  [state[@"original_registration"][@"player_id"]isEqual:owner_[@"player_id"]]&&
  [state[@"original_registration"][@"player_code"]isEqual:owner_[@"player_code"]];}
 bool empty(){
  auto state=[ledger_ freshRegistrationState];
  id selected=SAONativeAppDefaults(image_)[@"OfflinePartyId"];
  return NSThread.isMainThread&&[state[@"enrollment"]isEqual:enrollment_]&&
   [@[@"OBSERVED",@"CREDENTIAL_WRITTEN",@"ACCOUNT_BOUND"]containsObject:state[@"phase"]]&&
   (!owner_||[[client_ existingPublicOwner:nil]isEqual:owner_])&&before_()&&reinterpret_cast<void *(*)()>(image_+0x3fbe0c)()==api_&&
   saomd::scoutRead<void *>(api_,0x10)==driver_&&saomd::scoutRead<std::uint64_t>(api_,0x80)==initial_&&saomd::emptyStartupProfile(api_)&&
   (!selected||([selected isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)selected)!=CFBooleanGetTypeID()&&[selected doubleValue]==1));
 }
 NSDictionary *formation(const saomd::StartupUserAllView &data,std::uint64_t wire,NSDictionary *profile,NSArray *mapping){
  alignas(8) unsigned char view[0x110]{};std::memcpy(view+0x60,&data.user,8);std::memcpy(view+0x80,&wire,8);
  std::memcpy(view+0xe0,data.characters,24);std::memcpy(view+0xf8,data.parties,24);
  auto rows=saomd::readScoutRoster(view,reinterpret_cast<saomd::ScoutMasterGetter>(image_+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image_+0xcc74));
  if(!SAOPhotonOwnedRoster(profile,mapping,owner_,wire,wire,rows))return nil;
  auto parties=saomd::readNativeFormations(view,rows);
  if(parties.selected!=1||parties.formations.size()!=1||parties.formations[0].id!=1||
   parties.formations[0].characters!=std::array<std::uint32_t,3>{1,0,0}||parties.formations[0].assists!=std::array<std::uint32_t,3>{0,0,0})return nil;
  return SAONativeFormationWitness(parties);
 }
public:
 FreshAction(SAOBackendClient *client,SAOStartupLedger *ledger,const void *container,std::uintptr_t image,void *driver,std::uint64_t initial,
   BOOL(^before)(void),BOOL(^adopted)(std::uint64_t)):
  callback_(container,reinterpret_cast<void *>(image+0x11b8668),callbackAPI(container,image)),
  client_(client),ledger_(ledger),before_([before copy]),adopted_([adopted copy]),image_(image),driver_(driver),initial_(initial){
  api_=callbackAPI(container,image);owner_=[[client existingPublicOwner:nil]copy];
  enrollment_=[[ledger freshRegistrationState][@"enrollment"]copy];
  auto table=saomd::scoutRead<const std::uintptr_t *>(driver_,0);
  if(initial>1||!enrollment_||!table||table[-1]!=image+0x112b578||!empty())throw std::invalid_argument("Not an empty fresh enrollment");
  NSURL *support=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject.URLByResolvingSymlinksInPath;
  journal_=[[SAOFreshOwnedImportJournal alloc]initWithURL:[support URLByAppendingPathComponent:@"SAOMDOnline/fresh-owned-import-v1.json"] error:nil];
  if(!journal_||(journal_.phase&&![journal_.phase isEqual:@"PREPARED"]))throw std::invalid_argument("First import consumed; complete resume required");
 }
 void fail(){try{callback_.fail(empty());}catch(...){}}
 bool current(){return empty();}
 bool acceptOwner(NSDictionary *owner){
  if(!empty()||![owner isEqual:[client_ existingPublicOwner:nil]]||(owner_&&![owner_ isEqual:owner]))return false;
  owner_=[owner copy];return sameOwner();
 }
 NSDictionary *load(NSDictionary *profile,NSDictionary *identity,BOOL(^activate)(NSDictionary *)){
  if(!empty()||!sameOwner())return nil;
  NSDictionary *payload=SAOFreshOwnedProfileData(profile,identity,owner_);NSArray *mapping=SAOScoutNativeMapping(@[],profile);
  auto wire=SAOMultiplayerWireUserID(identity,owner_);callback_.bindWireID(wire);
  auto value=saomd::nativeJSONMap(payload);
  if(![journal_ prepareOwner:owner_ enrollment:enrollment_ identity:identity payload:payload error:nil])return nil;
  NSDictionary *__strong expected=nil,*binding=nil;
  saomd::StartupProfileActivation activation(image_,api_,[&]{return sameOwner()&&adopted_(wire);},[&]{
   if(reinterpret_cast<void *(*)()>(image_+0x3fbe0c)()!=api_||saomd::scoutRead<std::uint64_t>(api_,0x80)!=wire||saomd::scoutRead<void *>(api_,0x10)!=driver_)return false;
   auto observed=sao_read_original_formation_witness(image_);if(!expected||![observed isEqual:expected])return false;
   auto rows=saomd::readScoutRoster(api_,reinterpret_cast<saomd::ScoutMasterGetter>(image_+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image_+0xcc74));
   NSMutableArray *native=[NSMutableArray array];for(const auto &row:rows)[native addObject:@{@"id":@(row.id),@"master":@(row.master),@"level":@(row.level),@"owner":identity[@"native_user_id"]}];
   NSURL *support=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject.URLByResolvingSymlinksInPath;
   auto owned=[[SAOStartupOwnedBinding alloc]initWithURL:[support URLByAppendingPathComponent:@"SAOMDOnline/startup-owned-binding-v1.json"]];
   NSDictionary *candidate=[owned confirmProfile:profile identity:identity owner:owner_ enrollment:enrollment_ nativeRoster:native formation:observed error:nil];
   if(!candidate)return false;
   // Pristine new account only: original wallet setter, confirmed server0.
   if(saomd::scoutRead<std::int32_t>(api_,0x620)!=0)reinterpret_cast<void(*)(void *,std::int32_t)>(image_+0x407734)(api_,0);
   if(!SAOEnsureNativeRegistrationMarker(image_,wire)||!SAOSaveLiveProfileCheckpoint(image_,candidate,owner_,enrollment_)||!activate(candidate))return false;binding=[candidate copy];return true;
  });
  bool transferred=callback_.deliver(value.asMap(),reinterpret_cast<saomd::StartupProfileParser>(image_+0x5a5d14),reinterpret_cast<void(*)()>(image_+0x89140),
   [&]{return empty();},[&](const saomd::NativeValueMap &){
    auto master=reinterpret_cast<void *(*)()>(image_+0x66409c)();
    return empty()&&master&&reinterpret_cast<void *(*)(void *,std::uint32_t)>(image_+0x554c8)(master,11001)!=nullptr;
   },[&](const saomd::StartupUserAllView &data){expected=formation(data,wire,profile,mapping);return expected!=nil;},
   [&](const saomd::StartupUserAllView &){return empty()&&[journal_ beginDeliveryForOwner:owner_ enrollment:enrollment_ error:nil];},
   saomd::originalStartupProfileDisposal(image_));
  if(transferred)[journal_ deliveredForOwner:owner_ enrollment:enrollment_ error:nil];
  return activation.activated()?binding:nil;
 }
};
}
extern "C" bool sao_request_fresh_owned_profile(SAOBackendClient *client,SAOStartupLedger *ledger,const void *container,
 std::uintptr_t image,void *driver,std::uint64_t initial,BOOL(^before)(void),BOOL(^adopted)(std::uint64_t),BOOL(^activate)(NSDictionary *),SAOReply completion) noexcept{
 if(!client||!ledger||!container||!image||!driver||!before||!adopted||!activate||!completion||!NSThread.isMainThread)return false;
 try{
  auto action=std::shared_ptr<FreshAction>(new FreshAction(client,ledger,container,image,driver,initial,before,adopted),[](FreshAction *p){if(NSThread.isMainThread)delete p;else dispatch_async(dispatch_get_main_queue(),^{delete p;});});
  SAOEnsureFreshProfileOwner(client,ledger,^BOOL{return action->current();},^(NSDictionary *owner,NSError *registrationError){
   if(registrationError||!action->acceptOwner(owner)){action->fail();completion(nil,registrationError?:failure());return;}
   // Missing original name-entry layouts must exist before the native profile
   // callback can construct the first startup scene. This is the first-import
   // path only; an existing player's loader never passes through this barrier.
   sao_prepare_fresh_startup_ui(ledger,owner[@"player_id"],^BOOL{return action->current();},^(BOOL ready,NSError *resourceError){
   if(!ready||!action->current()){action->fail();completion(nil,resourceError?:failure());return;}
   [client readPath:@"/saomd-api/v1/owned-profile" completion:^(NSDictionary *profile,NSError *error){
   if(error){action->fail();completion(nil,error);return;}
   [client ensureMultiplayerIdentityWithCompletion:^(NSDictionary *identity,NSError *identityError){
    NSDictionary *reply=nil;if(!identityError)try{reply=action->load(profile,identity,activate);}catch(...){reply=nil;}
    if(!reply)action->fail();completion(reply,reply?nil:(identityError?:failure()));
   }];
   }];
   });
  });return true;
 }catch(...){return false;}
}
