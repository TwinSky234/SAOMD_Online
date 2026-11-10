#include "ExternalAssetRuntime.h"
#include "DiamondShopProducts.hpp"
#include "MedalScoutData.hpp"
#import "../backend/SAOExternalAssets.h"
#import "../backend/SAOScoutArt.h"
#import "../backend/SAOStartupFileMap.h"
#include "frida-gum.h"
#include "PrivateOnlineImage.hpp"
#include "DownloadScreenService.hpp"
#include "ScoutRoster.hpp"
#include "PvpRuntime.h"
#include <string>
namespace {
SAOExternalAssets *__strong assets;GumInvocationListener *listener;int attached=-999;bool enabled=false;
BOOL scoutReady=NO,scoutPreparing=NO;NSMutableArray *__strong scoutWaiters;
SAOStartupFileMap *__strong startupFiles;
NSDictionary *__strong startupResourceStatus;
SAOStartupLedger *__strong downloadLedger;NSString *__strong downloadOwner,*downloadEnrollment;
GumInvocationListener *downloadEnterListener=nullptr,*downloadExitListener=nullptr;
void *downloadScreen=nullptr;std::uintptr_t downloadImage=0;std::uint64_t downloadToken=0;
int downloadEnterAttach=-999,downloadExitAttach=-999;unsigned downloadEntries=0,downloadExits=0,downloadUpdates=0;
NSDictionary *__strong downloadProgress;
std::uint64_t startupTransfer=0;
NSString *__strong touchGuideState;unsigned touchGuideLoads=0;
bool freshDownloadOwner(){
 if(!NSThread.isMainThread||!downloadScreen||!downloadLedger||!downloadOwner)return false;
 NSDictionary *state=[downloadLedger snapshotForOwner:downloadOwner];
 return [state[@"original_flow_revision"]isEqual:@1]&&[state[@"enrollment"]isEqual:downloadEnrollment]&&[state[@"phase"]isEqual:@"ACCOUNT_BOUND"];
}
struct DownloadInvocation{void *layer;};
void downloadEntering(GumInvocationContext *ctx,gpointer){
 auto invocation=static_cast<DownloadInvocation *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(DownloadInvocation)));
 invocation->layer=freshDownloadOwner()?gum_invocation_context_get_nth_argument(ctx,0):nullptr;
}
void downloadEntered(GumInvocationContext *ctx,gpointer){
 auto invocation=static_cast<DownloadInvocation *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(DownloadInvocation)));
 if(!invocation->layer||!freshDownloadOwner())return;
 std::uintptr_t table=0;std::memcpy(&table,invocation->layer,sizeof(table));if(table!=downloadImage+0x10b4f30)return;
 downloadToken=sao_download_screen_entered(downloadScreen,invocation->layer);
 if(downloadToken){++downloadEntries;if(downloadProgress&&sao_download_screen_progress(downloadScreen,downloadToken,downloadProgress))++downloadUpdates;}
}
void downloadLeaving(GumInvocationContext *ctx,gpointer){
 if(!NSThread.isMainThread||!downloadScreen)return;
 if(sao_download_screen_leaving(downloadScreen,gum_invocation_context_get_nth_argument(ctx,0))){downloadToken=0;++downloadExits;}
}
constexpr auto manifestSHA="c901e381b815b93f37b60a19f26a8ef5798c23bcd5676a33b3679d8571b8b4ea";
NSString *nativeDiamondArtPath(NSString *logical) {
 if(![logical hasPrefix:@"images/diamond_shop/"])return nil;
 NSString *file=logical.lastPathComponent;
 for(const auto &offer:saomd::diamondShopOffers){
  BOOL list=[file isEqualToString:[NSString stringWithUTF8String:offer.art]]&&
   [logical isEqualToString:[@"images/diamond_shop/list_ver_1_16/" stringByAppendingString:file]];
  BOOL banner=offer.banner&&[file isEqualToString:[NSString stringWithUTF8String:offer.banner]]&&
   [logical isEqualToString:[@"images/diamond_shop/package_banner/" stringByAppendingString:file]];
  if(list||banner){
   NSString *path=[NSBundle.mainBundle.resourceURL URLByAppendingPathComponent:logical].path;
   return [NSFileManager.defaultManager isReadableFileAtPath:path]?path:nil;
  }
 }
 return nil;
}
// The released PvP layouts still reference these two authoring textures.
NSString *pvpLayoutFallback(NSString *logical) {
 if([logical hasPrefix:@"en/"])logical=[logical substringFromIndex:3];
 if(![logical isEqualToString:@"test/test_pvp_banner.png"]&&
    ![logical isEqualToString:@"test/test_pvp_bg.png"])return nil;
 NSURL *bundle=NSBundle.mainBundle.resourceURL;
 for(NSString *name in @[[@"en/" stringByAppendingString:logical],logical]){
  if([NSFileManager.defaultManager isReadableFileAtPath:[bundle URLByAppendingPathComponent:name].path])return nil;
 }
 // Use the original solid pixel as a neutral texture while the event assigns
 // its own art. Resolve it through the same hash-checked archive as other art.
 return [assets pathForName:@"images/background/8014/black.png"];
}

struct Invocation{std::string *replacement;};
void enter(GumInvocationContext *ctx,gpointer){
 auto call=static_cast<Invocation *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(Invocation)));call->replacement=nullptr;
 // Startup UI and Scout artwork have their own pinned maps. A newly installed
 // device has no completed archive cache yet; that must not disable the very
 // resolver needed to load its downloaded NameEntry/DownloadLayer resources.
 // Missing/corrupt archive entries still return no replacement below.
 @autoreleasepool{@try{try{
  auto name=static_cast<const std::string *>(gum_invocation_context_get_nth_argument(ctx,1));
  if(!name||name->empty()||name->size()>4096||name->find('\0')!=std::string::npos)return;
  NSString *logical=[[NSString alloc]initWithBytes:name->data()length:name->size()encoding:NSUTF8StringEncoding];
  NSString *medal=[logical hasPrefix:@"images/lottery/medal/"]||[logical hasPrefix:@"en/images/lottery/medal/"]?
   SAOMedalArtwork(logical.lastPathComponent):nil;
  NSString *path=[startupFiles pathForOriginalName:logical]?:SAOScoutArtOriginalPath(logical)?:nativeDiamondArtPath(logical)?:medal?:[assets pathForName:logical]?:pvpLayoutFallback(logical);if(!path)return;NSData *utf8=[path dataUsingEncoding:NSUTF8StringEncoding];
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
 if(!interceptor||!saomd::privateOnlineImageMatches(image))return;
 if(listener)return; // Keep the retained resolver and download observers once.
 listener=gum_make_call_listener(enter,leave,nullptr,nullptr);attached=gum_interceptor_attach(static_cast<GumInterceptor *>(interceptor),reinterpret_cast<void *>(image+0xa05e24),listener,nullptr);
 if(attached!=GUM_ATTACH_OK){g_object_unref(listener);listener=nullptr;assets=nil;}
 if(attached==GUM_ATTACH_OK){
   sao_install_pvp_runtime(interceptor,image);
   downloadImage=image;downloadScreen=sao_create_download_screen(image);
   downloadEnterListener=gum_make_call_listener(downloadEntering,downloadEntered,nullptr,nullptr);
   downloadExitListener=gum_make_call_listener(downloadLeaving,nullptr,nullptr,nullptr);
   auto gum=static_cast<GumInterceptor *>(interceptor);gum_interceptor_begin_transaction(gum);
   if(downloadScreen&&downloadEnterListener&&downloadExitListener){
     downloadEnterAttach=gum_interceptor_attach(gum,reinterpret_cast<void *>(image+0x8644c),downloadEnterListener,nullptr);
     downloadExitAttach=gum_interceptor_attach(gum,reinterpret_cast<void *>(image+0x86c20),downloadExitListener,nullptr);
   }
   if(downloadEnterAttach!=GUM_ATTACH_OK||downloadExitAttach!=GUM_ATTACH_OK){
     if(downloadEnterListener)gum_interceptor_detach(gum,downloadEnterListener);
     if(downloadExitListener)gum_interceptor_detach(gum,downloadExitListener);
     if(downloadScreen)sao_destroy_download_screen(downloadScreen);downloadScreen=nullptr;
     if(downloadEnterListener)g_object_unref(downloadEnterListener);downloadEnterListener=nullptr;
     if(downloadExitListener)g_object_unref(downloadExitListener);downloadExitListener=nullptr;
   }
   gum_interceptor_end_transaction(gum);
 }
}}
extern "C" BOOL sao_original_pvp_selection_resources_ready(void){
 if(!NSThread.isMainThread||attached!=GUM_ATTACH_OK||!assets)return NO;
 for(NSString *name in @[@"ui/quest/quest_multi_select_s.csb",@"ui/quest/quest_s.plist",
                         @"ui/quest/quest_s.png",@"ui/common_atlas_s/common_atlas_s.plist",
                         @"ui/common_atlas_s/common_atlas_s.png"]){
  if(![assets pathForName:name])return NO;
 }
 return YES;
}
extern "C" BOOL sao_original_pvp_top_resources_ready(void){
 if(!NSThread.isMainThread||attached!=GUM_ATTACH_OK||!assets)return NO;
 for(NSString *name in @[@"ui/quest/quest_pvp_top.csb",@"ui/quest/quest_s.plist",
                         @"ui/quest/quest_s.png",@"ui/common_atlas_s/common_atlas_s.plist",
                         @"ui/common_atlas_s/common_atlas_s.png",@"images/background/8014/black.png"]){
  if(![assets pathForName:name])return NO;
 }
 return YES;
}
extern "C" BOOL sao_original_pvp_matching_resources_ready(void){
 if(!NSThread.isMainThread||attached!=GUM_ATTACH_OK||!assets)return NO;
 for(NSString *name in @[@"ui/quest/quest_pvp_matching.csb",@"ui/quest/quest_pvp_party_widget.csb",
                         @"ui/quest/quest_pvp.plist",@"ui/quest/quest_pvp.png",
                         @"ss/ui/ui_pvp_matching_monitor_noise/ui_pvp_matching_monitor_noise.ssbp",
                         @"ss/ui/ui_pvp_matching_monitor_noise/ui_pvp_matching_monitor_noise.png"]){
  if(![assets pathForName:name])return NO;
 }
 return YES;
}
extern "C" NSString *sao_original_event_banner_path(NSString *logical){
 if(!NSThread.isMainThread||![logical hasPrefix:@"images/event/"]||
    [logical rangeOfString:@"^images/event/([A-Za-z0-9_ -]+/)*[A-Za-z0-9_ -]+[.]png$" options:NSRegularExpressionSearch].location==NSNotFound)return nil;
 return [assets pathForName:logical]?:[assets pathForName:[@"en/" stringByAppendingString:logical]];
}
extern "C" NSString *sao_original_startup_resource_path(NSString *logical){return NSThread.isMainThread?[startupFiles pathForOriginalName:logical]:nil;}
extern "C" BOOL sao_prepare_original_touch_guide(uintptr_t image){@try{try{
 if(!NSThread.isMainThread||!image||image!=downloadImage||attached!=GUM_ATTACH_OK||!assets)return NO;
 auto manager=reinterpret_cast<void *(*)()>(image+0xabe6ac)();if(!manager)return NO;
 const std::string key="touch_guide",tap="tap";
 auto lookup=reinterpret_cast<void *(*)(void *,const std::string &)>(image+0xabeba0);
 auto resource=lookup(manager,key);
 if(!resource){
  // pathForName checks the archive's exact size/hash and rejects symlinks.
  // Keep the SSBP and its relative atlas in the same verified directory.
  NSString *ssbp=[assets pathForName:@"en/ss/others/common/touch_guide_s/touch_guide.ssbp"];
  NSString *atlas=[assets pathForName:@"en/ss/others/common/touch_guide_s/touch_guide_atlas.png"];
  if(!ssbp||!atlas||![ssbp.stringByDeletingLastPathComponent isEqual:atlas.stringByDeletingLastPathComponent]){
   touchGuideState=@"verified-files-missing";return NO;
  }
  std::string file=ssbp.UTF8String,directory=ssbp.stringByDeletingLastPathComponent.UTF8String;
  // The pinned touch_guide is SSPB version2. abfd20 is the original legacy
  // loader used by queue6beb14; abf71c is the DIFFERENT modern-format loader.
  using AddLegacy=std::string(*)(void *,const std::string &,const std::string &,const std::string &);
  auto loaded=reinterpret_cast<AddLegacy>(image+0xabfd20)(manager,key,file,directory);
  if(loaded!=key||(resource=lookup(manager,key))==nullptr){touchGuideState=@"legacy-registration-failed";return NO;}
  ++touchGuideLoads;
 }
 auto animations=saomd::scoutRead<void *>(resource,0x30);if(!animations){touchGuideState=@"animation-cache-missing";return NO;}
 auto node=reinterpret_cast<void *(*)(void *,const std::string &)>(image+0xacbc08)(animations,tap);
 bool ready=node&&node!=static_cast<unsigned char *>(animations)+8&&saomd::scoutRead<void *>(node,0x38);
 touchGuideState=ready?@"registered-tap-available":@"tap-animation-missing";return ready;
 }catch(...){touchGuideState=@"native-registration-exception";return NO;}}@catch(NSException *e){touchGuideState=@"registration-exception";return NO;}}
extern "C" NSDictionary *sao_external_assets_status(void){return @{@"enabled":@(enabled),@"attach":@(attached),
 @"resolver_mode":attached==GUM_ATTACH_OK?(assets?@"archive-and-pinned-ui":@"pinned-ui-only"):@"unavailable",
 @"cache":assets?[assets status]:@{@"ready":@NO},@"startup_ui":startupResourceStatus?:@{@"state":@"not-requested"},
 @"touch_guide":@{@"state":touchGuideState?:@"not-requested",@"legacy_loads":@(touchGuideLoads)},
 @"pvp_requests":sao_pvp_runtime_status(),
 @"original_download_screen":@{@"entry_attach":@(downloadEnterAttach),@"exit_attach":@(downloadExitAttach),@"entries":@(downloadEntries),@"exits":@(downloadExits),@"progress_updates":@(downloadUpdates),@"active":@(downloadToken!=0)}};}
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
 auto transfer=++startupTransfer;
 // Only an independently new enrollment may drive the original download UI.
 // Older saves keep their existing startup behavior on a bridge update.
 if([initial[@"original_flow_revision"]isEqual:@1]){
   if(downloadScreen)sao_download_screen_entered(downloadScreen,nullptr);downloadToken=0;
   downloadLedger=ledger;downloadOwner=[owner copy];downloadEnrollment=enrollment;downloadProgress=nil;
   downloadToken=sao_download_screen_bind_registered(downloadScreen,downloadImage);if(downloadToken)++downloadEntries;
 }
 startupResourceStatus=@{@"state":@"preparing",@"complete_native_release":@NO};
 [resources prepareForFreshOwner:owner ledger:ledger ownerIsCurrent:current progress:^(NSDictionary *progress){
   if(transfer!=startupTransfer||!current())return;
   NSMutableDictionary *status=[progress mutableCopy];status[@"state"]=@"preparing";status[@"complete_native_release"]=@NO;startupResourceStatus=[status copy];
   if(freshDownloadOwner()&&[downloadOwner isEqual:owner]&&[downloadEnrollment isEqual:enrollment]){
     downloadProgress=[progress copy];
     if(sao_download_screen_progress(downloadScreen,downloadToken,progress))++downloadUpdates;
   }
 } completion:^(NSDictionary *result,NSError *failure){
   if(transfer!=startupTransfer){resources=nil;completion(NO,error());return;}
   SAOStartupFileMap *map=nil;
   if(!failure&&current()){
     // The empty-profile guard expires on successful import. The file map
     // instead follows this same owner/enrollment and survives native adoption.
     map=[[SAOStartupFileMap alloc]initWithResult:result bundleDirectory:bundle cacheDirectory:cache owner:owner ledger:ledger ownerIsCurrent:^BOOL{
       NSDictionary *state=[ledger snapshotForOwner:owner];
       return [state[@"enrollment"]isEqual:enrollment]&&[@[@"ACCOUNT_BOUND",@"COMPLETE"]containsObject:state[@"phase"]];
     }];
   }
 if(map){startupFiles=map;sao_prepare_original_touch_guide(downloadImage);}
   startupResourceStatus=@{@"state":map?@"verified":@"failed",@"complete_native_release":@NO,
     @"downloaded_files":result[@"downloaded_files"]?:@0,@"downloaded_bytes":result[@"downloaded_bytes"]?:@0};
   // Never replay a completed transfer when another DownloadLayer appears.
   downloadProgress=nil;
   resources=nil;completion(map!=nil,map?nil:(failure?:error()));
 }];
}
extern "C" BOOL sao_scout_resources_ready(void){return NSThread.isMainThread&&scoutReady;}
extern "C" BOOL sao_original_download_ui_resources_ready(void){
 if(!NSThread.isMainThread||attached!=GUM_ATTACH_OK)return NO;
 for(NSString *name in @[@"ui/download/download_s.csb",@"ui/download/download_bar_s.csb",@"ui/download/download_s.plist",
  @"ui/download/download_s.png",@"fonts/progress_bar_number.fnt",@"fonts/progress_bar_number.png",
  @"ui/common_atlas_s/common_atlas_s.plist",@"ui/common_atlas_s/common_atlas_s.png"])
  if(![startupFiles pathForOriginalName:name]&&![assets pathForName:name])return NO;
 return YES;
}
extern "C" void sao_prepare_scout_resources(void (^completion)(BOOL)){
 if(!NSThread.isMainThread||!completion)return;
 if(scoutReady||!assets){completion(scoutReady);return;}
 if(!scoutWaiters)scoutWaiters=[NSMutableArray array];[scoutWaiters addObject:[completion copy]];
 if(scoutPreparing)return;scoutPreparing=YES;
 // Check shared Scout UI/animation resources, not all41,905 quest/event files.
 // The resolver still validates each selected unit asset against its manifest
 // hash before native file loading. Nothing is downloaded or charged here.
 dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
  BOOL ready=[assets verifyScoutFiles];
  dispatch_async(dispatch_get_main_queue(),^{scoutReady=ready;scoutPreparing=NO;
   NSArray *waiters=[scoutWaiters copy];[scoutWaiters removeAllObjects];for(void (^done)(BOOL) in waiters)done(ready);
  });
 });
}
