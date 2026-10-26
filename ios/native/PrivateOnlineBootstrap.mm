#include "PrivateOnlineBootstrap.h"
#include "PrivateOnlineImage.hpp"
#include "StartupRuntime.h"
#import "../backend/SAOPrivateOnlineBootstrap.h"
namespace {
NSDictionary *__strong status;
SAOBackendClient *__strong client;
SAOStartupLedger *__strong ledger;
void *runtime=nullptr;
bool attempted=false;
bool contents(NSURL *directory,NSSet *ignored,bool &valid){
 NSError *error=nil;NSArray *names=[NSFileManager.defaultManager contentsOfDirectoryAtPath:directory.path error:&error];
 if(!names){if([error.domain isEqual:NSCocoaErrorDomain]&&(error.code==NSFileNoSuchFileError||error.code==NSFileReadNoSuchFileError))return false;valid=false;return true;}
 for(NSString *name in names)if(![ignored containsObject:name])return true;return false;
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
   NSDictionary *preferences=[NSUserDefaults.standardUserDefaults persistentDomainForName:bundle]?:@{};
   bool readable=true;
   bool files=contents(documents,[NSSet setWithObject:@"SAOMD-iOS-Diagnostics.json"],readable);
   files=contents(support,[NSSet setWithObject:@"SAOMDOnline"],readable)||files;
   files=contents([support URLByAppendingPathComponent:@"SAOMDOnline" isDirectory:YES],[NSSet setWithObject:@"startup-ledger-v1.json"],readable)||files;
   files=contents(cache,[NSSet set],readable)||files;
   NSDictionary *facts=@{@"before_startup":@YES,@"game_data_exists":@(files||preferences.count!=0||!readable),
    @"formation_exists":@(preferences[@"OfflinePartyId"]!=nil)};
   auto vault=[[SAOKeychainVault alloc]initWithService:[SAOPrivateOnlineNamespace(bundle) stringByAppendingString:@".registered-owner-v1"]];
   status=SAOBootstrapPrivateOnline(config,bundle,grafts,YES,vault,[support URLByAppendingPathComponent:@"SAOMDOnline" isDirectory:YES],facts,nil,
    ^BOOL(SAOBackendClient *candidate,SAOStartupLedger *candidateLedger){
     runtime=sao_install_startup_runtime(interceptor,image,candidate,candidateLedger);
     if(!runtime)return NO;client=candidate;ledger=candidateLedger;return YES;
    });
  }catch(...){status=@{@"reason":@"bootstrap-exception",@"startup_hooks_active":@NO};}}
  @catch(NSException *exception){status=@{@"reason":@"bootstrap-exception",@"startup_hooks_active":@NO};}
 }
}
extern "C" NSDictionary *sao_private_online_bootstrap_status(void){
 if(!NSThread.isMainThread)return @{};
 NSMutableDictionary *result=[(status?:@{@"reason":@"not-attempted",@"startup_hooks_active":@NO})mutableCopy];
 if(runtime)result[@"runtime"]=sao_startup_runtime_status(runtime)?:@{};
 return result;
}
