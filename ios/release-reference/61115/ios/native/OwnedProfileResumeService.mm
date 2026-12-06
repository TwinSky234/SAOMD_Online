#include "OwnedProfileResumeService.hpp"
#include "StartupProfileImport.hpp"
#include "StartupProfileView.hpp"
#include "StartupProfileActivation.hpp"
#include "StartupProfileDisposal.hpp"
#include "NativeProfileSnapshot.hpp"
#include "NativeAppDefaults.hpp"
#include "NativeJSON.hpp"
#include "FreshOwnedProfileData.hpp"
#include "NativeCapacityDefaults.hpp"
#include "ScoutDrawData.hpp"
#include "NativeCostumeCatalog.hpp"
#include "PhotonOwnership.hpp"
#import "WeaponScoutStartupCoordinator.h"
#include "WeaponScoutWitness.hpp"
#include "GameplayData.hpp"
#import "../backend/SAOWeaponScoutJournal.h"
#import "StartupOwnedBinding.h"
#import "../backend/SAOProfileResumeCheckpoint.h"
#import "../backend/SAOFreshOwnedImportJournal.h"
#import "../backend/SAOCoopContract.h"
#include <memory>
namespace {
void require(bool b){if(!b)throw std::invalid_argument("Owned profile resume rejected");}
NSError *failure(NSInteger code){return [NSError errorWithDomain:@"org.saomd.profile-resume" code:code userInfo:nil];}
NSDictionary *readRecord(NSString *name){
 NSURL *file=SAOProfileStateURL(name);NSDictionary *a=[NSFileManager.defaultManager attributesOfItemAtPath:file.path error:nil];
 if(![a[NSFileType]isEqual:NSFileTypeRegular]||[a fileSize]>2097152||![file.URLByResolvingSymlinksInPath.path isEqual:file.path])return nil;
 NSData *data=[NSData dataWithContentsOfURL:file];id r=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;
 return [r isKindOfClass:NSDictionary.class]?r:nil;
}
class ResumeAction {
 saomd::StartupProfileImport callback_;SAOBackendClient *__strong client_;SAOStartupLedger *__strong ledger_;
 NSDictionary *__strong owner_;NSString *__strong enrollment_;BOOL(^__strong before_)(void);BOOL(^__strong adopted_)(std::uint64_t);
 std::uintptr_t image_;void *api_,*driver_;std::uint64_t initial_;unsigned stage_=1;
 bool sameOwner(){NSDictionary *s=[ledger_ snapshotForOwner:owner_[@"player_id"]];return NSThread.isMainThread&&[[client_ existingPublicOwner:nil]isEqual:owner_]&&
  [s[@"enrollment"]isEqual:enrollment_]&&[@[@"ACCOUNT_BOUND",@"COMPLETE"]containsObject:s[@"phase"]]&&
  [s[@"original_registration"][@"player_id"]isEqual:owner_[@"player_id"]]&&[s[@"original_registration"][@"player_code"]isEqual:owner_[@"player_code"]];}
public:
 ResumeAction(SAOBackendClient *client,SAOStartupLedger *ledger,const void *container,std::uintptr_t image,void *driver,std::uint64_t initial,BOOL(^before)(void),BOOL(^adopted)(std::uint64_t)):
  callback_(container,reinterpret_cast<void *>(image+0x11b8668),saomd::scoutRead<void *>(saomd::scoutRead<void *>(container,24),8),initial>1?initial:0),
  client_(client),ledger_(ledger),before_([before copy]),adopted_([adopted copy]),image_(image),driver_(driver),initial_(initial){
  api_=saomd::scoutRead<void *>(saomd::scoutRead<void *>(container,24),8);owner_=[[client existingPublicOwner:nil]copy];
  enrollment_=[[ledger snapshotForOwner:owner_[@"player_id"]][@"enrollment"]copy];require(owner_&&enrollment_&&current());
 }
 unsigned failureCode()const{return stage_;}
 bool current(){return sameOwner()&&before_()&&reinterpret_cast<void *(*)()>(image_+0x3fbe0c)()==api_&&saomd::emptyStartupProfile(api_)&&
  saomd::scoutRead<void *>(api_,0x10)==driver_&&saomd::scoutRead<std::uint64_t>(api_,0x80)==initial_;}
 void fail(){try{callback_.fail(current());}catch(...){}}
 NSDictionary *weaponCheckpoint(){
  require(current());auto journal=[[SAOProfileResumeCheckpoint alloc]initWithURL:SAOProfileStateURL(@"owned-profile-resume-v1.json")];
  NSError *error=nil;auto saved=[journal readOwner:owner_ enrollment:enrollment_ error:&error];
  if(error)saved=[journal recoveryCandidateForOwner:owner_ enrollment:enrollment_ error:nil];
  require(saved!=nil);return saved;
 }
 NSDictionary *weaponWitness(){
  require(sameOwner()&&reinterpret_cast<void *(*)()>(image_+0x3fbe0c)()==api_&&
   saomd::scoutRead<void *>(api_,0x10)==driver_&&adopted_(saomd::scoutRead<std::uint64_t>(api_,0x80)));
  return SAOWeaponScoutWitness(SAONativeProfileSnapshot(image_,api_,SAONativeAppDefaults(image_)));
 }
 bool verifyWeaponCheckpoint(NSDictionary *expected,NSDictionary *profile){
  require([weaponWitness()isEqual:expected]);
  auto journal=[[SAOProfileResumeCheckpoint alloc]initWithURL:SAOProfileStateURL(@"owned-profile-resume-v1.json")];
  NSError *error=nil;auto saved=[journal readOwner:owner_ enrollment:enrollment_ error:&error];
  return !error&&saved&&[saved[@"backend_profile"]isEqual:profile]&&[SAOWeaponScoutWitness(saved)isEqual:expected];
 }
 NSDictionary *gameplayWitness(NSDictionary *receipt){require(sameOwner()&&reinterpret_cast<void *(*)()>(image_+0x3fbe0c)()==api_);return SAOGameplayReceiptWitness(SAONativeProfileSnapshot(image_,api_,SAONativeAppDefaults(image_)),receipt);}
 bool verifyGameplayCheckpoint(NSDictionary *receipt,NSDictionary *profile){
  require([gameplayWitness(receipt)isEqual:receipt[@"after"]]);auto journal=[[SAOProfileResumeCheckpoint alloc]initWithURL:SAOProfileStateURL(@"owned-profile-resume-v1.json")];
  NSError *error=nil;auto saved=[journal readOwner:owner_ enrollment:enrollment_ error:&error];return !error&&[saved[@"backend_profile"]isEqual:profile]&&[SAOGameplayReceiptWitness(saved,receipt)isEqual:receipt[@"after"]];
 }
 NSDictionary *load(NSDictionary *server,NSDictionary *identity,BOOL(^activate)(NSDictionary *),NSDictionary *weaponTransaction=nil,NSDictionary *weaponProjection=nil,NSDictionary *gameplayReceipt=nil,NSDictionary *scoutTransaction=nil,NSArray *savedMaterials=nil){
  stage_=10;require(current()&&SAOValidMultiplayerIdentity(identity,owner_));const std::uint64_t wire=SAOMultiplayerWireUserID(identity,owner_);
  require(initial_<=1||initial_==wire);if(initial_<=1)callback_.bindWireID(wire);
  stage_=20;auto journal=[[SAOProfileResumeCheckpoint alloc]initWithURL:SAOProfileStateURL(@"owned-profile-resume-v1.json")];
  NSError *checkpointError=nil;NSDictionary *checkpoint=[journal readOwner:owner_ enrollment:enrollment_ error:&checkpointError];
  BOOL recoveredQuarantine=NO;
  if(checkpointError){
   // Older capture failures quarantined an otherwise complete prior snapshot.
   // Do not discard it, synthesize a starter, or trust it as a live profile.
   // Recheck its digest/owner/enrollment, authenticated merge, original parser
   // and complete native readback through the same cold-resume path below.
   stage_=21;NSError *recoveryError=nil;
   checkpoint=[journal recoveryCandidateForOwner:owner_ enrollment:enrollment_ error:&recoveryError];
   require(checkpoint&&!recoveryError);recoveredQuarantine=YES;
  }
  if(weaponTransaction){
   // Recovery precedes the cloud-wallet merge. Only the persisted receipt may
   // append equipment to the local checkpoint, and only after APPLYING.
   stage_=22;require(checkpoint&&weaponProjection);
   checkpoint=SAOWeaponScoutProjectCheckpoint(checkpoint,weaponTransaction);
   require([checkpoint isEqual:weaponProjection]);
  }
  if(gameplayReceipt){stage_=23;require(checkpoint&&!weaponTransaction&&SAOValidGameplayReceipt(gameplayReceipt,owner_[@"player_id"]));checkpoint=SAOGameplayProjectCheckpoint(checkpoint,gameplayReceipt,owner_[@"player_id"]);require(checkpoint!=nil);}
  const bool transferring=[checkpoint[@"device_transfer_pending"]isEqual:@YES];
  if(transferring){
   stage_=35;
   require([[ledger_ snapshotForOwner:owner_[@"player_id"]][@"device_transfer"]isEqual:@YES]);
   auto selected=[checkpoint[@"formation"][@"selected_formation"]intValue];
   require(SAORestoreTransferPartySelection(image_,selected));
  }
  NSDictionary *preferences=SAONativeAppDefaults(image_);require(preferences!=nil);
  NSDictionary *resume=nil;BOOL migration=checkpoint==nil;
  if(checkpoint){
   stage_=30;resume=SAOMergeProfileResume(checkpoint,server,identity,owner_);
   if(!resume&&!weaponTransaction&&!gameplayReceipt&&SAOScoutPendingStepUp(scoutTransaction)){
    stage_=31;
    resume=SAOMergeProfileResumeBeforeStepUp(checkpoint,server,identity,owner_,scoutTransaction);
    if(resume)server=resume[@"backend_profile"];
   }
  }
  else{stage_=40;
   // One-time Test3 migration is bounded to the independently authenticated,
   // still-pristine starter. NEVER replay a consumed grant or reset a changed
   // roster, wallet, formation or a previously written resume checkpoint.
   auto imported=[[SAOFreshOwnedImportJournal alloc]initWithURL:SAOProfileStateURL(@"fresh-owned-import-v1.json") error:nil];
   require([imported.phase isEqual:@"DELIVERED"]);
   NSDictionary *proof=readRecord(@"fresh-owned-import-v1.json"),*binding=readRecord(@"startup-owned-binding-v1.json");
   require([proof[@"owner"]isEqual:owner_]&&[proof[@"enrollment"]isEqual:enrollment_]&&[proof[@"identity"]isEqual:identity]);
   require([binding[@"owner"]isEqual:owner_]&&[binding[@"enrollment"]isEqual:enrollment_]&&[binding[@"wire_uid"]isEqual:identity[@"native_user_id"]]);
   require([preferences[@"OfflinePartyId"]isEqual:@1]&&[preferences[@"register_user"]unsignedLongLongValue]<=1);
   for(NSString *key in preferences)require([@[@"OfflinePartyId",@"register_user",@"register_appId",@"register_uuid",@"register_xuid",@"KEY_LANGUAGE",@"KEY_OLD_LANGUAGE",@"acceptedPolicyOffline",@"key_download_disable_section"]containsObject:key]||
    [key hasPrefix:@"acceptedPolicyGdpr_"]||[key hasPrefix:@"tutorial_step_"]||[key hasPrefix:@"tutorial_clear_state_"]||[key hasPrefix:@"function_lock_"]);
   NSMutableDictionary *payload=[SAOFreshOwnedProfileData(server,identity,owner_)mutableCopy];
   NSMutableArray *locks=[NSMutableArray array];for(NSString *key in preferences)if([key hasPrefix:@"function_lock_"]&&[preferences[key]boolValue]){NSInteger id=[[key substringFromIndex:14]integerValue];require(id>0&&id<=UINT32_MAX);[locks addObject:@(id)];}
   [locks sortUsingSelector:@selector(compare:)];payload[@"function_lock"]=locks;
   NSArray *mapping=SAOScoutNativeMapping(binding[@"mapping"],server);
   resume=@{@"payload":payload,@"mapping":mapping,@"identity":identity,@"backend_profile":server,@"runtime_profile":server,@"wallet":@0,@"preferences":preferences};
  }
  require(resume!=nil);stage_=50;
  NSMutableDictionary *repaired=[NSJSONSerialization JSONObjectWithData:[NSJSONSerialization dataWithJSONObject:resume[@"payload"] options:0 error:nil]options:NSJSONReadingMutableContainers error:nil];
  if(checkpoint&&!weaponTransaction&&!gameplayReceipt&&savedMaterials){
   if(auto recovered=SAOGameplayMaterialRecovery(repaired[@"item"],savedMaterials))repaired[@"item"]=recovered;
  }
  auto info=SAONativeCapacityDefaults(repaired[@"user"][@"info"]);require(info!=nil);repaired[@"user"][@"info"]=info;
  // Recovery witnesses describe an exact preexisting payload. Migrate the
  // cosmetic choices on an ordinary resume, after any pending delivery.
  if(!weaponTransaction&&!gameplayReceipt&&!scoutTransaction){
   for(NSMutableDictionary *character in repaired[@"character"]){
    NSArray *available=SAOArchivedCostumeColors(character[@"master_character_id"]);
    if(!available.count)continue;
    auto colors=[NSMutableOrderedSet orderedSetWithArray:character[@"selectable_color_number"]?:@[]];
    [colors addObjectsFromArray:available];
    character[@"selectable_color_number"]=colors.array;
   }
  }
  NSDictionary *payload=repaired,*profile=resume[@"runtime_profile"];
  auto selected=[payload[@"user"][@"info"][@"current_party_id"]unsignedIntValue];require(selected>0&&[preferences[@"OfflinePartyId"]unsignedIntValue]==selected);
  if(weaponTransaction){
   stage_=51;auto expectedWeapon=SAOWeaponScoutExpectedWitness(weaponTransaction[@"request"],weaponTransaction[@"receipt"],owner_[@"player_id"]);
   require(expectedWeapon&&[SAOWeaponScoutWitness(@{@"payload":payload,@"wallet":resume[@"wallet"],@"preferences":preferences,@"formation":checkpoint[@"formation"]})isEqual:expectedWeapon]);
  }
  // Original parser deliberately skips zero balances. Materialize those
  // objects privately using a constructor-only1, then set0 and validate before
  // any handoff. The API, wallet, backend and checkpoint never receive the1.
  NSMutableDictionary *parserPayload=[NSJSONSerialization JSONObjectWithData:[NSJSONSerialization dataWithJSONObject:payload options:0 error:nil] options:NSJSONReadingMutableContainers error:nil];
  for(NSMutableDictionary *row in parserPayload[@"item"])if([row[@"amount"]longLongValue]==0)row[@"amount"]=@1;
  auto value=saomd::nativeJSONMap(parserPayload);NSDictionary *__strong expected=nil,*binding=nil;
  saomd::StartupProfileActivation activation(image_,api_,[&]{return sameOwner()&&adopted_(wire);},[&]{
   stage_=91;if(!sameOwner()||saomd::scoutRead<std::uint64_t>(api_,0x80)!=wire)return false;
   stage_=92;auto observed=SAONativeProfileSnapshot(image_,api_,SAONativeAppDefaults(image_));
   stage_=93;if(![observed[@"payload"]isEqual:expected[@"payload"]])return false;
   auto rows=saomd::readScoutRoster(api_,reinterpret_cast<saomd::ScoutMasterGetter>(image_+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image_+0xcc74));
   NSMutableArray *native=[NSMutableArray array];for(const auto &row:rows)[native addObject:@{@"id":@(row.id),@"master":@(row.master),@"level":@(row.level),@"owner":identity[@"native_user_id"]}];
   stage_=94;auto owned=[[SAOStartupOwnedBinding alloc]initWithURL:SAOProfileStateURL(@"startup-owned-binding-v1.json")];
   NSMutableDictionary *candidate=[[owned confirmProfile:profile identity:identity owner:owner_ enrollment:enrollment_ nativeRoster:native
     formation:observed[@"formation"] transferMapping:transferring?resume[@"mapping"]:nil error:nil]mutableCopy];
   if(!candidate)return false;
   stage_=95;if(!SAOEnsureNativeRegistrationMarker(image_,wire,transferring))return false;
   candidate[@"backend_profile"]=server;
   candidate[@"profile_load_path"]=transferring?@"verified-device-transfer":migration?@"verified-test3-migration":
     (recoveredQuarantine?@"revalidated-quarantined-checkpoint":@"same-owner-checkpoint");
   // Commit the complete snapshot already compared to the parser readback,
   // before the original wallet setter emits a reentrant UI notification.
   // Do not walk all protected native models a second time inside that event.
   stage_=96;NSMutableDictionary *finalSnapshot=[observed mutableCopy];
   finalSnapshot[@"preferences"]=SAONativeAppDefaults(image_);finalSnapshot[@"wallet"]=resume[@"wallet"];
   if(!SAOCommitReadbackProfileCheckpoint(finalSnapshot,candidate,owner_,enrollment_,&stage_))return false;
   stage_=970;if(saomd::scoutRead<std::int32_t>(api_,0x620)!=[resume[@"wallet"]intValue])reinterpret_cast<void(*)(void *,std::int32_t)>(image_+0x407734)(api_,[resume[@"wallet"]intValue]);
   stage_=97;if(!activate(candidate))return false;binding=[candidate copy];return true;
  });
  bool transferred=callback_.deliver(value.asMap(),reinterpret_cast<saomd::StartupProfileParser>(image_+0x5a5d14),reinterpret_cast<void(*)()>(image_+0x89140),[&]{return current();},
   [&](const saomd::NativeValueMap &){
    stage_=60;auto master=reinterpret_cast<void *(*)()>(image_+0x66409c)();if(!master)return false;
    // Original character parser dereferences its master. Check every owned ID
    // first; equipment/title/item parsers remain bounded by snapshot readback.
    for(NSDictionary *row in payload[@"character"])if(!reinterpret_cast<void *(*)(void *,std::uint32_t)>(image_+0x554c8)(master,[row[@"master_character_id"]unsignedIntValue]))return false;
    if(weaponTransaction||gameplayReceipt)for(NSDictionary *row in payload[@"equipment"])if(!reinterpret_cast<void *(*)(void *,std::uint32_t)>(image_+0xca94)(master,[row[@"master_equipment_id"]unsignedIntValue]))return false;
    return current()&&[SAONativeAppDefaults(image_)isEqual:preferences];
   },[&](const saomd::StartupUserAllView &data){
    stage_=71;if(!current())return false;
    stage_=72;if(!saomd::startupProfilePayloadSeparateFromAPI(data,api_))return false;
    stage_=73;if(!SAOLinkPrivateProfileEquipment(data))return false;
    stage_=74;if(!SAORestorePrivateZeroItems(image_,data,payload))return false;
    stage_=75;if(!migration&&!SAORestorePrivateProfileCells(image_,data,payload))return false;
    auto view=saomd::startupProfileReadbackView(data,wire,[resume[@"wallet"]intValue]);
    stage_=76;expected=SAONativeProfileSnapshot(image_,view.data(),preferences);
    stage_=77;if(!migration&&![expected[@"payload"]isEqual:payload])return false;
    // The parser's verified extra party is private until the handoff.
    // Bind it to the same wire owner used by the native Floor Clearing editor.
    if(data.extraParties[0]!=data.extraParties[1]){
     auto party=saomd::scoutRead<unsigned char *>(reinterpret_cast<const void *>(data.extraParties[0]),0);
     std::memcpy(party+8,&wire,sizeof(wire));
    }
    stage_=78;auto rows=saomd::readScoutRoster(view.data(),reinterpret_cast<saomd::ScoutMasterGetter>(image_+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image_+0xcc74));
    return SAOPhotonOwnedRoster(profile,resume[@"mapping"],owner_,wire,wire,rows);
   },[&](const saomd::StartupUserAllView &){
    stage_=80;NSMutableDictionary *intent=[expected mutableCopy];intent[@"identity"]=identity;intent[@"mapping"]=resume[@"mapping"];intent[@"backend_profile"]=server;
    if(transferring)intent[@"device_transfer_pending"]=@YES;
    return current()&&[journal writeSnapshot:intent owner:owner_ enrollment:enrollment_ error:nil];
   },saomd::originalStartupProfileDisposal(image_));
  return transferred&&activation.activated()?binding:nil;
 }
};
}
extern "C" bool sao_request_owned_profile_resume(SAOBackendClient *client,SAOStartupLedger *ledger,const void *container,std::uintptr_t image,void *driver,std::uint64_t initial,
 BOOL(^before)(void),BOOL(^adopted)(std::uint64_t),BOOL(^activate)(NSDictionary *),SAOReply completion) noexcept{
 if(!client||!ledger||!container||!image||!driver||!before||!adopted||!activate||!completion||!NSThread.isMainThread)return false;
 try{auto action=std::shared_ptr<ResumeAction>(new ResumeAction(client,ledger,container,image,driver,initial,before,adopted),[](ResumeAction *p){if(NSThread.isMainThread)delete p;else dispatch_async(dispatch_get_main_queue(),^{delete p;});});
  void(^resumeOrdinary)(void)=^{
   [client pendingGameplayWithCompletion:^(NSDictionary *pendingGameplay,NSError *gameplayError){
   if(gameplayError){action->fail();completion(nil,gameplayError);return;}
   NSDictionary *receipt=[pendingGameplay[@"pending"]isEqual:@YES]?pendingGameplay[@"receipt"]:nil;
   [client pendingScoutWithCompletion:^(NSDictionary *pendingScout,NSError *scoutError){
   NSDictionary *scoutTransaction=scoutError?nil:pendingScout[@"transaction"];
   NSString *profilePath=receipt||scoutTransaction?@"/saomd-api/v1/owned-profile":SAOGuildWalletRecoveryProfilePath;
   [client readPath:profilePath completion:^(NSDictionary *profile,NSError *error){if(error){action->fail();completion(nil,error);return;}
   [client ensureMultiplayerIdentityWithCompletion:^(NSDictionary *identity,NSError *identityError){NSDictionary *reply=nil;
    if(!identityError)@try{try{reply=action->load(profile,identity,activate,nil,nil,receipt,scoutTransaction,pendingGameplay[@"saved_materials"]);if(receipt&&!action->verifyGameplayCheckpoint(receipt,profile))reply=nil;}catch(...){reply=nil;}}@catch(NSException *e){reply=nil;}
    if(reply&&receipt){[client acknowledgeGameplay:receipt[@"request_key"]witness:receipt[@"after"]completion:^(NSDictionary *,NSError *ackError){completion(ackError?nil:reply,ackError);}];return;}
    if(!reply)action->fail();completion(reply,reply?nil:(identityError?:failure(action->failureCode())));
   }];
   }];
   }];
   }];
  };
  [client pendingWeaponScoutWithCompletion:^(NSDictionary *pending,NSError *pendingError){
   if(pendingError){action->fail();completion(nil,pendingError);return;}
   if([pending[@"pending"]isEqual:@YES]){
    [client ensureMultiplayerIdentityWithCompletion:^(NSDictionary *identity,NSError *identityError){
     if(identityError){action->fail();completion(nil,identityError);return;}
     auto coordinator=[SAOWeaponScoutStartupCoordinator new];
     [coordinator resumeWithClient:client readCheckpoint:^NSDictionary *{return action->weaponCheckpoint();}
      load:^NSDictionary *(NSDictionary *projected,NSDictionary *transaction,NSDictionary *profile){return action->load(profile,identity,activate,transaction,projected);}
      readWitness:^NSDictionary *{return action->weaponWitness();}
      verifyCheckpoint:^BOOL(NSDictionary *expected,NSDictionary *profile){return action->verifyWeaponCheckpoint(expected,profile);}
      completion:^(NSDictionary *reply,NSError *error){
       if(!error&&[reply[@"rotation_ended"]isEqual:@YES]){resumeOrdinary();return;}
       if(!reply)action->fail();completion(reply,error);
      }];
    }];return;
   }
   resumeOrdinary();
  }];return true;
 }catch(...){return false;}
}
