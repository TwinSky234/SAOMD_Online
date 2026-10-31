#include "ExternalAssetRuntime.h"
#import "../backend/SAOExternalAssets.h"
#import "../backend/SAOScoutArt.h"
#include "frida-gum.h"
#include "PrivateOnlineImage.hpp"
#include <string>
namespace {
SAOExternalAssets *__strong assets;GumInvocationListener *listener;int attached=-999;bool enabled=false;
BOOL scoutReady=NO,scoutPreparing=NO;NSMutableArray *__strong scoutWaiters;
constexpr auto manifestSHA="c901e381b815b93f37b60a19f26a8ef5798c23bcd5676a33b3679d8571b8b4ea";
struct Invocation{std::string *replacement;};
void enter(GumInvocationContext *ctx,gpointer){
 auto call=static_cast<Invocation *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(Invocation)));call->replacement=nullptr;
 if(!assets)return;
 @autoreleasepool{@try{try{
  auto name=static_cast<const std::string *>(gum_invocation_context_get_nth_argument(ctx,1));
  if(!name||name->empty()||name->size()>4096||name->find('\0')!=std::string::npos)return;
  NSString *logical=[[NSString alloc]initWithBytes:name->data()length:name->size()encoding:NSUTF8StringEncoding];
  NSString *path=SAOScoutArtOriginalPath(logical)?:[assets pathForName:logical];if(!path)return;NSData *utf8=[path dataUsingEncoding:NSUTF8StringEncoding];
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
extern "C" NSDictionary *sao_external_assets_status(void){return @{@"enabled":@(enabled),@"attach":@(attached),@"cache":assets?[assets status]:@{@"ready":@NO}};}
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
