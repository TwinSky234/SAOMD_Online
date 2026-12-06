#include "StartupRuntime.h"
#include "StartupService.hpp"
#include "StartupProfileService.hpp"
#include "NameService.hpp"
#include "TutorialService.hpp"
#include "NativeValue.hpp"
#include "ScoutRoster.hpp"
#include "PhotonRuntime.h"
#include "AccountMenuRuntime.h"
#include "PhotonPrelude.hpp"
#include "RetainedContextProof.hpp"
#include "StartupProfileActivation.hpp"
#include "StartupProfileImport.hpp"
#include "StartupIntroRoute.hpp"
#include "ExternalAssetRuntime.h"
#include "StartupTutorialGate.hpp"
#include "CompletedScoutGuide.hpp"
#include "CompletedEquipmentGuide.hpp"
#include "CompletedNativeGuides.hpp"
#include "QuestRankRuntime.h"
#include "GameplayRuntime.h"
#include "QuestRankData.hpp"
#include "NativeJSON.hpp"
#include "NativeEquipment.hpp"
#import "../backend/SAOScoutJournal.h"
#include <memory>
#include "NativeProfileSnapshot.hpp"
#include "NativeAppDefaults.hpp"
#include "ProfileNetworkActivation.hpp"
#include "OwnedProfileAcceptance.hpp"
#include "OwnedCheckpointIdentity.hpp"
#include "NativeUserInfoData.hpp"
#include "NativeFormationData.hpp"
#include "ScoutDrawService.hpp"
#include "WeaponScoutService.hpp"
#import "StartupOwnedBinding.h"
#import "../backend/SAOProfileResumeCheckpoint.h"
#import <UIKit/UIKit.h>
#import "../backend/SAOCoopContract.h"
#import "../backend/SAOFreshEnrollment.h"
#import "DeviceTransfer.h"
#include "frida-gum.h"
#include <atomic>
#include <array>
#include <functional>
#include <string>
namespace {
using RegisterReply=std::function<void(bool,std::string,std::int32_t)>;
using Register=void(*)(void *,const std::string &,const std::string &,std::uint64_t,RegisterReply);
using NameReply=std::function<void(bool,std::int32_t)>;
using EditName=void(*)(void *,const std::string &,const std::string &,std::uint64_t,const saomd::NativeValueMap &,NameReply);
using TutorialAll=void(*)(void *,const std::string &,const std::string &,std::uint64_t,saomd::TutorialAllReply);
using TutorialProgress=void(*)(void *,const std::string &,const std::string &,std::uint64_t,saomd::TutorialProgressReply);
constexpr std::array<std::uintptr_t,4> tutorialSites{0x1d6cf8,0x1df264,0x1df4a8,0x1df4c8};
struct StartupRuntime {
  GumInterceptor *gum;std::uintptr_t image;SAOBackendClient *__strong client;SAOStartupLedger *__strong ledger;
  NSString *__strong enrollment;Register originalRegister=nullptr;saomd::StartupProfileDelegate originalProfile=nullptr;
  EditName originalName=nullptr;
  bool(*originalSceneChange)(void *,std::uint32_t,std::uint32_t,std::uint32_t)=nullptr;bool introHook=false,introRouted=false;unsigned introRoutes=0,introAttempts=0,scoutGuideRepairs=0,equipmentGuideRepairs=0,nativeGuideRepairs=0;NSDictionary *__strong introObservation;unsigned introPhase=0;std::array<unsigned,32> introPhases{};
  std::array<void *,4> originalTutorial{};unsigned tutorialHookMask=0,tutorialReads=0,tutorialReplies=0,tutorialFailures=0;
  void(*originalIntroUpdate)(void *,float)=nullptr;bool introUpdateHook=false,introResourcesPending=false;
  unsigned introResourceWaits=0,introResourceFailures=0;CFAbsoluteTime introResourceRetryAt=0;
  GumInvocationListener *profileEvent=nullptr,*introOffline=nullptr;unsigned introPreferenceReads=0;
  NSDictionary *__strong lastTutorialRequest;NSDictionary *__strong lastTutorialFailure;unsigned preOwnerIntroAdmissions=0;
  std::atomic<unsigned> depth{0};unsigned pending=0,registrationReplies=0,profileReplies=0,nameReplies=0,failures=0;
  std::uint64_t generation=0;bool active=false,registrationHook=false,profileHook=false,nameHook=false,establishedNameBusy=false;
  void *photon=nullptr;void *menus=nullptr;NSDictionary *__strong ownedBinding;
  NSTimer *__strong checkpointTimer;id __strong backgroundObserver;unsigned checkpointWrites=0,checkpointFailures=0,aliasRequests=0,characterEvents=0,deferredCharacterEvents=0;
  NSString *__strong lastProfilePath;NSString *__strong lastErrorDomain;NSInteger lastErrorCode=0;
  NSArray *__strong profileErrorHistory;unsigned profileAcceptanceCode=0;NSDictionary *__strong profileRequestState;NSString *__strong checkpointException;
  saomd::ProfileNetworkActivation networkActivation;bool networkRefresh=false,retryQueued=false;
  CFAbsoluteTime networkRetryAt=0;unsigned networkFailures=0;NSString *__strong activationStage;NSDictionary *__strong networkPreflight;
  bool context(void *driver,std::uint64_t uid){
    if(!active||!NSThread.isMainThread||!driver)return false;
    NSDictionary *state=[ledger freshRegistrationState];if(![state[@"enrollment"]isEqual:enrollment])return false;
    auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();if(!api||saomd::scoutRead<void *>(api,0x10)!=driver||saomd::scoutRead<std::uint64_t>(api,0x80)!=uid)return false;
    if(uid==0&&!saomd::emptyStartupProfile(api))return false;
    auto table=saomd::scoutRead<const std::uintptr_t *>(driver,0);
    return table&&table[-1]==image+0x112b578;
  }
  void revoke(){
    active=false;gum_interceptor_begin_transaction(gum);
    if(registrationHook)gum_interceptor_revert(gum,reinterpret_cast<void *>(image+0x1d6490));
    if(profileHook)gum_interceptor_revert(gum,reinterpret_cast<void *>(image+0x1d6780));
    if(nameHook)gum_interceptor_revert(gum,reinterpret_cast<void *>(image+0x1d7274));
    for(unsigned i=0;i<tutorialSites.size();++i)if(tutorialHookMask&(1u<<i))gum_interceptor_revert(gum,reinterpret_cast<void *>(image+tutorialSites[i]));
    tutorialHookMask=0;
    if(introHook)gum_interceptor_revert(gum,reinterpret_cast<void *>(image+0x228ae8));introHook=false;
    if(introUpdateHook)gum_interceptor_revert(gum,reinterpret_cast<void *>(image+0x721558));introUpdateHook=false;
    if(introOffline)gum_interceptor_detach(gum,introOffline);
    if(profileEvent)gum_interceptor_detach(gum,profileEvent);
    gum_interceptor_end_transaction(gum);registrationHook=profileHook=nameHook=false;
  }
};
StartupRuntime *installed=nullptr;
struct Depth {StartupRuntime *r;Depth(StartupRuntime *p):r(p){++r->depth;}~Depth(){--r->depth;}};
StartupRuntime *current(){auto ctx=gum_interceptor_get_current_invocation();return ctx?static_cast<StartupRuntime *>(gum_invocation_context_get_replacement_data(ctx)):nullptr;}
NSString *tutorialOwner(StartupRuntime *r,void *driver,std::uint64_t uid){
 if(!r->context(driver,uid))return nil;
 auto owner=[r->client existingPublicOwner:nil][@"player_id"];auto state=[r->ledger snapshotForOwner:owner];
 return [state[@"original_flow_revision"]isEqual:@1]&&[state[@"original_registration"][@"player_id"]isEqual:owner]?owner:nil;
}
void reconcileScoutGuide(StartupRuntime *r,NSString *owner){@try{try{
 auto state=[r->ledger snapshotForOwner:owner];if(![state[@"enrollment"]isEqual:r->enrollment])return;
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();if(!api||!saomd::scoutRead<const void *>(api,0x60))return;
 if(!SAOCanCaptureOwnedCheckpoint(r->ownedBinding,[r->client existingPublicOwner:nil],true,saomd::scoutRead<std::uint64_t>(api,0x80)))return;
 for(NSDictionary *row in SAOCompletedNativeGuides(state,owner,SAONativeAppDefaults(r->image)))
  if([r->ledger recordOriginalProgress:row owner:owner verifiedVersions:@{row[@"tutorial_type"]:row[@"tutorial_version"]} error:nil])++r->nativeGuideRepairs;
 if([state[@"tutorial_ids"]containsObject:@3]&&[state[@"tutorial_ids"]containsObject:@15])return;
 auto support=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
 auto journal=[[SAOScoutJournal alloc]initForTutorialWithDirectory:[support URLByAppendingPathComponent:@"SAOMDOnline/tutorial-scout-v1" isDirectory:YES]];
 auto transaction=[journal snapshotForOwner:owner error:nil];
 NSMutableArray *roster=[NSMutableArray array];
 for(auto row:saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(r->image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(r->image+0xcc74)))
  [roster addObject:@{@"native_user_id":@(row.id),@"character_id":@(row.master)}];
 auto progress=SAOCompletedScoutGuide(state,owner,SAONativeAppDefaults(r->image),transaction,roster);
 if(progress&&[r->ledger recordOriginalProgress:progress owner:owner verifiedVersions:@{@3:progress[@"tutorial_version"]} error:nil])++r->scoutGuideRepairs;
 if(![state[@"tutorial_ids"]containsObject:@15]){
  auto weaponJournal=[[SAOWeaponScoutJournal alloc]initWithDirectory:[support URLByAppendingPathComponent:@"SAOMDOnline/requests" isDirectory:YES]];
  auto weapon=[weaponJournal snapshotForOwner:owner error:nil];if(!weapon)return;
  auto characters=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(r->image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(r->image+0xcc74));
  NSMutableArray *equipment=[NSMutableArray array];
  for(auto row:saomd::readNativeEquipment(api,characters).records)
   [equipment addObject:@{@"id":@(row.id),@"master_equipment_id":@(row.master)}];
  auto completed=SAOCompletedEquipmentGuide(state,owner,SAONativeAppDefaults(r->image),weapon,
   [NSString stringWithFormat:@"%llu",static_cast<unsigned long long>(saomd::scoutRead<std::uint64_t>(api,0x80))],equipment);
  if(completed&&[r->ledger recordOriginalProgress:completed owner:owner verifiedVersions:@{@15:completed[@"tutorial_version"]} error:nil])++r->equipmentGuideRepairs;
 }
 }catch(...){}}@catch(NSException *exception){(void)exception;}}
void tutorialAll(void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,saomd::TutorialAllReply callback){
 auto r=current();Depth depth(r);NSString *owner=tutorialOwner(r,driver,uid);
 if(!owner){reinterpret_cast<TutorialAll>(r->originalTutorial[0])(driver,prefix,key,uid,std::move(callback));return;}
 reconcileScoutGuide(r,owner);
 if(sao_deliver_original_tutorial_snapshot(r->ledger,owner,&callback,r->image)){++r->tutorialReads;return;}
 ++r->tutorialFailures;saomd::TutorialAllData empty;callback(empty,false,std::string());
}
void tutorialProgress(void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,saomd::TutorialProgressReply callback){
 auto r=current();Depth depth(r);NSString *owner=tutorialOwner(r,driver,uid);
 if(!owner){reinterpret_cast<TutorialProgress>(r->originalTutorial[1])(driver,prefix,key,uid,std::move(callback));return;}
 reconcileScoutGuide(r,owner);
 if(sao_deliver_original_tutorial_progress(r->ledger,owner,&callback,r->image)){++r->tutorialReads;return;}
 ++r->tutorialFailures;saomd::NativeValueVector empty;callback(empty,false);
}
void tutorialMutation(bool clearing,void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,const saomd::NativeValueMap &body,NameReply callback){
 auto r=current();Depth depth(r);NSString *owner=tutorialOwner(r,driver,uid);
 if(!owner){reinterpret_cast<EditName>(r->originalTutorial[clearing?3:2])(driver,prefix,key,uid,body,std::move(callback));return;}
 NSDictionary *diagnostic=nil;
 bool handled=sao_ack_original_tutorial_request(r->ledger,owner,body,clearing,&callback,r->image,^BOOL{
  return installed==r&&[tutorialOwner(r,driver,uid)isEqual:owner];
 },&diagnostic);
 r->lastTutorialRequest=diagnostic;
 if(![diagnostic[@"saved"]boolValue])r->lastTutorialFailure=diagnostic;
 if(handled){if([diagnostic[@"saved"]boolValue])++r->tutorialReplies;else ++r->tutorialFailures;return;}
 ++r->tutorialFailures;callback(false,-1);
}
void tutorialStart(void *d,const std::string &p,const std::string &k,std::uint64_t u,const saomd::NativeValueMap &b,NameReply c){tutorialMutation(false,d,p,k,u,b,std::move(c));}
void tutorialClear(void *d,const std::string &p,const std::string &k,std::uint64_t u,const saomd::NativeValueMap &b,NameReply c){tutorialMutation(true,d,p,k,u,b,std::move(c));}
void beforeProfileScene(GumInvocationContext *context,gpointer data){
  auto r=static_cast<StartupRuntime *>(data);
  if(!NSThread.isMainThread||!r->active)return;
  Depth depth(r);
  if(reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(context))==r->image+0x42770c){
    ++r->characterEvents;if(reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_nth_argument(context,4))!=0)++r->deferredCharacterEvents;
  }
  saomd::StartupProfileActivation::originalProfileEvent(r->image,gum_invocation_context_get_nth_argument(context,0),
    reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(context)),
    reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_nth_argument(context,3))!=0);
}
bool ownedNetworkContext(StartupRuntime *r){
 if(!r||!r->active||!r->ownedBinding||!NSThread.isMainThread)return false;
 auto owner=[r->client existingPublicOwner:nil];auto identity=r->ownedBinding[@"identity"];auto wire=SAOMultiplayerWireUserID(identity,owner);
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
 return api&&saomd::scoutRead<const void *>(api,0x60)&&SAOValidMultiplayerIdentity(identity,owner)&&[r->ownedBinding[@"owned_profile"][@"player"][@"id"]isEqual:owner[@"player_id"]]&&
  r->context(saomd::scoutRead<void *>(api,0x10),wire);
}
void introUpdate(void *scene,float delta){
 auto r=current();Depth depth(r);
 if(!r->active||!NSThread.isMainThread||!scene||saomd::scoutRead<std::uintptr_t>(scene,0)!=r->image+0x1277f68){r->originalIntroUpdate(scene,delta);return;}
 auto phase=saomd::scoutRead<std::uint8_t>(scene,0x308);r->introPhase=phase;
 // Phase 14 follows native Name Entry. The full release must be available
 // before the tutorial battle, movie, or Town can request further assets.
 if(phase>=14&&sao_finish_first_install_resources(scene)){
  reinterpret_cast<void (*)(void *,float)>(r->image+0x228800)(scene,delta);return;
 }
 // Link Start can enter InitializeScene directly. Both an unregistered
 // installation and its registered-but-unfinished retry need the native intro.
 if(!r->introRouted&&phase>=1&&phase<=10&&sao_link_start_resources_ready()){
  auto state=[r->ledger freshRegistrationState];auto owner=[r->client existingPublicOwner:nil];
  auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
  const bool empty=saomd::emptyStartupProfile(api);
  if(SAOOriginalIntroBeforeRegistration(state,owner,r->enrollment,empty)){
   r->introRouted=true;++r->preOwnerIntroAdmissions;
  }else if(SAOOriginalIntroAdmission(state,owner,r->enrollment,SAONativeAppDefaults(r->image),empty)){
   r->introRouted=true;++r->introRoutes;
  }
 }
 if(phase<r->introPhases.size()&&r->introPhases[phase]<UINT32_MAX)++r->introPhases[phase];
 if(r->introRouted)sao_prepare_original_touch_guide(r->image);
 auto owner=[r->client existingPublicOwner:nil];auto state=[r->ledger freshRegistrationState];
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
 if(r->introRouted&&SAOOriginalNameResourcesRequired(state,owner,r->enrollment,phase,saomd::emptyStartupProfile(api))&&
    !sao_original_startup_resource_path(@"ui/name_input/name_input_s.csb")){
  ++r->introResourceWaits;
  if(!r->introResourcesPending&&CFAbsoluteTimeGetCurrent()>=r->introResourceRetryAt){
   r->introResourcesPending=true;++r->pending;
   // Retain identity/API evidence only, never an InitializeScene pointer.
   // The next normal frame enters the original phase12 once the map is ready.
   sao_prepare_fresh_startup_ui(r->ledger,owner[@"player_id"],^BOOL{
    auto saved=[r->ledger freshRegistrationState];
    return NSThread.isMainThread&&r->active&&[[r->client existingPublicOwner:nil]isEqual:owner]&&
      [saved[@"enrollment"]isEqual:r->enrollment]&&[saved[@"phase"]isEqual:@"ACCOUNT_BOUND"]&&
      reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)()==api&&saomd::emptyStartupProfile(api);
   },^(BOOL ready,NSError *error){
    r->introResourcesPending=false;--r->pending;
    if(!ready||error){++r->introResourceFailures;r->introResourceRetryAt=CFAbsoluteTimeGetCurrent()+5;}
   });
  }
  return;
 }
 r->originalIntroUpdate(scene,delta);
}
void beforeIntroOffline(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<StartupRuntime *>(data);
 auto admit=static_cast<bool *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(bool)));*admit=false;
 if(!NSThread.isMainThread||!r->active||!r->introRouted)return;
 auto address=reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(ctx));
 if(address!=r->image+0x4fdaf0)return;
 auto owner=[r->client existingPublicOwner:nil];auto state=[r->ledger freshRegistrationState];
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
 bool beforeOwner=SAOOriginalIntroBeforeRegistration(state,owner,r->enrollment,saomd::emptyStartupProfile(api));
 bool enrolled=[state[@"enrollment"]isEqual:r->enrollment]&&[state[@"owner"]isEqual:owner[@"player_id"]]&&
  [state[@"original_registration"][@"player_code"]isEqual:owner[@"player_code"]];
 *admit=saomd::startupTutorialPreferenceRoute(address-r->image,true,r->active,r->introRouted,beforeOwner||enrolled,
   beforeOwner||SAOOriginalIntroPending(state,owner[@"player_id"],SAONativeAppDefaults(r->image)));
}
void afterIntroOffline(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<StartupRuntime *>(data);
 auto admitted=static_cast<bool *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(bool)));
 if(*admitted&&r->active&&NSThread.isMainThread){
  ++r->introPreferenceReads;gum_invocation_context_replace_return_value(ctx,nullptr);
 }
}
bool originalSceneChange(void *scene,std::uint32_t destination,std::uint32_t argument,std::uint32_t extra){
 auto r=current();Depth depth(r);
 if(!NSThread.isMainThread||!r->active||!scene||destination!=2||
    saomd::scoutRead<std::uintptr_t>(scene,0)!=r->image+0x1173550)return r->originalSceneChange(scene,destination,argument,extra);
 ++r->introAttempts;
 auto owner=[r->client existingPublicOwner:nil];auto state=[r->ledger snapshotForOwner:owner[@"player_id"]];
 auto preferences=SAONativeAppDefaults(r->image);bool context=ownedNetworkContext(r);
 bool pending=SAOOriginalIntroPending(state,owner[@"player_id"],preferences);
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
 bool empty=saomd::emptyStartupProfile(api);
 bool enrolled=[state[@"enrollment"]isEqual:r->enrollment]&&[state[@"owner"]isEqual:owner[@"player_id"]]&&
  [state[@"original_registration"][@"player_code"]isEqual:owner[@"player_code"]];
 r->introObservation=@{@"native_phase":@(saomd::scoutRead<std::uint8_t>(scene,0x308)),@"owned_context":@(context),
  @"enrollment_matches":@(enrolled),@"pending_original_intro":@(pending),@"native_profile_empty":@(empty)};
 if(!r->introRouted&&sao_link_start_resources_ready()&&
    SAOOriginalIntroAdmission(state,owner,r->enrollment,preferences,empty)){
  // StartScene also requests the title during boot. Only redirect after the
  // title has accepted Link Start and opened the verified startup archive.
  // Profile, name, Scout and Photon keep their authenticated guards.
  r->introRouted=true;
  if(r->originalSceneChange(scene,3,0,0)){++r->introRoutes;return true;}
  r->introRouted=false;
  return false;
 }
 return r->originalSceneChange(scene,destination,argument,extra);
}
bool commitScoutProfile(StartupRuntime *r,NSDictionary *server){@try{try{
 if(!ownedNetworkContext(r)||!server)return false;
 auto owner=[r->client existingPublicOwner:nil];auto identity=r->ownedBinding[@"identity"];
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
 auto snapshot=SAONativeProfileSnapshot(r->image,api,SAONativeAppDefaults(r->image));
 auto profile=SAORuntimeOwnedProfile(server,snapshot);if(!profile)return false;
 auto rows=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(r->image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(r->image+0xcc74));
 NSMutableArray *native=[NSMutableArray array];for(const auto &row:rows)[native addObject:@{@"id":@(row.id),@"master":@(row.master),@"level":@(row.level),@"owner":identity[@"native_user_id"]}];
 auto binding=[[SAOStartupOwnedBinding alloc]initWithURL:SAOProfileStateURL(@"startup-owned-binding-v1.json")];
 NSDictionary *candidate=[binding confirmProfile:profile identity:identity owner:owner enrollment:r->enrollment nativeRoster:native formation:snapshot[@"formation"] error:nil];
 if(!candidate||!SAOCommitReadbackProfileCheckpoint(snapshot,candidate,owner,r->enrollment))return false;
 r->ownedBinding=[candidate copy];r->networkRefresh=true;++r->checkpointWrites;
 return sao_account_menu_adopt_verified_roster(r->menus);
 }catch(...){return false;}}@catch(NSException *e){return false;}}
void tryPhoton(StartupRuntime *r){
 if(!r||!NSThread.isMainThread)return;
 auto owner=[r->client existingPublicOwner:nil];auto identity=r->ownedBinding[@"identity"];auto wire=SAOMultiplayerWireUserID(identity,owner);
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();auto driver=api?saomd::scoutRead<void *>(api,0x10):nullptr;
 auto table=driver?saomd::scoutRead<const std::uintptr_t *>(driver,0):nullptr;
 r->networkPreflight=@{@"startup_active":@(r->active),@"owned_binding_present":@(r->ownedBinding!=nil),@"identity_valid":@(SAOValidMultiplayerIdentity(identity,owner)),
  @"profile_owner_matches":@([r->ownedBinding[@"owned_profile"][@"player"][@"id"]isEqual:owner[@"player_id"]]),@"native_api_present":@(api!=nullptr),@"native_user_present":@(api&&saomd::scoutRead<const void *>(api,0x60)!=nullptr),
  @"uid_matches_wire":@(api&&saomd::scoutRead<std::uint64_t>(api,0x80)==wire),@"driver_type_matches":@(table&&table[-1]==r->image+0x112b578),
  @"enrollment_matches":@([[r->ledger freshRegistrationState][@"enrollment"]isEqual:r->enrollment])};
 if(!ownedNetworkContext(r)){r->activationStage=@"owned-profile-ready-multiplayer-context-pending";return;}
 auto proof=SAORetainedContextProof(r,ownedNetworkContext);
 if(!r->menus){
  sao_set_scout_profile_commit(^BOOL(NSDictionary *profile){return commitScoutProfile(r,profile);});
  sao_set_weapon_scout_profile_commit(^BOOL(NSDictionary *profile){return commitScoutProfile(r,profile);});
 }
 if(!r->menus)r->menus=sao_install_account_menu_runtime(r->gum,r->image,r->client,proof,r->ledger);
 if(r->networkActivation.ready()&&!r->networkRefresh)return;
 auto attempt=r->networkActivation.attempts();
 bool ok=r->networkActivation.attempt([proof]{return proof()!=NO;},[r,proof]{
  NSDictionary *reply=r->ownedBinding;
  if(r->photon)return sao_refresh_photon_runtime_profile(r->photon,reply[@"owned_profile"],reply[@"native_mapping"])!=NO;
  r->photon=sao_install_photon_runtime(r->gum,r->image,r->client,r->ledger,reply[@"identity"],reply[@"owned_profile"],reply[@"native_mapping"],proof);
  return r->photon!=nullptr;
 });
 if(ok){r->networkRefresh=false;r->activationStage=@"profile-and-multiplayer-active";auto wallet=saomd::scoutRead<std::int32_t>(api,0x620);if(wallet>=0)reinterpret_cast<void(*)(void *,std::int32_t)>(r->image+0x407734)(api,wallet);}
 else {r->activationStage=@"owned-profile-ready-multiplayer-pending";if(r->networkActivation.attempts()!=attempt)++r->networkFailures;}
 r->networkRetryAt=CFAbsoluteTimeGetCurrent()+5;
}
void queuePhotonRetry(StartupRuntime *r){
 if(r->retryQueued||r->networkActivation.ready()||r->networkActivation.attempts()>=3)return;
 r->retryQueued=true;++r->pending;auto generation=r->generation;
 dispatch_async(dispatch_get_main_queue(),^{r->retryQueued=false;--r->pending;
  if(r->active&&r->generation==generation&&r->ownedBinding)tryPhoton(r);
 });
}
void checkpointUnsafe(StartupRuntime *r){
  if(!r||!r->active||!r->ownedBinding||r->pending||r->depth.load()||!NSThread.isMainThread)return;
  auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
  if(!api||!SAOCanCaptureOwnedCheckpoint(r->ownedBinding,[r->client existingPublicOwner:nil],saomd::scoutRead<const void *>(api,0x60)!=nullptr,saomd::scoutRead<std::uint64_t>(api,0x80)))return;
  if(CFAbsoluteTimeGetCurrent()>=r->networkRetryAt)tryPhoton(r);
  reconcileScoutGuide(r,[r->client existingPublicOwner:nil][@"player_id"]);
  if(SAOSaveLiveProfileCheckpoint(r->image,r->ownedBinding,[r->client existingPublicOwner:nil],r->enrollment))++r->checkpointWrites;
  // A transient capture rejection must not invalidate the previous complete,
  // disk-verified checkpoint. No partially captured model is written.
  else ++r->checkpointFailures;
}
void checkpoint(StartupRuntime *r){@try{try{checkpointUnsafe(r);}catch(...){if(r){++r->checkpointFailures;r->checkpointException=@"native-checkpoint-exception";}}}@catch(NSException *e){if(r){++r->checkpointFailures;r->checkpointException=e.name?:@"objective-c-checkpoint-exception";}}}
void afterProfileScene(GumInvocationContext *,gpointer data){checkpoint(static_cast<StartupRuntime *>(data));}
void registration(void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,RegisterReply callback){
  auto r=current();Depth depth(r);
  if(!r->context(driver,uid)){r->originalRegister(driver,prefix,key,uid,std::move(callback));return;}
  if(SAODeviceTransferAwaitingCompletion()){callback(false,std::string(),-1);return;}
  auto generation=++r->generation;++r->pending;
  bool started=sao_register_original_fresh_player(r->client,r->ledger,&callback,r->image,
    ^BOOL{return r->context(driver,uid)&&r->generation==generation;},^(NSDictionary *reply,NSError *error){
      if(error)++r->failures;else ++r->registrationReplies;--r->pending;
    });
  if(!started){--r->pending;++r->failures;callback(false,std::string(),-1);}
}
void loadStartupProfile(StartupRuntime *r,void *driver,const std::string &prefix,const std::string &key,
                        std::uint64_t uid,saomd::StartupUserAllReply callback){
  Depth depth(r);
  if(NSThread.isMainThread&&r->active&&uid<=1&&[r->client existingPublicOwner:nil]){
    auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();auto target=saomd::scoutRead<void *>(&callback,24);
    if(api&&target&&saomd::scoutRead<std::uintptr_t>(target,0)==r->image+0x11b8668&&saomd::scoutRead<void *>(target,8)==api&&saomd::scoutRead<void *>(api,0x10)==driver){
      auto actual=saomd::scoutRead<std::uint64_t>(api,0x80);
      if(actual>=100000000&&actual<=INT32_MAX){uid=actual;++r->aliasRequests;}
    }
  }
  if(!r->context(driver,uid)){
    // Once this fresh namespace owns an account, an old alias must not bypass
    // the owned loader and silently reinstall DummyDriver's unlocked roster.
    auto api=NSThread.isMainThread?reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)():nullptr;
    if(r->active&&api&&saomd::scoutRead<void *>(api,0x10)==driver&&[r->client existingPublicOwner:nil]){
      saomd::StartupUserAllView empty;callback(empty,false,std::string());++r->failures;return;
    }
    r->originalProfile(driver,prefix,key,uid,std::move(callback));return;
  }
  if(SAODeviceTransferAwaitingCompletion()){
    saomd::StartupUserAllView empty;callback(empty,false,std::string());return;
  }
  const std::string resourcePrefix=prefix,resourceKey=key;
  auto resumeProfile=std::make_shared<saomd::StartupUserAllReply>(callback);
  auto resourceGeneration=r->generation;
  if(!sao_first_install_name_phase()&&sao_gate_game_resources(^{
    if(installed==r&&r->active&&r->generation==resourceGeneration&&r->context(driver,uid))
      loadStartupProfile(r,driver,resourcePrefix,resourceKey,uid,std::move(*resumeProfile));
  }))return;
  // The empty fresh-profile service also covers offline startup paths that
  // skip the registration driver. It captures this callback first, then saves
  // the enrollment/credential and completes registration before profile HTTP.
  sao_prepare_original_touch_guide(r->image);
  auto generation=++r->generation;++r->pending;
  auto requestAPI=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
  r->profileAcceptanceCode=0;
  r->profileRequestState=@{@"native_user_present":@(requestAPI&&saomd::scoutRead<const void *>(requestAPI,0x60)!=nullptr),
    @"empty_native_profile":@(saomd::emptyStartupProfile(requestAPI)),@"requested_uid":@(uid)};
  bool started=sao_request_original_startup_profile(r->client,r->ledger,&callback,r->image,driver,&prefix,&key,uid,r->originalProfile,
    ^BOOL{return r->context(driver,uid)&&r->generation==generation;},
    ^BOOL(std::uint64_t wire){return wire>=100000000&&wire<=INT32_MAX&&r->context(driver,wire)&&r->generation==generation;},^BOOL(NSDictionary *reply){
      NSDictionary *boundOwner=[r->client existingPublicOwner:nil];
      auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();if(!r->active||!api)return NO;
      r->profileAcceptanceCode=10;
      auto nativeRows=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(r->image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(r->image+0xcc74));
      if(!SAOAcceptNativeProfileBinding(reply,boundOwner,[r->ledger snapshotForOwner:boundOwner[@"player_id"]],r->enrollment,
         saomd::scoutRead<std::uint64_t>(api,0x80),nativeRows,sao_read_original_user_info_witness(r->image),sao_read_original_formation_witness(r->image),&r->profileAcceptanceCode))return NO;
      // The saved, adopted profile is the critical result. SDK installation
      // has separate diagnostics/retries and cannot turn it into P100101.
      return saomd::acceptOwnedProfile([&]{
        bool changed=r->photon&&![r->ownedBinding[@"native_mapping"]isEqual:reply[@"native_mapping"]];
        r->ownedBinding=[reply copy];r->activationStage=@"verified-owned-profile-retained";
        if(changed){r->networkRefresh=true;r->networkActivation.refreshRequired();}
        return true;
      },[&]{tryPhoton(r);queuePhotonRetry(r);});
    },^(NSDictionary *reply,NSError *error){
      if(error){++r->failures;r->lastErrorDomain=error.domain;r->lastErrorCode=error.code;
        NSMutableArray *history=[NSMutableArray arrayWithArray:r->profileErrorHistory?:@[]];
        [history addObject:@{@"domain":error.domain?:@"",@"code":@(error.code),@"acceptance_code":@(r->profileAcceptanceCode),@"request":r->profileRequestState?:@{}}];
        if(history.count>8)[history removeObjectAtIndex:0];r->profileErrorHistory=[history copy];
      }else{
        r->lastErrorDomain=nil;r->lastErrorCode=0;r->lastProfilePath=reply[@"profile_load_path"]?:@"first-owned-import";
        ++r->profileReplies;
        // Activation already ran before the original scene notification.
      }--r->pending;
    });
  if(!started){--r->pending;++r->failures;saomd::StartupUserAllView empty;callback(empty,false,std::string());}
}
void profile(void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,saomd::StartupUserAllReply callback){
  loadStartupProfile(current(),driver,prefix,key,uid,std::move(callback));
}
void name(void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,const saomd::NativeValueMap &body,NameReply callback){
  auto r=current();Depth depth(r);
  NSDictionary *state=[r->ledger freshRegistrationState];
  if(!r->context(driver,uid)){r->originalName(driver,prefix,key,uid,body,std::move(callback));return;}
  BOOL named=[state[@"phase"]isEqual:@"COMPLETE"]||([state[@"phase"]isEqual:@"ACCOUNT_BOUND"]&&[state[@"verified_name"] length]);
  if(named&&ownedNetworkContext(r)){
    if(r->establishedNameBusy)return;
    r->establishedNameBusy=true;++r->pending;
    NSDictionary *bound=[r->client existingPublicOwner:nil];
    bool started=sao_save_original_established_name(r->client,bound[@"player_id"],&callback,r->image,
      ^BOOL{return r->context(driver,uid)&&ownedNetworkContext(r)&&[[r->client existingPublicOwner:nil]isEqual:bound];},
      ^(BOOL applied){
        r->establishedNameBusy=false;--r->pending;
        if(applied){++r->nameReplies;checkpoint(r);}else ++r->failures;
      });
    if(!started){
      r->establishedNameBusy=false;--r->pending;++r->failures;
      sao_report_original_established_name_failure(r->image);
    }
    return;
  }
  if(![state[@"phase"]isEqual:@"ACCOUNT_BOUND"]){r->originalName(driver,prefix,key,uid,body,std::move(callback));return;}
  NSString *owner=[r->client existingPublicOwner:nil][@"player_id"];
  if(!owner){++r->failures;return;} // Native false also writes the name: never use it as an error reply.
  auto generation=++r->generation;++r->pending;
  bool started=sao_save_original_startup_name_guarded(r->client,r->ledger,owner,&callback,r->image,
    ^BOOL{return r->context(driver,uid)&&r->generation==generation;},^(BOOL applied,NSError *error){
      if(!applied||error)++r->failures;else ++r->nameReplies;--r->pending;
    });
  if(!started){--r->pending;++r->failures;}
}
}
extern "C" BOOL sao_read_startup_entry_policy(SAOReply completion){
 auto r=installed;
 if(!r||!r->active||!NSThread.isMainThread||!completion)return NO;
 [r->client readEntryPolicyWithCompletion:completion];
 return YES;
}
extern "C" BOOL sao_can_stage_first_install_resources(void){
 auto r=installed;
 if(!r||!r->active||!NSThread.isMainThread||SAODeviceTransferAwaitingCompletion())return NO;
 auto state=[r->ledger freshRegistrationState];
 auto owner=[r->client existingPublicOwner:nil];
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
 auto empty=saomd::emptyStartupProfile(api);
 return SAOOriginalIntroBeforeRegistration(state,owner,r->enrollment,empty)||
        SAOOriginalIntroAdmission(state,owner,r->enrollment,SAONativeAppDefaults(r->image),empty);
}
extern "C" void *sao_install_startup_runtime(void *interceptor,uintptr_t image,SAOBackendClient *client,SAOStartupLedger *ledger){
  if(!interceptor||!image||!client||!ledger||!NSThread.isMainThread||installed)return nullptr;
  NSDictionary *state=[ledger freshRegistrationState],*owner=[client existingPublicOwner:nil];
  NSString *phase=state[@"phase"],*enrollment=state[@"enrollment"];
  if(!enrollment||![@[@"OBSERVED",@"CREDENTIAL_WRITTEN",@"ACCOUNT_BOUND",@"COMPLETE"]containsObject:phase])return nullptr;
  if([phase isEqual:@"OBSERVED"]&&owner)return nullptr;
  if([@[@"ACCOUNT_BOUND",@"COMPLETE"]containsObject:phase]&&(!owner||![state[@"owner"]isEqual:owner[@"player_id"]]))return nullptr;
  auto r=new StartupRuntime;r->gum=static_cast<GumInterceptor *>(interceptor);r->image=image;r->client=client;r->ledger=ledger;r->enrollment=[enrollment copy];
  GumReplaceOptions options{};options.replacement_data=r;gpointer original=nullptr;bool ok=false;
  gum_interceptor_begin_transaction(r->gum);
  r->profileEvent=gum_make_call_listener(beforeProfileScene,afterProfileScene,r,nullptr);
  auto eventResult=r->profileEvent?gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+0x3fe04c),r->profileEvent,nullptr):GUM_ATTACH_WRONG_SIGNATURE;
  auto result=gum_interceptor_replace(r->gum,reinterpret_cast<void *>(image+0x1d6490),reinterpret_cast<void *>(registration),&original,&options);
  r->registrationHook=result==GUM_REPLACE_OK;r->originalRegister=reinterpret_cast<Register>(original);
  if(r->registrationHook&&original){
    original=nullptr;result=gum_interceptor_replace(r->gum,reinterpret_cast<void *>(image+0x1d6780),reinterpret_cast<void *>(profile),&original,&options);
    r->profileHook=result==GUM_REPLACE_OK;r->originalProfile=reinterpret_cast<saomd::StartupProfileDelegate>(original);
    ok=r->profileHook&&original&&eventResult==GUM_ATTACH_OK;
  }
  if(ok){
    original=nullptr;result=gum_interceptor_replace(r->gum,reinterpret_cast<void *>(image+0x1d7274),reinterpret_cast<void *>(name),&original,&options);
    r->nameHook=result==GUM_REPLACE_OK;r->originalName=reinterpret_cast<EditName>(original);ok=r->nameHook&&original;
  }
  if(ok){
    auto code=gum_interceptor_replace(r->gum,reinterpret_cast<void *>(image+0x228ae8),reinterpret_cast<void *>(originalSceneChange),&original,&options);
    r->introHook=code==GUM_REPLACE_OK;r->originalSceneChange=reinterpret_cast<bool(*)(void *,std::uint32_t,std::uint32_t,std::uint32_t)>(original);ok=r->introHook&&original;
  }
  if(ok){
    original=nullptr;auto code=gum_interceptor_replace(r->gum,reinterpret_cast<void *>(image+0x721558),reinterpret_cast<void *>(introUpdate),&original,&options);
    r->introUpdateHook=code==GUM_REPLACE_OK;r->originalIntroUpdate=reinterpret_cast<void(*)(void *,float)>(original);ok=r->introUpdateHook&&original;
  }
  if(ok){
    // This listener is installed before a profile exists. PhotonRuntime's
    // owned-profile replacement alone is too late for InitializeScene's first
    // tutorial-clear read. Do not retain a scene or change any clear flag.
    r->introOffline=gum_make_call_listener(beforeIntroOffline,afterIntroOffline,r,nullptr);
    ok=r->introOffline&&gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+0x665198),r->introOffline,nullptr)==GUM_ATTACH_OK;
  }
  if(ok){
    std::array<void *,4> replacements{reinterpret_cast<void *>(tutorialAll),reinterpret_cast<void *>(tutorialProgress),reinterpret_cast<void *>(tutorialStart),reinterpret_cast<void *>(tutorialClear)};
    for(unsigned i=0;i<tutorialSites.size()&&ok;++i){
      auto code=gum_interceptor_replace(r->gum,reinterpret_cast<void *>(image+tutorialSites[i]),replacements[i],&r->originalTutorial[i],&options);
      if(code==GUM_REPLACE_OK)r->tutorialHookMask|=1u<<i;
      ok=code==GUM_REPLACE_OK&&r->originalTutorial[i];
    }
  }
  if(!ok){
    if(r->introOffline)gum_interceptor_detach(r->gum,r->introOffline);
    if(r->introUpdateHook)gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+0x721558));
    if(r->introHook)gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+0x228ae8));
    if(r->registrationHook)gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+0x1d6490));
    if(r->profileHook)gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+0x1d6780));
    if(r->nameHook)gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+0x1d7274));
    for(unsigned i=0;i<tutorialSites.size();++i)if(r->tutorialHookMask&(1u<<i))gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+tutorialSites[i]));
    if(r->profileEvent)gum_interceptor_detach(r->gum,r->profileEvent);
  }
  gum_interceptor_end_transaction(r->gum);
  if(!ok){if(r->introOffline)g_object_unref(r->introOffline);if(r->profileEvent)g_object_unref(r->profileEvent);delete r;return nullptr;}g_object_ref(r->gum);r->active=true;installed=r;
  sao_bind_starter_resource_trace(r->ledger);
  r->checkpointTimer=[NSTimer scheduledTimerWithTimeInterval:5 repeats:YES block:^(NSTimer *){checkpoint(r);}];
  r->backgroundObserver=[NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *){checkpoint(r);}];
  return r;
}
extern "C" BOOL sao_uninstall_startup_runtime(void *runtime){
  auto r=static_cast<StartupRuntime *>(runtime);if(!r||r!=installed||!NSThread.isMainThread||r->pending||r->depth.load())return NO;
  if(r->photon){if(!sao_uninstall_photon_runtime(r->photon))return NO;r->photon=nullptr;}
  [r->checkpointTimer invalidate];r->checkpointTimer=nil;if(r->backgroundObserver)[NSNotificationCenter.defaultCenter removeObserver:r->backgroundObserver];r->backgroundObserver=nil;
  r->revoke();if(!gum_interceptor_flush(r->gum))return NO;installed=nullptr;if(r->introOffline)g_object_unref(r->introOffline);if(r->profileEvent)g_object_unref(r->profileEvent);g_object_unref(r->gum);delete r;return YES;
}
extern "C" BOOL sao_commit_quest_rank_profile(NSDictionary *reply){@try{try{
 auto r=installed;if(!ownedNetworkContext(r))return NO;auto owner=[r->client existingPublicOwner:nil];
 if(!SAOValidQuestRankReply(reply,owner[@"player_id"]))return NO;
 auto overlay=SAOQuestRankUserOverlay(reply[@"current"]);if(!overlay)return NO;
 auto before=sao_read_original_user_info_witness(r->image);auto formation=sao_read_original_formation_witness(r->image);if(!before||!formation)return NO;
 if([before[@"rank"]intValue]>[overlay[@"rank"]intValue]||[before[@"rank_point"]intValue]>[overlay[@"rank_point"]intValue])return NO;
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();auto user=saomd::scoutRead<const void *>(api,0x60);
 auto data=saomd::nativeJSONMap(overlay);reinterpret_cast<void(*)(const void *,const saomd::NativeValueMap *)>(r->image+0x4bdf58)(user,&data.asMap());
 auto after=sao_read_original_user_info_witness(r->image);if(!after||![formation isEqual:sao_read_original_formation_witness(r->image)])return NO;
 auto a=[before mutableCopy],b=[after mutableCopy];for(NSString *field in @[@"rank",@"rank_point",@"level_rank_point",@"necessary_rank_point",@"user_info_digest"]){[a removeObjectForKey:field];[b removeObjectForKey:field];}
 if(![a isEqual:b])return NO;for(NSString *field in overlay)if(![after[field]isEqual:overlay[field]])return NO;
 auto server=[(r->ownedBinding[@"backend_profile"]?:r->ownedBinding[@"owned_profile"])mutableCopy];auto player=[server[@"player"]mutableCopy];
 player[@"rank"]=reply[@"current"][@"rank"];player[@"rank_exp"]=reply[@"current"][@"rank_exp"];server[@"player"]=player;
 return commitScoutProfile(r,server);
 }catch(...){return NO;}}@catch(NSException *){return NO;}}
extern "C" BOOL sao_commit_gameplay_profile(NSDictionary *profile){@try{try{
 auto r=installed;if(!ownedNetworkContext(r)||![profile[@"player"][@"id"]isEqual:[r->client existingPublicOwner:nil][@"player_id"]])return NO;
 return commitScoutProfile(r,profile);
 }catch(...){return NO;}}@catch(NSException *){return NO;}}
extern "C" BOOL sao_checkpoint_owned_party(void){
 auto r=installed;
 if(!r||!NSThread.isMainThread)return NO;
 auto writes=r->checkpointWrites;
 checkpoint(r);
 return r->checkpointWrites!=writes;
}
extern "C" NSDictionary *sao_startup_runtime_status(void *runtime){
  auto r=static_cast<StartupRuntime *>(runtime);if(!r||r!=installed||!NSThread.isMainThread)return nil;
  return @{@"hooks_installed":@(r->active),@"registration_replies":@(r->registrationReplies),@"user_info_replies":@(r->profileReplies),
    @"original_name_resource_waits":@(r->introResourceWaits),@"original_name_resource_failures":@(r->introResourceFailures),@"original_name_resources_pending":@(r->introResourcesPending),
    @"original_intro_routes":@(r->introRoutes),@"original_intro_phase":@(r->introPhase),@"original_intro_phase_counts":@[@(r->introPhases[0]),@(r->introPhases[1]),@(r->introPhases[2]),@(r->introPhases[3]),@(r->introPhases[4]),@(r->introPhases[5]),@(r->introPhases[6]),@(r->introPhases[7]),@(r->introPhases[8]),@(r->introPhases[9]),@(r->introPhases[10]),@(r->introPhases[11]),@(r->introPhases[12]),@(r->introPhases[13]),@(r->introPhases[14]),@(r->introPhases[15]),@(r->introPhases[16]),@(r->introPhases[17]),@(r->introPhases[18]),@(r->introPhases[19]),@(r->introPhases[20]),@(r->introPhases[21]),@(r->introPhases[22]),@(r->introPhases[23]),@(r->introPhases[24]),@(r->introPhases[25]),@(r->introPhases[26]),@(r->introPhases[27]),@(r->introPhases[28]),@(r->introPhases[29]),@(r->introPhases[30]),@(r->introPhases[31])],@"completed_scout_guide_repairs":@(r->scoutGuideRepairs),@"completed_equipment_guide_repairs":@(r->equipmentGuideRepairs),@"completed_native_guide_repairs":@(r->nativeGuideRepairs),@"original_intro_attempts":@(r->introAttempts),@"original_intro_observation":r->introObservation?:@{},@"original_intro_route_hook":@(r->introHook),
    @"tutorial_reads":@(r->tutorialReads),@"tutorial_acknowledgements":@(r->tutorialReplies),@"tutorial_failures":@(r->tutorialFailures),@"last_tutorial_request":r->lastTutorialRequest?:@{},@"last_tutorial_failure":r->lastTutorialFailure?:@{},@"original_intro_preference_reads":@(r->introPreferenceReads),@"original_intro_preowner_admissions":@(r->preOwnerIntroAdmissions),
    @"profile_error_history":r->profileErrorHistory?:@[],@"profile_acceptance_code":@(r->profileAcceptanceCode),@"profile_request_state":r->profileRequestState?:@{},
    @"checkpoint_exception":r->checkpointException?:@"",
    @"character_completion_events":@(r->characterEvents),@"deferred_character_completion_events":@(r->deferredCharacterEvents),@"photon_prelude":sao_photon_prelude_status(),@"account_menus":sao_account_menu_runtime_status(r->menus),@"multiplayer_preflight":r->networkPreflight?:@{},@"profile_activation_stage":r->activationStage?:@"not-attempted",@"multiplayer_activation_attempts":@(r->networkActivation.attempts()),@"multiplayer_activation_failures":@(r->networkFailures),@"multiplayer_install":sao_photon_runtime_install_status()?:@{},@"profile_load_path":r->lastProfilePath?:@"not-completed",@"profile_error_domain":r->lastErrorDomain?:@"",@"profile_error_code":@(r->lastErrorCode),@"retired_alias_requests":@(r->aliasRequests),@"checkpoint_writes":@(r->checkpointWrites),@"checkpoint_failures":@(r->checkpointFailures),@"name_replies":@(r->nameReplies),@"pending":@(r->pending),@"failures":@(r->failures),@"native_ownership_bound":@(r->ownedBinding!=nil),@"numeric_uid_bound":@(r->ownedBinding!=nil),
    @"photon_runtime_active":@(r->photon!=nullptr),@"photon":r->photon?(sao_photon_runtime_status(r->photon)?:@{}):@{}};
}
