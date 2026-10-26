#include "StartupRuntime.h"
#include "StartupService.hpp"
#include "StartupProfileService.hpp"
#include "NameService.hpp"
#include "NativeValue.hpp"
#include "ScoutRoster.hpp"
#include "PhotonRuntime.h"
#include "StartupProfileActivation.hpp"
#include "StartupProfileImport.hpp"
#include "NativeProfileSnapshot.hpp"
#include "NativeAppDefaults.hpp"
#import "../backend/SAOProfileResumeCheckpoint.h"
#import <UIKit/UIKit.h>
#import "../backend/SAOCoopContract.h"
#import "../backend/SAOFreshEnrollment.h"
#include "frida-gum.h"
#include <atomic>
#include <functional>
#include <string>
namespace {
using RegisterReply=std::function<void(bool,std::string,std::int32_t)>;
using Register=void(*)(void *,const std::string &,const std::string &,std::uint64_t,RegisterReply);
using NameReply=std::function<void(bool,std::int32_t)>;
using EditName=void(*)(void *,const std::string &,const std::string &,std::uint64_t,const saomd::NativeValueMap &,NameReply);
struct StartupRuntime {
  GumInterceptor *gum;std::uintptr_t image;SAOBackendClient *__strong client;SAOStartupLedger *__strong ledger;
  NSString *__strong enrollment;Register originalRegister=nullptr;saomd::StartupProfileDelegate originalProfile=nullptr;
  EditName originalName=nullptr;
  GumInvocationListener *profileEvent=nullptr;
  std::atomic<unsigned> depth{0};unsigned pending=0,registrationReplies=0,profileReplies=0,nameReplies=0,failures=0;
  std::uint64_t generation=0;bool active=false,registrationHook=false,profileHook=false,nameHook=false;
  void *photon=nullptr;NSDictionary *__strong ownedBinding;
  NSTimer *__strong checkpointTimer;id __strong backgroundObserver;unsigned checkpointWrites=0,checkpointFailures=0,aliasRequests=0;
  NSString *__strong lastProfilePath;NSString *__strong lastErrorDomain;NSInteger lastErrorCode=0;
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
    if(profileEvent)gum_interceptor_detach(gum,profileEvent);
    gum_interceptor_end_transaction(gum);registrationHook=profileHook=nameHook=false;
  }
};
StartupRuntime *installed=nullptr;
struct Depth {StartupRuntime *r;Depth(StartupRuntime *p):r(p){++r->depth;}~Depth(){--r->depth;}};
StartupRuntime *current(){auto ctx=gum_interceptor_get_current_invocation();return ctx?static_cast<StartupRuntime *>(gum_invocation_context_get_replacement_data(ctx)):nullptr;}
void beforeProfileScene(GumInvocationContext *context,gpointer data){
  auto r=static_cast<StartupRuntime *>(data);
  if(!NSThread.isMainThread||!r->active)return;
  Depth depth(r);
  saomd::StartupProfileActivation::originalProfileEvent(r->image,gum_invocation_context_get_nth_argument(context,0),
    reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(context)),
    reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_nth_argument(context,3))!=0);
}
void checkpoint(StartupRuntime *r){
  if(!r||!r->active||!r->ownedBinding||r->pending||r->depth.load()||!NSThread.isMainThread)return;
  if(SAOSaveLiveProfileCheckpoint(r->image,r->ownedBinding,[r->client existingPublicOwner:nil],r->enrollment))++r->checkpointWrites;
  else {++r->checkpointFailures;auto journal=[[SAOProfileResumeCheckpoint alloc]initWithURL:SAOProfileStateURL(@"owned-profile-resume-v1.json")];
    [journal invalidateOwner:[r->client existingPublicOwner:nil] enrollment:r->enrollment error:nil];}
}
void afterProfileScene(GumInvocationContext *,gpointer data){checkpoint(static_cast<StartupRuntime *>(data));}
void registration(void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,RegisterReply callback){
  auto r=current();Depth depth(r);
  if(!r->context(driver,uid)){r->originalRegister(driver,prefix,key,uid,std::move(callback));return;}
  auto generation=++r->generation;++r->pending;
  bool started=sao_register_original_fresh_player(r->client,r->ledger,&callback,r->image,
    ^BOOL{return r->context(driver,uid)&&r->generation==generation;},^(NSDictionary *reply,NSError *error){
      if(error)++r->failures;else ++r->registrationReplies;--r->pending;
    });
  if(!started){--r->pending;++r->failures;callback(false,std::string(),-1);}
}
void profile(void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,saomd::StartupUserAllReply callback){
  auto r=current();Depth depth(r);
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
  // The empty fresh-profile service also covers offline startup paths that
  // skip the registration driver. It captures this callback first, then saves
  // the enrollment/credential and completes registration before profile HTTP.
  auto generation=++r->generation;++r->pending;
  bool started=sao_request_original_startup_profile(r->client,r->ledger,&callback,r->image,driver,&prefix,&key,uid,r->originalProfile,
    ^BOOL{return r->context(driver,uid)&&r->generation==generation;},
    ^BOOL(std::uint64_t wire){return wire>=100000000&&wire<=INT32_MAX&&r->context(driver,wire)&&r->generation==generation;},^BOOL(NSDictionary *reply){
      NSDictionary *boundOwner=[r->client existingPublicOwner:nil];
      auto wire=SAOMultiplayerWireUserID(reply[@"identity"],boundOwner);
      if(r->generation!=generation||![reply[@"scope"]isEqual:@"native-owned-startup-activation"]||
         ![reply[@"native_ownership_bound"]boolValue]||![reply[@"numeric_uid_bound"]boolValue]||
         !wire||!r->context(driver,wire))return NO;
      // The private identity is revalidated against the actual adopted API.
      // Never keep the old alias1 in Photon readiness after owned hydration.
      NSDictionary *previous=r->ownedBinding;r->ownedBinding=[reply copy];
      if(r->photon){
        if(!sao_refresh_photon_runtime_profile(r->photon,reply[@"owned_profile"],reply[@"native_mapping"])){
          r->ownedBinding=previous;++r->failures;return NO;
        }
      }else r->photon=sao_install_photon_runtime(r->gum,r->image,r->client,r->ledger,reply[@"identity"],reply[@"owned_profile"],reply[@"native_mapping"],
        ^BOOL{return r->context(driver,wire)&&r->ownedBinding!=nil&&
          SAOMultiplayerWireUserID(r->ownedBinding[@"identity"],[r->client existingPublicOwner:nil])==wire;});
      if(!r->photon){r->ownedBinding=previous;++r->failures;return NO;}
      return YES;
    },^(NSDictionary *reply,NSError *error){
      if(error){++r->failures;r->lastErrorDomain=error.domain;r->lastErrorCode=error.code;}else{
        r->lastErrorDomain=nil;r->lastErrorCode=0;r->lastProfilePath=reply[@"profile_load_path"]?:@"first-owned-import";
        ++r->profileReplies;
        // Activation already ran before the original scene notification.
      }--r->pending;
    });
  if(!started){--r->pending;++r->failures;saomd::StartupUserAllView empty;callback(empty,false,std::string());}
}
void name(void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,const saomd::NativeValueMap &body,NameReply callback){
  auto r=current();Depth depth(r);
  NSDictionary *state=[r->ledger freshRegistrationState];
  if(!r->context(driver,uid)||![state[@"phase"]isEqual:@"ACCOUNT_BOUND"]){r->originalName(driver,prefix,key,uid,body,std::move(callback));return;}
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
  if(!ok){
    if(r->registrationHook)gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+0x1d6490));
    if(r->profileHook)gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+0x1d6780));
    if(r->nameHook)gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+0x1d7274));
    if(r->profileEvent)gum_interceptor_detach(r->gum,r->profileEvent);
  }
  gum_interceptor_end_transaction(r->gum);
  if(!ok){if(r->profileEvent)g_object_unref(r->profileEvent);delete r;return nullptr;}g_object_ref(r->gum);r->active=true;installed=r;
  r->checkpointTimer=[NSTimer scheduledTimerWithTimeInterval:5 repeats:YES block:^(NSTimer *){checkpoint(r);}];
  r->backgroundObserver=[NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *){checkpoint(r);}];
  return r;
}
extern "C" BOOL sao_uninstall_startup_runtime(void *runtime){
  auto r=static_cast<StartupRuntime *>(runtime);if(!r||r!=installed||!NSThread.isMainThread||r->pending||r->depth.load())return NO;
  if(r->photon){if(!sao_uninstall_photon_runtime(r->photon))return NO;r->photon=nullptr;}
  [r->checkpointTimer invalidate];r->checkpointTimer=nil;if(r->backgroundObserver)[NSNotificationCenter.defaultCenter removeObserver:r->backgroundObserver];r->backgroundObserver=nil;
  r->revoke();if(!gum_interceptor_flush(r->gum))return NO;installed=nullptr;if(r->profileEvent)g_object_unref(r->profileEvent);g_object_unref(r->gum);delete r;return YES;
}
extern "C" NSDictionary *sao_startup_runtime_status(void *runtime){
  auto r=static_cast<StartupRuntime *>(runtime);if(!r||r!=installed||!NSThread.isMainThread)return nil;
  return @{@"hooks_installed":@(r->active),@"registration_replies":@(r->registrationReplies),@"user_info_replies":@(r->profileReplies),
    @"profile_load_path":r->lastProfilePath?:@"not-completed",@"profile_error_domain":r->lastErrorDomain?:@"",@"profile_error_code":@(r->lastErrorCode),@"retired_alias_requests":@(r->aliasRequests),@"checkpoint_writes":@(r->checkpointWrites),@"checkpoint_failures":@(r->checkpointFailures),@"name_replies":@(r->nameReplies),@"pending":@(r->pending),@"failures":@(r->failures),@"native_ownership_bound":@(r->ownedBinding!=nil),@"numeric_uid_bound":@(r->ownedBinding!=nil),
    @"photon_runtime_active":@(r->photon!=nullptr),@"photon":r->photon?(sao_photon_runtime_status(r->photon)?:@{}):@{}};
}
