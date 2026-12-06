#include "PrivateOnlineBootstrap.h"
#include "PrivateOnlineImage.hpp"
#include "StartupRuntime.h"
#include "PhotonPrelude.hpp"
#include "PvpRuntime.h"
#include "AccountMenuRuntime.h"
#include "DeviceTransfer.h"
#include "frida-gum.h"
#import "../backend/SAOPrivateOnlineBootstrap.h"
#import "../backend/SAOFreshEnrollment.h"
#import "../backend/SAOStartupSaveInspection.h"
namespace {
NSDictionary *__strong status;
SAOBackendClient *__strong client;
SAOStartupLedger *__strong ledger;
void *runtime=nullptr;
bool attempted=false;
NSDictionary *__strong inspection;
void (*originalEventDispatch)(const void *,const char *)=nullptr;
void (*originalSimpleEventDispatch)(const char *)=nullptr;
uintptr_t eventImage=0;
void eventDispatch(const void *event,const char *channel){
 auto invocation=gum_interceptor_get_current_invocation();
 auto address=reinterpret_cast<uintptr_t>(gum_invocation_context_get_return_address(invocation));
 if(SAOHandleDeviceTransferEvent(channel)||SAOHandleAccountMenuEvent(address-eventImage))return;
 originalEventDispatch(event,channel);
}
void simpleEventDispatch(const char *channel){
 if(!SAOHandleDeviceTransferEvent(channel))originalSimpleEventDispatch(channel);
}
}
extern "C" void sao_bootstrap_private_online(void *interceptor,uintptr_t image,NSArray *grafts){
 @autoreleasepool {
  if(attempted)return;attempted=true;
  @try{try{
   NSString *bundle=NSBundle.mainBundle.bundleIdentifier?:@"";
   NSDictionary *config=SAOPrivateOnlineConfiguration(NSBundle.mainBundle.infoDictionary,bundle);
   NSString *policy=SAOPrivateOnlinePolicy(config,bundle,grafts,NSThread.isMainThread,YES);
   if(![policy isEqual:@"ready"]){status=@{@"reason":policy,@"startup_hooks_active":@NO};return;}
   if(!interceptor||!saomd::privateOnlineImageMatches(image)){
    status=@{@"reason":@"wrong-native-image",@"startup_hooks_active":@NO};return;
   }
   NSFileManager *fm=NSFileManager.defaultManager;
   NSURL *support=[fm URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject.URLByResolvingSymlinksInPath;
   NSURL *documents=[fm URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject.URLByResolvingSymlinksInPath;
   NSURL *cache=[fm URLsForDirectory:NSCachesDirectory inDomains:NSUserDomainMask].firstObject.URLByResolvingSymlinksInPath;
   if(!support||!documents||!cache){status=@{@"reason":@"unavailable-directories",@"startup_hooks_active":@NO};return;}
   NSString *namespaceName=SAOPrivateOnlineNamespace(bundle);
   NSString *service=[namespaceName stringByAppendingString:@".registered-owner-v1"];
   auto vault=[[SAOKeychainVault alloc]initWithService:service];
   NSURL *stateDirectory=[support URLByAppendingPathComponent:@"SAOMDOnline" isDirectory:YES];
   NSDictionary *preferences=[NSUserDefaults.standardUserDefaults persistentDomainForName:bundle]?:@{};
   NSMutableDictionary *facts=[SAOInspectStartupSave(documents,support,cache,preferences,bundle) mutableCopy];
   inspection=facts[@"save_inspection"];[facts removeObjectForKey:@"save_inspection"];
   facts[@"before_startup"]=@YES;
   NSDictionary *reset=NSBundle.mainBundle.infoDictionary[@"SAOMDExplicitAccountReset"];BOOL resetApplied=NO;
   NSError *stateError=nil;
   auto initialLedger=[[SAOStartupLedger alloc]initWithURL:[stateDirectory URLByAppendingPathComponent:@"startup-ledger-v1.json"] error:&stateError];
   if(!initialLedger||stateError){status=@{@"reason":@"invalid-enrollment-ledger",@"startup_hooks_active":@NO};return;}
   NSDictionary *initial=[initialLedger freshRegistrationState];
   NSURL *pending=[stateDirectory URLByAppendingPathComponent:@"device-transfer-pending-v1.json"];
   if(!reset&&!initial&&![facts[@"game_data_exists"]boolValue]&&![facts[@"formation_exists"]boolValue]&&![fm fileExistsAtPath:pending.path]){
    NSDictionary *previous=[vault load:&stateError];
    if(stateError){status=@{@"reason":@"credential-unavailable",@"startup_hooks_active":@NO};return;}
    if(previous){
     // The app container was recreated, while iOS kept the previous link.
     // Keep that credential in its original vault and use a new one here.
     if(![initialLedger observeReinstallation:&stateError]){
      status=@{@"reason":@"reinstallation-state-unavailable",@"startup_hooks_active":@NO};return;
     }
     initial=[initialLedger freshRegistrationState];
    }
   }
   if([initial[@"installation_vault"]boolValue]){
    service=[service stringByAppendingFormat:@".%@",initial[@"enrollment"]];
    vault=[[SAOKeychainVault alloc]initWithService:service];
   }
   if(!SAORecoverDeviceTransfer(vault,namespaceName)){
    status=@{@"reason":@"transfer-recovery-pending",@"startup_hooks_active":@NO};return;
   }
   if(reset){
    NSError *error=nil;NSDictionary *record=[vault load:&error];
    if(![reset isKindOfClass:NSDictionary.class]||reset.count!=2||error){status=@{@"reason":@"invalid-explicit-reset",@"startup_hooks_active":@NO};return;}
    if([record[@"player_id"]isEqual:reset[@"owner"]]){
     // Preferences can remain cached by cfprefsd after the USB backup moves
     // their plist. First prove all native files are empty, then clear only
     // this exact authorized owner's app domain through the official API.
     NSDictionary *emptyPreferencesFacts=SAOInspectStartupSave(documents,support,cache,@{},bundle);
     if([emptyPreferencesFacts[@"game_data_exists"]boolValue]||!SAOAccountResetMatches(record,reset[@"owner"],reset[@"fingerprint"])){
       status=@{@"reason":@"explicit-reset-not-ready",@"startup_hooks_active":@NO};return;
     }
     [NSUserDefaults.standardUserDefaults removePersistentDomainForName:bundle];[NSUserDefaults.standardUserDefaults synchronize];
     if([[NSUserDefaults.standardUserDefaults persistentDomainForName:bundle]count]||
       ![vault archiveAndForgetOwner:reset[@"owner"] fingerprint:reset[@"fingerprint"] error:&error]){
       status=@{@"reason":@"explicit-reset-not-ready",@"startup_hooks_active":@NO};return;
     }
     facts=[emptyPreferencesFacts mutableCopy];inspection=facts[@"save_inspection"];[facts removeObjectForKey:@"save_inspection"];facts[@"before_startup"]=@YES;
     resetApplied=YES;
    }
   }
   status=SAOBootstrapPrivateOnline(config,bundle,grafts,YES,vault,stateDirectory,facts,nil,
    ^BOOL(SAOBackendClient *candidate,SAOStartupLedger *candidateLedger){
     sao_install_photon_prelude(interceptor,image);
     runtime=sao_install_startup_runtime(interceptor,image,candidate,candidateLedger);
     if(!runtime)return NO;client=candidate;ledger=candidateLedger;
     sao_bind_pvp_backend(client);
     auto gum=static_cast<GumInterceptor *>(interceptor);
     auto site=reinterpret_cast<void *>(image+0xd2d8);
     GumReplaceOptions options{};gpointer original=nullptr;
     gum_interceptor_begin_transaction(gum);
     if(gum_interceptor_replace(gum,site,reinterpret_cast<void *>(eventDispatch),&original,&options)==GUM_REPLACE_OK){
      if(original){
       originalEventDispatch=reinterpret_cast<decltype(originalEventDispatch)>(original);eventImage=image;
      }else gum_interceptor_revert(gum,site);
     }
     original=nullptr;
     auto simpleSite=reinterpret_cast<void *>(image+0xd3f8);
     if(gum_interceptor_replace(gum,simpleSite,reinterpret_cast<void *>(simpleEventDispatch),&original,&options)==GUM_REPLACE_OK){
      if(original){
       originalSimpleEventDispatch=reinterpret_cast<decltype(originalSimpleEventDispatch)>(original);
       SAOConfigureDeviceTransfer(client,ledger,vault,namespaceName,image,gum);
      }else gum_interceptor_revert(gum,simpleSite);
     }
     gum_interceptor_end_transaction(gum);
     return YES;
    });
   if(resetApplied){NSMutableDictionary *result=[status mutableCopy];result[@"explicit_reset_applied"]=@YES;result[@"old_credential_archived_in_keychain"]=@YES;status=result;}
  }catch(...){status=@{@"reason":@"bootstrap-exception",@"startup_hooks_active":@NO};}}
  @catch(NSException *exception){status=@{@"reason":@"bootstrap-exception",@"startup_hooks_active":@NO};}
 }
}
extern "C" NSDictionary *sao_private_online_bootstrap_status(void){
 if(!NSThread.isMainThread)return @{};
 NSMutableDictionary *result=[(status?:@{@"reason":@"not-attempted",@"startup_hooks_active":@NO})mutableCopy];
 if(inspection)result[@"save_inspection"]=inspection;
 if(runtime)result[@"runtime"]=sao_startup_runtime_status(runtime)?:@{};
 return result;
}
