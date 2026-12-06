#include "ExternalAssetRuntime.h"
#include "FirstBootResourcePhase.hpp"
#include "NativeSectionResources.hpp"
#include "DiamondShopProducts.hpp"
#include "MedalScoutData.hpp"
#import "../backend/SAOExternalAssets.h"
#import "../backend/SAOScoutArt.h"
#import "../backend/SAOStartupFileMap.h"
#import "../backend/SAOFreshEnrollment.h"
#import "../backend/SAOResourceRelease.h"
#import <CommonCrypto/CommonDigest.h>
#import <UIKit/UIKit.h>
#include "frida-gum.h"
#include "PrivateOnlineImage.hpp"
#include "DownloadScreenService.hpp"
#include "ScoutRoster.hpp"
#include "PvpRuntime.h"
#include "StartupRuntime.h"
#include "TownSeason.hpp"
#include "NativeCallback.hpp"
#include <algorithm>
#include <atomic>
#include <functional>
#include <memory>
#include <string>
namespace {
SAOExternalAssets *__strong assets;GumInvocationListener *listener;int attached=-999;bool enabled=false;
SAOResourceRelease *__strong release;
NSData *__strong archiveInventory;
NSURL *__strong archiveSupport;
BOOL scoutReady=NO,scoutPreparing=NO;NSMutableArray *__strong scoutWaiters;
SAOStartupFileMap *__strong startupFiles;
NSString *__strong shadowyCastleStagePath;
NSString *__strong transferMenuPath;
std::atomic_bool shadowyCastleStageResolved{false};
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
constexpr NSUInteger starterTraceLimit=4096;
constexpr NSUInteger starterTraceFileLimit=12*1024*1024;
NSSet<NSString *> *__strong starterTracePins;
NSMutableOrderedSet<NSString *> *__strong starterTraceResolved,*starterTraceMissing;
NSString *__strong starterTraceBundlePrefix,*starterTraceCachePrefix;
SAOStartupLedger *__strong starterTraceLedger;
NSString *__strong starterTraceEnrollment,*starterTraceCoverage;
NSURL *__strong starterTraceURL;
bool starterTraceStopped=false,starterTraceTruncated=false,starterTraceDirty=false;
NSUInteger starterTraceSessions=1;

bool restoreStarterTraceRows(id value,NSSet<NSString *> *pins,NSMutableOrderedSet<NSString *> *result){
 if(![value isKindOfClass:NSArray.class]||[value count]>starterTraceLimit)return false;
 for(id path in value){
  if(![path isKindOfClass:NSString.class]||![pins containsObject:path]||[result containsObject:path])return false;
  [result addObject:path];
 }
 return true;
}

void beginStarterResourceTrace(SAOStartupLedger *ledger){
 if(!NSThread.isMainThread||starterTracePins||!ledger||attached!=GUM_ATTACH_OK||
    ![NSBundle.mainBundle.infoDictionary[@"SAOMDTraceStarterResources"]boolValue]||
    !archiveInventory.length||archiveInventory.length>16*1024*1024||!archiveSupport)return;
 NSDictionary *state=[ledger freshRegistrationState];
 NSString *enrollment=state[@"enrollment"];
 if(![[NSUUID alloc]initWithUUIDString:enrollment?:@""]||![state[@"original_flow_revision"]isEqual:@1]||
    [state[@"device_transfer"]boolValue])return;
 bool initiallyObserved=[state[@"phase"]isEqual:@"OBSERVED"];
 if(!initiallyObserved&&![state[@"phase"]isEqual:@"CREDENTIAL_WRITTEN"]&&
    ![state[@"phase"]isEqual:@"ACCOUNT_BOUND"]&&![state[@"phase"]isEqual:@"COMPLETE"])return;
 unsigned char hash[CC_SHA256_DIGEST_LENGTH];
 CC_SHA256(archiveInventory.bytes,(CC_LONG)archiveInventory.length,hash);
 NSMutableString *hex=[NSMutableString string];
 for(unsigned char byte:hash)[hex appendFormat:@"%02x",byte];
 if(![hex isEqual:@(manifestSHA)])return;
 NSDictionary *manifest=[NSJSONSerialization JSONObjectWithData:archiveInventory options:0 error:nil];
 NSMutableSet<NSString *> *paths=[NSMutableSet set];
 for(NSDictionary *row in manifest[@"files"])[paths addObject:row[@"path"]];
 auto resolved=[NSMutableOrderedSet<NSString *> orderedSet];
 auto missing=[NSMutableOrderedSet<NSString *> orderedSet];
 NSURL *trace=[archiveSupport.URLByResolvingSymlinksInPath URLByAppendingPathComponent:@"SAOMDResources/ios-v8-en-1/SAOMDStarterResourceTrace-v1.json"];
 starterTraceCoverage=initiallyObserved?@"initial-enrollment":@"resumed-partial";
 starterTraceStopped=[state[@"tutorial_ids"]containsObject:@3]||[state[@"phase"]isEqual:@"COMPLETE"];
 NSNumber *size=nil;
 if([trace getResourceValue:&size forKey:NSURLFileSizeKey error:nil]&&size.unsignedIntegerValue<=starterTraceFileLimit&&
    [trace.URLByResolvingSymlinksInPath.path isEqual:trace.URLByStandardizingPath.path]){
  NSData *bytes=[NSData dataWithContentsOfURL:trace];
  id saved=bytes.length?[NSJSONSerialization JSONObjectWithData:bytes options:0 error:nil]:nil;
  if([saved isKindOfClass:NSDictionary.class]&&[saved[@"schema"]isEqual:@1]&&
     [saved[@"manifest_sha256"]isEqual:@(manifestSHA)]&&[saved[@"enrollment"]isEqual:enrollment]&&
     [@[@"initial-enrollment",@"resumed-partial"]containsObject:saved[@"coverage"]?:NSNull.null]&&
     restoreStarterTraceRows(saved[@"resolved"],paths,resolved)&&restoreStarterTraceRows(saved[@"missing"],paths,missing)&&
     resolved.count+missing.count<=starterTraceLimit){
   starterTraceCoverage=saved[@"coverage"];
   starterTraceTruncated=[saved[@"truncated"]isEqual:@YES];
   id sessions=saved[@"sessions"];
   if([sessions isKindOfClass:NSNumber.class])starterTraceSessions=1+std::min([sessions unsignedIntegerValue],NSUInteger(10000));
  }else{[resolved removeAllObjects];[missing removeAllObjects];}
 }
 starterTraceBundlePrefix=[NSBundle.mainBundle.resourceURL.URLByResolvingSymlinksInPath.path stringByAppendingString:@"/"];
 starterTraceCachePrefix=[[archiveSupport URLByAppendingPathComponent:@"SAOMDResources/ios-v8-en-1"].URLByResolvingSymlinksInPath.path stringByAppendingString:@"/"];
 starterTraceLedger=ledger;
 starterTraceEnrollment=[enrollment copy];
 starterTraceURL=trace.URLByStandardizingPath;
 starterTraceResolved=resolved;
 starterTraceMissing=missing;
 starterTraceDirty=true;
 starterTracePins=[paths copy];
}

void traceStarterResource(NSString *logical,BOOL found){
 if(!starterTracePins||!logical.length)return;
 NSString *name=logical;
 if([name hasPrefix:starterTraceBundlePrefix])name=[name substringFromIndex:starterTraceBundlePrefix.length];
 else if([name hasPrefix:starterTraceCachePrefix])name=[name substringFromIndex:starterTraceCachePrefix.length];
 else if([name hasPrefix:@"/"])return;
 if(![name hasPrefix:@"en/"])name=[@"en/" stringByAppendingString:name];
 if(![starterTracePins containsObject:name])return;
 @synchronized(starterTracePins){
  if(starterTraceStopped)return;
  NSMutableOrderedSet<NSString *> *paths=found?starterTraceResolved:starterTraceMissing;
  if([paths containsObject:name])return;
  if(starterTraceResolved.count+starterTraceMissing.count>=starterTraceLimit){
   if(!starterTraceTruncated){starterTraceTruncated=true;starterTraceDirty=true;}
   return;
  }
  [paths addObject:name];
  starterTraceDirty=true;
 }
}

NSDictionary *starterResourceTraceStatus(){
 if(!starterTracePins||!NSThread.isMainThread)return @{@"state":@"disabled"};
 NSDictionary *state=[starterTraceLedger freshRegistrationState];
 if(![state[@"enrollment"]isEqual:starterTraceEnrollment]||[state[@"device_transfer"]boolValue]){
  @synchronized(starterTracePins){starterTraceStopped=true;}
  return @{@"state":@"disabled"};
 }
 NSDictionary *status;
 bool persist=false;
 @synchronized(starterTracePins){
  if(!starterTraceStopped&&([state[@"tutorial_ids"]containsObject:@3]||[state[@"phase"]isEqual:@"COMPLETE"])){
   starterTraceStopped=true;
   starterTraceDirty=true;
  }
  NSString *statusName=starterTraceStopped?([state[@"tutorial_ids"]containsObject:@3]?@"scout-cleared":@"enrollment-complete"):@"collecting";
  status=@{@"state":statusName,
           @"coverage":starterTraceCoverage,@"sessions":@(starterTraceSessions),@"truncated":@(starterTraceTruncated),
           @"resolved":starterTraceResolved.array,@"missing":starterTraceMissing.array};
  persist=starterTraceDirty;
  starterTraceDirty=false;
 }
 if(persist){
  NSMutableDictionary *saved=[status mutableCopy];
  saved[@"schema"]=@1;saved[@"manifest_sha256"]=@(manifestSHA);saved[@"enrollment"]=starterTraceEnrollment;
  NSData *bytes=[NSJSONSerialization dataWithJSONObject:saved options:0 error:nil];
  NSURL *folder=starterTraceURL.URLByDeletingLastPathComponent;
  BOOL safeFolder=[starterTraceURL.URLByResolvingSymlinksInPath.path isEqual:starterTraceURL.path]&&
    [NSFileManager.defaultManager createDirectoryAtURL:folder withIntermediateDirectories:YES attributes:nil error:nil];
  if(safeFolder)[folder.URLByDeletingLastPathComponent setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
  if(!bytes.length||bytes.length>starterTraceFileLimit||!safeFolder||
     ![bytes writeToURL:starterTraceURL options:NSDataWritingAtomic error:nil]){
   @synchronized(starterTracePins){starterTraceDirty=true;}
  }
 }
 return status;
}
using MovieEnd = void (*)(void *);
using MaintenanceCheck = void (*)(void *,const void *,const void *,const void *,const void *,bool,bool);
using PolicyResult = void (*)(void *, void *, const void *);
using RepairButton = void (*)(void *, void *, const int *);
using RepairUpdate = void (*)(void *, float);
MovieEnd originalMovieEnd=nullptr;
MaintenanceCheck originalMaintenanceCheck=nullptr;
PolicyResult originalPolicyResult=nullptr;
RepairButton originalRepairButton=nullptr;
RepairUpdate originalRepairUpdate=nullptr;
bool openingRepair=false;
void *managedRepairScene=nullptr;
using TownBackground = std::uint32_t (*)();
TownBackground originalTownBackground=nullptr;
std::uint32_t selectedTownBackground=0;
bool resourcesChecked=false, resourceGateBusy=false;
void *entryPolicyScene=nullptr;
std::uint64_t entryPolicyRequest=0;
NSString *__strong entryPolicyStatus;
bool startupResourcesReady=false;
bool tutorialStarterReady=false;
bool finishingScoutDownload=false;
SAOStartupLedger *__strong downloadPhaseLedger;
using saomd::ResourcePhase;

bool freshStarterEnrollment(NSDictionary *state){
 return [state[@"original_flow_revision"]isEqual:@1]&&![state[@"device_transfer"]boolValue]&&
  [@[@"OBSERVED",@"CREDENTIAL_WRITTEN",@"ACCOUNT_BOUND"]containsObject:state[@"phase"]?:@""];
}

ResourcePhase titleResourcePhase(){
 const bool mainReady=[release baseReady],repairing=[release repairPending];
 if(mainReady||repairing)return ResourcePhase::full;
 const bool verified=[release hasVerifiedStarterPlan]&&![NSBundle.mainBundle.infoDictionary[@"SAOMDSectionDownloads"]boolValue];
 auto state=verified?[downloadPhaseLedger freshRegistrationState]:nil;
 return saomd::linkStartResourcePhase(mainReady,repairing,verified,freshStarterEnrollment(state),
  [state[@"tutorial_ids"]containsObject:@3],sao_can_stage_first_install_resources());
}
bool linkStartResourcesReady=false;
void *introResourceGateScene=nullptr;
NSString *__strong resourceGateStatus;
NSString *__strong resourceProgressUIStatus;

SAOExternalAssets *openArchive(NSIndexSet *startupRows=nil){
 if([NSBundle.mainBundle.infoDictionary[@"SAOMDSectionDownloads"]boolValue]){
  auto manifest=[NSJSONSerialization JSONObjectWithData:archiveInventory options:0 error:nil];
  startupRows=[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(0,[manifest[@"files"]count])];
 }
 return [[SAOExternalAssets alloc]initWithManifest:archiveInventory expectedSHA:@(manifestSHA)
     bundleRoot:NSBundle.mainBundle.bundleURL supportRoot:archiveSupport installedStartupRows:startupRows];
}

SAOExternalAssets *currentArchive(){
 @synchronized(NSBundle.class){return assets;}
}

NSString *bundledResource(NSString *logical){
 if(!logical.length)return nil;
 NSURL *bundle=NSBundle.mainBundle.resourceURL;
 NSString *prefix=[bundle.path stringByAppendingString:@"/"];
 if([logical hasPrefix:prefix])logical=[logical substringFromIndex:prefix.length];
 else if([logical hasPrefix:@"/"])return nil;
 if(![logical hasPrefix:@"en/"])logical=[@"en/" stringByAppendingString:logical];
 if(![logical isEqual:logical.stringByStandardizingPath]||[logical.pathComponents containsObject:@".."])return nil;
 NSString *path=[bundle URLByAppendingPathComponent:logical].path;
 return [NSFileManager.defaultManager isReadableFileAtPath:path]?path:nil;
}

template<class T> T field(const void *object,std::size_t offset){
 T value{};if(object)std::memcpy(&value,static_cast<const unsigned char *>(object)+offset,sizeof(value));return value;
}

void *currentResourceScene(){
 auto director=reinterpret_cast<void *(*)()>(downloadImage+0x9ccc70)();
 return field<void *>(director,0x168);
}

bool prepareStartupMasters(){
 // The original game can create its singleton while the thin app is still
 // on the title screen. Publish the archive before retrying that native load.
 auto archive=currentArchive();
 if(![archive pathForName:@"data/bgm.bin"]||![archive pathForName:@"data/asset_hash.bin"])return false;
 auto getMaster=reinterpret_cast<void *(*)()>(downloadImage+0x66409c);
 auto hasStartupTables=[](void *master){
  return field<void *>(master,0x2c0)&&field<void *>(master,0x700);
 };
 if(hasStartupTables(getMaster()))return true;
 reinterpret_cast<void (*)()>(downloadImage+0x6644d8)();
 return hasStartupTables(getMaster());
}

UIWindow *resourceWindow(){
 for(UIScene *scene in UIApplication.sharedApplication.connectedScenes)
  if([scene isKindOfClass:UIWindowScene.class]&&scene.activationState==UISceneActivationStateForegroundActive)
   for(UIWindow *window in ((UIWindowScene *)scene).windows)if(window.isKeyWindow)return window;
 return UIApplication.sharedApplication.keyWindow;
}

void resourceMessage(NSString *detail,void (^retry)(void),void (^close)(void)=nil){
 UIViewController *root=resourceWindow().rootViewController;
 while(root.presentedViewController)root=root.presentedViewController;
 if(!root){NSLog(@"[SAOMD] %@",detail);if(close)close();return;}
 UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Game Data" message:detail preferredStyle:UIAlertControllerStyleAlert];
 if(retry)[alert addAction:[UIAlertAction actionWithTitle:@"Retry" style:UIAlertActionStyleDefault handler:^(UIAlertAction *){retry();}]];
 [alert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:^(UIAlertAction *){if(close)close();}]];
 [root presentViewController:alert animated:YES completion:nil];
}

bool gateResources(void (^resume)(void),void (^close)(void)=nil,ResourcePhase phase=ResourcePhase::full){
 const bool startupOnly=phase==ResourcePhase::intro||phase==ResourcePhase::tutorial;
 if(!release||resourcesChecked||!NSThread.isMainThread||(startupOnly&&startupResourcesReady))return false;
 if(resourceGateBusy)return true;
 resourceGateBusy=true;resourceGateStatus=@"checking";
 const bool repairing=[release repairPending];
 if(repairing){
  startupResourcesReady=false;tutorialStarterReady=false;
  scoutReady=NO;startupFiles=nil;
  @synchronized(NSBundle.class){assets=nil;}
 }
 UIWindow *window=resourceWindow();
 UIView *shield=[[UIView alloc]initWithFrame:window.bounds];
 shield.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
 [window addSubview:shield];
 UILabel *status=[UILabel new];
 status.translatesAutoresizingMaskIntoConstraints=NO;
 status.backgroundColor=[UIColor colorWithWhite:0.08 alpha:0.9];
 status.textColor=UIColor.whiteColor;
 status.textAlignment=NSTextAlignmentCenter;
 status.numberOfLines=0;
 status.font=[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
 status.layer.cornerRadius=9;
 status.clipsToBounds=YES;
 status.hidden=!repairing;
 status.text=@"Preparing Data Repair…";
 [shield addSubview:status];
 [NSLayoutConstraint activateConstraints:@[
   [status.centerXAnchor constraintEqualToAnchor:shield.centerXAnchor],
   [status.widthAnchor constraintEqualToAnchor:shield.widthAnchor multiplier:0.8],
   [status.heightAnchor constraintGreaterThanOrEqualToConstant:54],
   [status.bottomAnchor constraintEqualToAnchor:shield.safeAreaLayoutGuide.bottomAnchor constant:-32]
 ]];
 resourceProgressUIStatus=repairing?@"preparing":@"hidden";
 __block void *progressUI=nullptr;
 __block std::uint64_t nativeToken=0;
 void (^progressUpdate)(NSDictionary *)=^(NSDictionary *progress){
  resourceGateStatus=@"downloading";
  if([progress[@"downloaded_files"] unsignedLongLongValue]==0&&
     [progress[@"downloaded_bytes"] unsignedLongLongValue]==0)nativeToken=0;
  if(!progressUI&&!nativeToken&&sao_original_download_ui_resources_ready()){
   nativeToken=sao_download_screen_bind_registered(downloadScreen,downloadImage);
   if(!nativeToken)progressUI=sao_open_download_progress(downloadImage);
  }
  bool visible=sao_download_screen_progress(downloadScreen,nativeToken,progress);
  if(!visible&&sao_original_download_ui_resources_ready()){
   if(!progressUI)progressUI=sao_open_download_progress(downloadImage);
   visible=sao_update_download_progress(downloadImage,progressUI,progress);
  }
  resourceProgressUIStatus=visible?@"original":@"status-label";
  if(visible)sao_show_original_download_tips(downloadImage);
  // Let the original tips PageView receive its own swipe/button events.
  // Native loading barriers still prevent the game from entering the section.
  shield.userInteractionEnabled=!visible;
  if(phase==ResourcePhase::postScout)shield.userInteractionEnabled=YES;
  status.hidden=visible;
  if(!visible){
   double total=[progress[@"total_download_bytes"] doubleValue];
   double received=[progress[@"downloaded_bytes"] doubleValue];
   status.text=[NSString stringWithFormat:@"Downloading game data\n%.0f%% · %.0f of %.0f MB",
     total>0?100*received/total:0,received/1000000,total/1000000];
  }
 };
 void (^completed)(BOOL,NSIndexSet *,NSString *)=^(BOOL ready,NSIndexSet *startupRows,NSString *error){
  void (^finish)(BOOL)=^(BOOL complete){
   if(complete)complete=prepareStartupMasters();
   if(progressUI)sao_close_download_progress(downloadImage,progressUI);
   sao_hide_original_download_tips(downloadImage);
   [shield removeFromSuperview];
   resourceGateBusy=false;
   if(startupOnly){
    startupResourcesReady=complete;
    tutorialStarterReady=complete&&phase==ResourcePhase::tutorial;
   }else if(complete){resourcesChecked=true;startupResourcesReady=false;tutorialStarterReady=false;}
   resourceGateStatus=complete?(tutorialStarterReady?@"tutorial-starter-ready":(startupOnly?@"startup-files-ready":@"ready")):@"download-failed";
   if(complete){if(resume)resume();return;}
   resourceMessage(error?:@"The downloaded game files could not be opened.",^{gateResources(resume,close,phase);},close);
  };
  if(!ready||(!startupOnly&&!startupResourcesReady&&currentArchive())){
   finish(ready);
   return;
  }
  status.hidden=NO;
  status.text=@"Finishing game data setup…";
  dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
   SAOExternalAssets *archive=openArchive(startupRows);
   dispatch_async(dispatch_get_main_queue(),^{
    @synchronized(NSBundle.class){assets=archive;}
    finish(archive!=nil);
   });
  });
 };
 void (^starterComplete)(NSIndexSet *,NSString *)=^(NSIndexSet *rows,NSString *error){completed(rows!=nil,rows,error);};
 if(phase==ResourcePhase::tutorial)[release prepareTutorialStarterWithProgress:progressUpdate completion:starterComplete];
 else if(startupOnly)[release prepareStartupWithProgress:progressUpdate completion:starterComplete];
 else [release prepareWithProgress:progressUpdate completion:^(BOOL ready,NSString *error){completed(ready,nil,error);}];
 return true;
}

bool entryPolicyEnabled(){
 return [NSBundle.mainBundle.infoDictionary[@"SAOMDEntryPolicy"] boolValue];
}

void restartTitle(void *scene){
 if(scene==currentResourceScene())
  reinterpret_cast<void (*)(void *,std::uint32_t,std::uint32_t,std::uint32_t)>(downloadImage+0x228ae8)(scene,2,0,0);
}

struct MaintenanceWindow{std::int64_t start,end;};

MaintenanceWindow maintenanceWindow(NSDictionary *reply){
 NSNumber *start=reply[@"maintenance_start_unix"],*end=reply[@"maintenance_end_unix"];
 if(![start isKindOfClass:NSNumber.class]||![end isKindOfClass:NSNumber.class])return {};
 const MaintenanceWindow window{start.longLongValue,end.longLongValue};
 return window.start>0&&window.end>window.start&&window.end<=253402300799LL?window:MaintenanceWindow{};
}

bool originalMaintenancePopup(void *scene,NSString *detail,MaintenanceWindow window){
 const auto event=field<const char *>(reinterpret_cast<void *>(downloadImage),0x137ece8);
 const auto api=reinterpret_cast<void *(*)()>(downloadImage+0x3fbe0c)();
 if(!event||!api||!bundledResource(@"ui/common/common_maintenance_s.csb"))return false;
 auto dispatch=reinterpret_cast<void (*)(const char *)>(downloadImage+0xd3f8);
 // MaintenanceUI reads the two time_t values and the announcement during dispatch.
 auto *fields=static_cast<unsigned char *>(api)+0x570;
 auto &announcement=*reinterpret_cast<std::string *>(fields+sizeof(MaintenanceWindow));
 MaintenanceWindow savedWindow;
 std::memcpy(&savedWindow,fields,sizeof(savedWindow));
 std::string message(detail.UTF8String?:"");
 if([detail isEqual:@"The game is undergoing maintenance. Please try again later."])message.clear();
 if(window.start)std::memcpy(fields,&window,sizeof(window));
 announcement.swap(message);
 dispatch(event);
 announcement.swap(message);
 if(window.start)std::memcpy(fields,&savedWindow,sizeof(savedWindow));
 return reinterpret_cast<void *(*)(void *,int)>(downloadImage+0x9f57ac)(scene,0x76c)!=nullptr;
}

void originalEntryMessage(NSString *title,NSString *detail,void (^acknowledge)(void)){
 using Action=std::function<void()>;
 const Action accept=[acknowledge]{acknowledge();}, empty;
 // The named native confirmation popup uses one OK button with an empty cancel action.
 reinterpret_cast<void (*)(const std::string &,const std::string &,const Action &,const Action &,const Action &,bool)>(
   downloadImage+0xe6efc)(std::string(title.UTF8String),std::string(detail.UTF8String?:""),accept,empty,empty,false);
}

void checkTitleEntry(void *scene,void (^resume)(void)){
 if(!entryPolicyEnabled()){resume();return;}
 if(entryPolicyScene==scene||resourceGateBusy)return;
 entryPolicyScene=scene;
 const auto request=++entryPolicyRequest;
 entryPolicyStatus=@"checking";
 void (^result)(NSDictionary *,NSError *)=^(NSDictionary *reply,NSError *error){
  if(request!=entryPolicyRequest)return;
  entryPolicyScene=nullptr;
  if(scene!=currentResourceScene())return;
  NSString *state=reply[@"state"];
  if(!error&&[state isEqual:@"open"]&&[reply[@"status"] isEqual:@200]){
   entryPolicyStatus=@"open";resume();return;
  }
  const bool maintenance=!error&&[state isEqual:@"maintenance"]&&[reply[@"status"] isEqual:@503];
  const bool update=!error&&[state isEqual:@"update_required"]&&[reply[@"status"] isEqual:@426];
  entryPolicyStatus=maintenance?@"maintenance":update?@"update-required":@"unavailable";
  if(!maintenance&&!update){
   resourceMessage(@"Could not check game availability. Check your connection and try again.",^{
    if(request==entryPolicyRequest&&scene==currentResourceScene())checkTitleEntry(scene,resume);
   },^{if(request==entryPolicyRequest)restartTitle(scene);});
   return;
  }
  NSString *detail=reply[@"message"];
  if(![detail isKindOfClass:NSString.class]||!detail.length||detail.length>400)
   detail=maintenance?@"The game is undergoing maintenance. Please try again later.":@"A new version is available. Install it to continue.";
  if(maintenance&&originalMaintenancePopup(scene,detail,maintenanceWindow(reply)))return;
  NSString *link=reply[@"update_url"];
  NSURL *url=update&&[link isKindOfClass:NSString.class]&&link.length<=500?[NSURL URLWithString:link]:nil;
  const bool canUpdate=[url.scheme isEqual:@"https"]&&url.host.length&&!url.user&&!url.password;
  if(canUpdate)detail=[detail stringByAppendingString:@"\n\nTap OK to open the download."];
  originalEntryMessage(maintenance?@"Maintenance":@"Update Required",detail,^{
   if(request!=entryPolicyRequest||scene!=currentResourceScene())return;
   if(canUpdate){
    [UIApplication.sharedApplication openURL:url options:@{} completionHandler:^(BOOL){
     if(request==entryPolicyRequest)restartTitle(scene);
    }];
   }else{
    dispatch_async(dispatch_get_main_queue(),^{if(request==entryPolicyRequest)restartTitle(scene);});
   }
  });
 };
 if(!sao_read_startup_entry_policy(result))result(nil,[NSError errorWithDomain:@"org.saomd.entry" code:1 userInfo:nil]);
}

void titleMaintenanceCheck(void *api,const void *ready,const void *update,const void *maintenance,const void *failed,
                           bool initial,bool announcements){
 auto call=gum_interceptor_get_current_invocation();
 const auto caller=call?reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(call)):0;
 if(caller!=downloadImage+0x14ba08||!entryPolicyEnabled()||!NSThread.isMainThread){
  originalMaintenanceCheck(api,ready,update,maintenance,failed,initial,announcements);
  return;
 }
 auto callable=field<void *>(ready,0x18);
 auto scene=field<void *>(callable,8);
 const auto table=reinterpret_cast<const void *>(downloadImage+0x10fcac0);
 if(field<const void *>(callable,0)!=table||field<std::uintptr_t>(scene,0)!=downloadImage+0x10fc340||
    field<std::uint8_t>(scene,0x2f9)!=1){
  originalMaintenanceCheck(api,ready,update,maintenance,failed,initial,announcements);
  return;
 }
 auto continuation=std::make_shared<saomd::NativeCallback>(ready,table);
 // Let TitleScene finish this update before opening any modal or advancing it.
 dispatch_async(dispatch_get_main_queue(),^{
  if(scene==currentResourceScene()&&field<std::uint8_t>(scene,0x2f9)==1)
   checkTitleEntry(scene,^{continuation->invoke();});
 });
}

void titleMovieEnded(void *scene){
 if(!release||!NSThread.isMainThread||scene!=currentResourceScene()){
  originalMovieEnd(scene);return;
 }
 checkTitleEntry(scene,^{
  const auto phase=titleResourcePhase();
  void (^resume)(void)=^{
   if(scene!=currentResourceScene())return;
   linkStartResourcesReady=true;
   originalMovieEnd(scene);
  };
  if(!gateResources(resume,nil,phase))resume();
 });
}

void titlePolicyResult(void *scene,void *dialog,const void *event){
 unsigned choice=field<unsigned>(event,0x10);
 if(!release||!NSThread.isMainThread||scene!=currentResourceScene()||
    !(field<std::uint8_t>(event,0xc)&1)||(choice!=2&&choice!=3)){
  originalPolicyResult(scene,dialog,event);return;
 }
 // These two cases only read the accepted flag and the action number.
 struct PolicyChoice {std::uint32_t prefix[3];std::uint32_t accepted;std::uint32_t action;};
 const PolicyChoice saved{{0,0,0},1,choice};
 checkTitleEntry(scene,^{
  const auto phase=titleResourcePhase();
  void (^resume)(void)=^{
   if(scene!=currentResourceScene())return;
   linkStartResourcesReady=true;
   originalPolicyResult(scene,nullptr,&saved);
  };
  if(!gateResources(resume,nil,phase))resume();
 });
}

void repairButton(void *callback,void *sender,const int *phase){
 if(!release||!NSThread.isMainThread||!phase||*phase!=2){
  originalRepairButton(callback,sender,phase);return;
 }
 if(resourceGateBusy||![release scheduleRepair]){
  resourceMessage(@"Could not start Data Repair. Try again after the current download.",nil);return;
 }
 resourcesChecked=false;
 linkStartResourcesReady=false;
 openingRepair=true;
 managedRepairScene=nullptr;
 originalRepairButton(callback,sender,phase);
}

void repairUpdate(void *scene,float delta){
 if(!release||!NSThread.isMainThread||field<std::uintptr_t>(scene,0)!=downloadImage+0x11edfd8){
  originalRepairUpdate(scene,delta);return;
 }
 if(scene==managedRepairScene){
  reinterpret_cast<void (*)(void *,float)>(downloadImage+0x228800)(scene,delta);
  return;
 }
 if(!openingRepair){originalRepairUpdate(scene,delta);return;}
 if(scene!=currentResourceScene())return;
 openingRepair=false;
 managedRepairScene=scene;
 void (^returnToTitle)(void)=^{
  if(scene==currentResourceScene())
   reinterpret_cast<void (*)(void *)>(downloadImage+0x4e2dac)(scene);
 };
 // Keep the managed scene suppressed through its delayed native exit.
 if(!gateResources(returnToTitle,returnToTitle))returnToTitle();
}

std::uint32_t townBackground(){
 const auto original=originalTownBackground();
 if(!NSThread.isMainThread)return original;
 selectedTownBackground=original;
 if(original!=saomd::defaultTownBackground||!currentArchive()||![release baseReady])return original;
 NSCalendar *calendar=[[NSCalendar alloc]initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
 calendar.timeZone=[NSTimeZone timeZoneWithName:@"Asia/Singapore"];
 const auto seasonal=saomd::townSeasonBackground([calendar component:NSCalendarUnitMonth fromDate:NSDate.date]);
 if(!seasonal)return original;
 auto master=reinterpret_cast<void *(*)()>(downloadImage+0x66409c)();
 auto background=reinterpret_cast<void *(*)(void *,std::uint32_t)>(downloadImage+0x2072c4);
 selectedTownBackground=master&&background(master,seasonal)?seasonal:original;
 return selectedTownBackground;
}

using SectionUpdate=void(*)(void *,float);
SectionUpdate originalSectionUpdate=nullptr;
void *sectionLayer=nullptr;
std::uint32_t sectionPhases=0;
unsigned sectionLastPhase=0,sectionTransfers=0,sectionChecks=0,sectionCacheHits=0,sectionFiles=0,sectionFailures=0;
bool sectionBusy=false,sectionFailed=false;
std::uint64_t sectionGeneration=0;
bool sectionAttached(void *layer){
 auto scene=currentResourceScene();
 for(unsigned i=0;layer&&i<32;++i){if(layer==scene)return true;layer=field<void *>(layer,0x1a0);}
 return false;
}
void sectionUpdate(void *layer,float delta){
 if(!release||![release sectionDownloadsEnabled]||!NSThread.isMainThread){originalSectionUpdate(layer,delta);return;}
 // The signed base app owns title input and sound. Never put the title's
 // initial LoadLayer behind a remote section check before Link Start.
 if(!linkStartResourcesReady){originalSectionUpdate(layer,delta);return;}
 const auto phase=field<std::uint8_t>(layer,0x2fb);
 if(layer!=sectionLayer||phase<sectionLastPhase){
  sectionLayer=layer;sectionPhases=0;sectionFailed=false;++sectionGeneration;
 }
 sectionLastPhase=phase;
 auto idle=[&]{reinterpret_cast<void(*)(void *,float)>(downloadImage+0x228800)(layer,delta);};
 if(sectionBusy||sectionFailed||resourceGateBusy){idle();return;}
 const bool barrier=phase==15||phase==18||phase==20||phase==22||phase==24;
 if(!barrier||(sectionPhases&(1u<<phase))){originalSectionUpdate(layer,delta);return;}
 NSArray *paths=nil,*requests=nil;
 try{
  NSMutableArray *names=[NSMutableArray array];
  for(const auto &name:saomd::nativeSectionResources(layer)){
   auto value=[[NSString alloc]initWithBytes:name.data()length:name.size()encoding:NSUTF8StringEncoding];
   if(value)[names addObject:value];
  }
  requests=[names copy];
  paths=[release sectionPathsForRequests:requests];
 }catch(...){++sectionFailures;sectionFailed=true;resourceMessage(@"Could not read this section's resource list. Return to the title screen and try again.",nil,^{restartTitle(layer);});idle();return;}
 bool missing=false;
 for(NSString *path in paths)if(![release pathForPatchedAsset:path]&&([release hasPatchForPath:path]||![currentArchive()pathForName:path])){missing=true;break;}
 // Check the small patch index once at the original section-download boundary.
 // Cached sections produce no file transfer or download screen.
 if(!missing&&phase!=15){++sectionCacheHits;sectionPhases|=1u<<phase;originalSectionUpdate(layer,delta);return;}
 sectionBusy=true;resourceGateBusy=true;++sectionChecks;sectionFiles+=(unsigned)paths.count;
 const auto generation=sectionGeneration;
 reinterpret_cast<void(*)(void *)>(downloadImage+0xb6a9a4)(layer);
 auto held=std::shared_ptr<void>(layer,[](void *p){reinterpret_cast<void(*)(void *)>(downloadImage+0xb6a9b4)(p);});
 __block void *ui=nullptr;
 __block bool counted=false;
 [release preparePaths:requests progress:^(NSDictionary *progress){
  if(generation!=sectionGeneration||!sectionAttached(held.get()))return;
  if(!counted){++sectionTransfers;counted=true;}
  if(!ui)ui=sao_open_download_progress(downloadImage);
  if(ui)sao_update_download_progress(downloadImage,ui,progress);
 } completion:^(BOOL ready,NSString *error){
  if(ui)sao_close_download_progress(downloadImage,ui);
  sectionBusy=false;resourceGateBusy=false;
  if(generation!=sectionGeneration||!sectionAttached(held.get()))return;
  if(ready){sectionPhases|=1u<<phase;return;}
  ++sectionFailures;sectionFailed=true;
  resourceMessage(error?:@"Could not download this section.",^{
   if(generation==sectionGeneration&&sectionAttached(held.get()))sectionFailed=false;
  },^{if(sectionAttached(held.get()))restartTitle(currentResourceScene());});
 }];
 idle();
}

void installResourceRoutes(GumInterceptor *gum,uintptr_t image){
 if(!release)return;
 GumReplaceOptions options{};
 auto install=[&](uintptr_t offset,void *replacement,void **original){
  return gum_interceptor_replace(gum,reinterpret_cast<void *>(image+offset),replacement,original,&options)==GUM_REPLACE_OK&&*original;
 };
 void *movie=nullptr,*policy=nullptr,*repair=nullptr,*update=nullptr;
 void *entry=nullptr;
 void *background=nullptr;
 if(install(0x1efe70,reinterpret_cast<void *>(townBackground),&background))
  originalTownBackground=reinterpret_cast<TownBackground>(background);
 const bool a=install(0x14a7a0,reinterpret_cast<void *>(titleMovieEnded),&movie);
 const bool b=install(0x14c7c8,reinterpret_cast<void *>(titlePolicyResult),&policy);
 const bool c=install(0x4bd1e4,reinterpret_cast<void *>(repairButton),&repair);
 const bool d=install(0x4e2af4,reinterpret_cast<void *>(repairUpdate),&update);
 const bool e=!entryPolicyEnabled()||install(0x411ebc,reinterpret_cast<void *>(titleMaintenanceCheck),&entry);
 void *section=nullptr;
 const bool f=![release sectionDownloadsEnabled]||install(0x6b98b8,reinterpret_cast<void *>(sectionUpdate),&section);
 if(a&&b&&c&&d&&e&&f){
  originalSectionUpdate=reinterpret_cast<SectionUpdate>(section);
  originalMaintenanceCheck=reinterpret_cast<MaintenanceCheck>(entry);
  originalMovieEnd=reinterpret_cast<MovieEnd>(movie);
  originalPolicyResult=reinterpret_cast<PolicyResult>(policy);
  originalRepairButton=reinterpret_cast<RepairButton>(repair);
  originalRepairUpdate=reinterpret_cast<RepairUpdate>(update);
  resourceGateStatus=@"waiting-for-link-start";
  return;
 }
 if(a)gum_interceptor_revert(gum,reinterpret_cast<void *>(image+0x14a7a0));
 if(b)gum_interceptor_revert(gum,reinterpret_cast<void *>(image+0x14c7c8));
 if(c)gum_interceptor_revert(gum,reinterpret_cast<void *>(image+0x4bd1e4));
 if(d)gum_interceptor_revert(gum,reinterpret_cast<void *>(image+0x4e2af4));
 if(entry)gum_interceptor_revert(gum,reinterpret_cast<void *>(image+0x411ebc));
 if(section)gum_interceptor_revert(gum,reinterpret_cast<void *>(image+0x6b98b8));
 release=nil;resourceGateStatus=@"native-routes-unavailable";
}
NSString *verifiedShadowyCastleStage() {
 NSURL *file=[NSBundle.mainBundle.resourceURL URLByAppendingPathComponent:@"SAOMDFloorClearing/stage.bin"];
 if(!file.isFileURL||![file.URLByResolvingSymlinksInPath.path isEqual:file.URLByStandardizingPath.path])return nil;
 NSDictionary *attrs=[NSFileManager.defaultManager attributesOfItemAtPath:file.path error:nil];
 if(![attrs[NSFileType] isEqual:NSFileTypeRegular]||[attrs fileSize]!=1998532)return nil;
 NSData *data=[NSData dataWithContentsOfURL:file options:NSDataReadingMappedIfSafe error:nil];
 if(data.length!=1998532)return nil;
 unsigned char digest[CC_SHA256_DIGEST_LENGTH];CC_SHA256(data.bytes,(CC_LONG)data.length,digest);
 NSMutableString *hex=[NSMutableString string];for(auto byte:digest)[hex appendFormat:@"%02x",byte];
 return [hex isEqual:@"1895554c9729b061b7bedba90caaf11e25646511efde7fca5138efbf1064e39b"]?file.path:nil;
}
NSString *verifiedTransferMenu() {
 NSURL *url=[NSBundle.mainBundle.resourceURL URLByAppendingPathComponent:@"SAOMDTransfer/menu_other.bin"];
 NSData *data=[NSData dataWithContentsOfURL:url];
 if(data.length!=288)return nil;
 unsigned char hash[CC_SHA256_DIGEST_LENGTH];CC_SHA256(data.bytes,(CC_LONG)data.length,hash);
 NSMutableString *hex=[NSMutableString string];
 for(auto byte:hash)[hex appendFormat:@"%02x",byte];
 return [hex isEqual:@"156230e09ecba2e6d78c6aed74b216a159574195739c4c0a16fb910a36459132"]?url.path:nil;
}
NSString *transferResource(NSString *logical) {
 NSURL *bundle=NSBundle.mainBundle.resourceURL;
 NSString *prefix=[bundle.path stringByAppendingString:@"/"];
 if([logical hasPrefix:prefix])logical=[logical substringFromIndex:prefix.length];
 if([logical hasPrefix:@"en/"])logical=[logical substringFromIndex:3];
 if([logical isEqual:@"data/menu_other.bin"])return transferMenuPath;
 if(![@[@"ui/support/support_select_s.csb",@"ui/support/support_s.plist",@"ui/support/support_s.png",
        @"ui/support/data_inheriting_detail_s.csb",@"ui/support/data_inheriting_input_s.csb",
        @"ui/support/data_inheriting_password_s.csb",@"ui/support/data_inheriting_confirm_s.csb",
        @"ui/support/data_inheriting_complete_s.csb"]containsObject:logical])return nil;
 NSString *path=[bundle URLByAppendingPathComponent:[@"en/" stringByAppendingString:logical]].path;
 return [NSFileManager.defaultManager isReadableFileAtPath:path]?path:nil;
}
NSString *guildCastleArt(NSString *logical){
 if([logical hasPrefix:@"en/"])logical=[logical substringFromIndex:3];
 if([logical isEqual:@"images/event/4502/4502_name.png"])logical=@"images/event/4502/4502_banner.png";
 if(![@[@"images/event/4501/4501_banner.png",@"images/event/4501/4501_name.png",
        @"images/event/4502/4502_banner.png"] containsObject:logical])return nil;
 auto path=[NSBundle.mainBundle.resourceURL URLByAppendingPathComponent:logical].path;
 return [NSFileManager.defaultManager isReadableFileAtPath:path]?path:nil;
}
NSString *nativeDiamondArtPath(NSString *logical) {
 if([logical hasPrefix:@"en/"])logical=[logical substringFromIndex:3];
 if(![logical hasPrefix:@"images/diamond_shop/"])return nil;
 for(const auto &offer:saomd::diamondShopOffers){
  BOOL list=[logical isEqualToString:[NSString stringWithUTF8String:offer.art]];
  BOOL banner=offer.banner&&[logical isEqualToString:[NSString stringWithUTF8String:offer.banner]];
  if(list||banner){
   NSString *path=[NSBundle.mainBundle.resourceURL URLByAppendingPathComponent:logical].path;
   return [NSFileManager.defaultManager isReadableFileAtPath:path]?path:nil;
  }
 }
 return nil;
}
NSString *nativeGuildLandingArtPath(NSString *logical) {
 if([logical hasPrefix:@"en/"])logical=[logical substringFromIndex:3];
 if(![logical hasPrefix:@"images/guild/landing/"])return nil;
 NSString *file=logical.lastPathComponent;
 if(![@[@"guild_landing_001.png",@"guild_landing_002.png",@"guild_mission_001.png",
        @"guild_shop_001.png",@"guild_background_001.png"]containsObject:file]||
    ![logical isEqual:[@"images/guild/landing/" stringByAppendingString:file]])return nil;
 NSString *path=[NSBundle.mainBundle.resourceURL URLByAppendingPathComponent:logical].path;
 return [NSFileManager.defaultManager isReadableFileAtPath:path]?path:nil;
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
  if([release sectionDownloadsEnabled])logical=logical.stringByStandardizingPath;
  NSString *medal=[logical hasPrefix:@"images/lottery/medal/"]||[logical hasPrefix:@"en/images/lottery/medal/"]?
   SAOMedalArtwork(logical.lastPathComponent):nil;
  NSString *stage=[logical isEqual:@"data/stage.bin"]||[logical isEqual:@"en/data/stage.bin"]?shadowyCastleStagePath:nil;
  NSString *path=stage?:transferResource(logical)?:[startupFiles pathForOriginalName:logical]?:SAOScoutArtOriginalPath(logical)?:nativeDiamondArtPath(logical)?:nativeGuildLandingArtPath(logical)?:medal?:[release pathForPatchedAsset:logical]?:[currentArchive() pathForName:logical]?:bundledResource(logical)?:guildCastleArt(logical)?:pvpLayoutFallback(logical);
  traceStarterResource(logical,path!=nil);
  if(!path)return;
  NSData *utf8=[path dataUsingEncoding:NSUTF8StringEncoding];
  call->replacement=new std::string(static_cast<const char *>(utf8.bytes),utf8.length);
  gum_invocation_context_replace_nth_argument(ctx,1,call->replacement);
  if(stage)shadowyCastleStageResolved.store(true,std::memory_order_relaxed);
 }catch(...){}}@catch(NSException *e){}}
}
void leave(GumInvocationContext *ctx,gpointer){auto call=static_cast<Invocation *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(Invocation)));delete call->replacement;call->replacement=nullptr;}
}
extern "C" BOOL sao_gate_game_resources(void (^resume)(void)){return !tutorialStarterReady&&gateResources(resume);}
extern "C" void sao_finish_post_scout_resources(void *scene,NSString *owner){
 if(!tutorialStarterReady||finishingScoutDownload||resourceGateBusy||!NSThread.isMainThread||
    !scene||scene!=currentResourceScene()||!owner)return;
 auto state=[downloadPhaseLedger snapshotForOwner:owner];
 if(!saomd::postScoutDownloadPending(tutorialStarterReady,freshStarterEnrollment(state),
   [state[@"tutorial_ids"]containsObject:@3],true,false))return;
 finishingScoutDownload=true;
 void (^resume)(void)=^{finishingScoutDownload=false;};
 void (^close)(void)=^{resume();restartTitle(scene);};
 if(!gateResources(resume,close,ResourcePhase::postScout))resume();
}
extern "C" BOOL sao_link_start_resources_ready(void){
 return NSThread.isMainThread&&linkStartResourcesReady&&(startupResourcesReady||resourcesChecked);
}
extern "C" BOOL sao_first_install_name_phase(void){
 if(!startupResourcesReady||!NSThread.isMainThread)return NO;
 auto scene=currentResourceScene();
 return field<std::uintptr_t>(scene,0)==downloadImage+0x1277f68&&field<std::uint8_t>(scene,0x308)<14;
}
extern "C" BOOL sao_finish_first_install_resources(void *scene){
 if(!startupResourcesReady||!NSThread.isMainThread||scene!=currentResourceScene()||
    !saomd::firstBootBulkBoundaryReached(field<std::uint8_t>(scene,0x308),tutorialStarterReady))return NO;
 if(introResourceGateScene==scene)return YES;
 introResourceGateScene=scene;
 void (^resume)(void)=^{introResourceGateScene=nullptr;};
 void (^close)(void)=^{
  resume();
  if(scene==currentResourceScene())
   reinterpret_cast<void (*)(void *,std::uint32_t,std::uint32_t,std::uint32_t)>(downloadImage+0x228ae8)(scene,2,0,0);
 };
 if(gateResources(resume,close))return YES;
 resume();
 return NO;
}
extern "C" void sao_install_external_assets(void *interceptor,uintptr_t image){@autoreleasepool{
 enabled=[NSBundle.mainBundle.infoDictionary[@"SAOMDExternalResources"]boolValue];if(!enabled)return;
 archiveSupport=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
 archiveInventory=[NSData dataWithContentsOfURL:[NSBundle.mainBundle.bundleURL URLByAppendingPathComponent:@"SAOMDAssetManifest.json"]];
 assets=openArchive();
 if(!interceptor||!saomd::privateOnlineImageMatches(image))return;
 if(listener)return; // Keep the retained resolver and download observers once.
 listener=gum_make_call_listener(enter,leave,nullptr,nullptr);attached=gum_interceptor_attach(static_cast<GumInterceptor *>(interceptor),reinterpret_cast<void *>(image+0xa05e24),listener,nullptr);
 if(attached!=GUM_ATTACH_OK){g_object_unref(listener);listener=nullptr;assets=nil;}
 if(attached==GUM_ATTACH_OK){
   shadowyCastleStagePath=verifiedShadowyCastleStage();
   transferMenuPath=verifiedTransferMenu();
   sao_install_pvp_runtime(interceptor,image);
   downloadImage=image;downloadScreen=sao_create_download_screen(image);
   id origin=NSBundle.mainBundle.infoDictionary[@"SAOMDResourceOrigin"];
   if([origin isKindOfClass:NSString.class]){
     release=[[SAOResourceRelease alloc]initWithInventory:archiveInventory manifestSHA:@(manifestSHA)
       baseSHA:NSBundle.mainBundle.infoDictionary[@"SAOMDResourceBaseIndexSHA"] origin:[NSURL URLWithString:origin] supportRoot:archiveSupport];
   }
   downloadEnterListener=gum_make_call_listener(downloadEntering,downloadEntered,nullptr,nullptr);
   downloadExitListener=gum_make_call_listener(downloadLeaving,nullptr,nullptr,nullptr);
   auto gum=static_cast<GumInterceptor *>(interceptor);gum_interceptor_begin_transaction(gum);
   installResourceRoutes(gum,image);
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
extern "C" BOOL sao_shadowy_castle_stage_ready(void){return shadowyCastleStageResolved.load(std::memory_order_relaxed);}
extern "C" BOOL sao_shadowy_castle_stage_bundled(void){return attached==GUM_ATTACH_OK&&shadowyCastleStagePath!=nil;}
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
 return [assets pathForName:logical]?:[assets pathForName:[@"en/" stringByAppendingString:logical]]?:guildCastleArt(logical);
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
extern "C" void sao_bind_starter_resource_trace(SAOStartupLedger *ledger){
 downloadPhaseLedger=ledger;
 beginStarterResourceTrace(ledger);
}
extern "C" NSDictionary *sao_external_assets_status(void){return @{@"enabled":@(enabled),@"attach":@(attached),
 @"starter_resource_trace":starterResourceTraceStatus(),
 @"section_downloads":@{@"enabled":@([release sectionDownloadsEnabled]),@"checks":@(sectionChecks),@"transfers":@(sectionTransfers),
     @"cache_hits":@(sectionCacheHits),@"requested_files":@(sectionFiles),@"failures":@(sectionFailures),@"busy":@(sectionBusy),@"phase":@(sectionLastPhase)},
 @"server_entry_policy":entryPolicyStatus?:@"not-checked",
 @"link_start_resources_ready":@(linkStartResourcesReady),
 @"town_background":@(selectedTownBackground),
 @"server_resource_download":resourceGateStatus?:@"disabled",
 @"server_resource_progress_ui":resourceProgressUIStatus?:@"hidden",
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
 __block void *progressUI=nullptr;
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
     bool shown=sao_download_screen_progress(downloadScreen,downloadToken,progress);
     if(!shown&&sao_original_download_ui_resources_ready()){
       if(!progressUI)progressUI=sao_open_download_progress(downloadImage);
       shown=sao_update_download_progress(downloadImage,progressUI,progress);
     }
     if(shown)++downloadUpdates;
   }
 } completion:^(NSDictionary *result,NSError *failure){
   if(progressUI)sao_close_download_progress(downloadImage,progressUI);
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
  if(![startupFiles pathForOriginalName:name]&&![currentArchive() pathForName:name]&&!bundledResource(name))return NO;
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
 void (^verify)(void)=^{dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
  BOOL ready=[assets verifyScoutFiles];
  dispatch_async(dispatch_get_main_queue(),^{scoutReady=ready;scoutPreparing=NO;
   NSArray *waiters=[scoutWaiters copy];[scoutWaiters removeAllObjects];for(void (^done)(BOOL) in waiters)done(ready);
  });
 });};
 if([release sectionDownloadsEnabled]){
  __block void *ui=nullptr;
  [release preparePaths:[release scoutResourcePaths] progress:^(NSDictionary *progress){
   if(!ui)ui=sao_open_download_progress(downloadImage);
   if(ui)sao_update_download_progress(downloadImage,ui,progress);
  } completion:^(BOOL ready,NSString *){
   if(ui)sao_close_download_progress(downloadImage,ui);
   if(ready){verify();return;}
   scoutPreparing=NO;NSArray *waiters=[scoutWaiters copy];[scoutWaiters removeAllObjects];
   for(void (^done)(BOOL) in waiters)done(NO);
  }];
 }else verify();
}
