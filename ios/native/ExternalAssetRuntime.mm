#include "ExternalAssetRuntime.h"
#import "../backend/SAOExternalAssets.h"
#import "../backend/SAOScoutArt.h"
#import "../backend/SAOStartupFileMap.h"
#include "frida-gum.h"
#include "PrivateOnlineImage.hpp"
#include <string>
namespace {
SAOExternalAssets *__strong assets;GumInvocationListener *listener;int attached=-999;bool enabled=false;
BOOL scoutReady=NO,scoutPreparing=NO;NSMutableArray *__strong scoutWaiters;
SAOStartupFileMap *__strong startupFiles;
NSDictionary *__strong startupResourceStatus;
constexpr auto manifestSHA="c901e381b815b93f37b60a19f26a8ef5798c23bcd5676a33b3679d8571b8b4ea";
struct Invocation{std::string *replacement;};
void enter(GumInvocationContext *ctx,gpointer){
 auto call=static_cast<Invocation *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(Invocation)));call->replacement=nullptr;
 if(!assets)return;
 @autoreleasepool{@try{try{
  auto name=static_cast<const std::string *>(gum_invocation_context_get_nth_argument(ctx,1));
  if(!name||name->empty()||name->size()>4096||name->find('\0')!=std::string::npos)return;
  NSString *logical=[[NSString alloc]initWithBytes:name->data()length:name->size()encoding:NSUTF8StringEncoding];
  NSString *path=[startupFiles pathForOriginalName:logical]?:SAOScoutArtOriginalPath(logical)?:[assets pathForName:logical];if(!path)return;NSData *utf8=[path dataUsingEncoding:NSUTF8StringEncoding];
  call->replacement=new std::string(static_cast<const char *>(utf8.bytes),utf8.length);
  gum_invocation_context_replace_nth_argument(ctx,1,call->replacement);
 }catch(...){}}@catch(NSException *e){}}
}
void leave(GumInvocationContext *ctx,gpointer){auto call=static_cast<Invocation *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(Invocation)));delete call->replacement;call->replacement=nullptr;}
}
extern "C" void sao_install_external_assets(void *interceptor,uintptr_t image){@autoreleasepool{
 enabled=[NSBundle.mainBundle.infoDictionary[@"SAOMDExternalResources"]boolValue];if(!enabled)return;
 NSURL *support=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
 NSData *manifest=[NSData dataWithContentsOfURL:[NSBundle.mainBundle.bundleURL URLByAppendingPathComponent:@"SAOMDAssetManifest.json"]];
 assets=[[SAOExternalAssets alloc]initWithManifest:manifest expectedSHA:[NSString stringWithUTF8String:manifestSHA]bundleRoot:NSBundle.mainBundle.bundleURL supportRoot:support];
 if(!assets||!interceptor||!saomd::privateOnlineImageMatches(image))return;
 listener=gum_make_call_listener(enter,leave,nullptr,nullptr);attached=gum_interceptor_attach(static_cast<GumInterceptor *>(interceptor),reinterpret_cast<void *>(image+0xa05e24),listener,nullptr);
 if(attached!=GUM_ATTACH_OK){g_object_unref(listener);listener=nullptr;assets=nil;}
}}
extern "C" NSDictionary *sao_external_assets_status(void){return @{@"enabled":@(enabled),@"attach":@(attached),@"cache":assets?[assets status]:@{@"ready":@NO},@"startup_ui":startupResourceStatus?:@{@"state":@"not-requested"}};}
extern "C" void sao_prepare_fresh_startup_ui(SAOStartupLedger *ledger,NSString *owner,
    BOOL (^current)(void),void (^completion)(BOOL,NSError *)){
 if(!completion)return;
 auto error=^{return [NSError errorWithDomain:@"org.saomd.startup-ui" code:1 userInfo:nil];};
 if(!NSThread.isMainThread||!ledger||!owner||!current||!current()||attached!=GUM_ATTACH_OK){completion(NO,error());return;}
 NSDictionary *initial=[ledger snapshotForOwner:owner];NSString *enrollment=[initial[@"enrollment"]copy];
 if(![initial[@"phase"]isEqual:@"ACCOUNT_BOUND"]||!enrollment){completion(NO,error());return;}
 NSURL *bundle=[NSBundle.mainBundle.bundleURL URLByAppendingPathComponent:@"en" isDirectory:YES];
 NSURL *support=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
 NSURL *cache=[support URLByAppendingPathComponent:@"SAOMDResources/original-startup-ui-v1" isDirectory:YES];
 if(!support){completion(NO,error());return;}
 // Keep the downloader alive until its final callback; the original profile
 // import remains captured by current/completion throughout this operation.
 __block SAOStartupResources *resources=[[SAOStartupResources alloc]initWithBundleDirectory:bundle cacheDirectory:cache sender:nil];
 if(!resources){completion(NO,error());return;}
 startupResourceStatus=@{@"state":@"preparing",@"complete_native_release":@NO};
 [resources prepareForFreshOwner:owner ledger:ledger ownerIsCurrent:current progress:^(NSDictionary *progress){
   NSMutableDictionary *status=[progress mutableCopy];status[@"state"]=@"preparing";status[@"complete_native_release"]=@NO;startupResourceStatus=[status copy];
 } completion:^(NSDictionary *result,NSError *failure){
   SAOStartupFileMap *map=nil;
   if(!failure&&current()){
     // The empty-profile guard expires on successful import. The file map
     // instead follows this same owner/enrollment and survives native adoption.
     map=[[SAOStartupFileMap alloc]initWithResult:result bundleDirectory:bundle cacheDirectory:cache owner:owner ledger:ledger ownerIsCurrent:^BOOL{
       NSDictionary *state=[ledger snapshotForOwner:owner];
       return [state[@"enrollment"]isEqual:enrollment]&&[@[@"ACCOUNT_BOUND",@"COMPLETE"]containsObject:state[@"phase"]];
     }];
   }
   if(map)startupFiles=map;
   startupResourceStatus=@{@"state":map?@"verified":@"failed",@"complete_native_release":@NO,
     @"downloaded_files":result[@"downloaded_files"]?:@0,@"downloaded_bytes":result[@"downloaded_bytes"]?:@0};
   resources=nil;completion(map!=nil,map?nil:(failure?:error()));
 }];
}
extern "C" BOOL sao_scout_resources_ready(void){return NSThread.isMainThread&&scoutReady;}
extern "C" void sao_prepare_scout_resources(void (^completion)(BOOL)){
 if(!NSThread.isMainThread||!completion)return;
 if(scoutReady||!assets){completion(scoutReady);return;}
 if(!scoutWaiters)scoutWaiters=[NSMutableArray array];[scoutWaiters addObject:[completion copy]];
 if(scoutPreparing)return;scoutPreparing=YES;
 // Existing archive only. Until the dependency graph is recovered, verify its
 // integrity off the rendering thread rather than guessing a pool's files.
 dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
  BOOL ready=[assets verifyAllFiles];
  dispatch_async(dispatch_get_main_queue(),^{scoutReady=ready;scoutPreparing=NO;
   NSArray *waiters=[scoutWaiters copy];[scoutWaiters removeAllObjects];for(void (^done)(BOOL) in waiters)done(ready);
  });
 });
}
