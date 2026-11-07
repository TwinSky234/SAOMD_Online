#include "PvpRuntime.h"
#include "ExternalAssetRuntime.h"
#include "NativeCallback.hpp"
#include "ScoutRoster.hpp"
#include "NativeValue.hpp"
#include "frida-gum.h"
#import "../backend/SAOBackendClient.h"
#import <UIKit/UIKit.h>
#import <dispatch/dispatch.h>
#include <array>
#include <memory>

@interface SAOFourthBoBSearch : NSObject
@property(nonatomic,strong) SAOBackendClient *client;
@property(nonatomic,copy) NSDictionary *owner;
@property(nonatomic,strong) NSUUID *session;
@property(nonatomic,weak) UIAlertController *alert;
@property(nonatomic) uint64_t userID;
@property(nonatomic) NSTimeInterval deadline;
@property(nonatomic) BOOL paired;
@property(nonatomic) BOOL closed;
- (void)request:(NSString *)action;
- (void)close;
@end

namespace {
struct PvpRequestSite {
 std::uintptr_t entry,callbackTable;
 bool npcProfile;
};
constexpr std::array<PvpRequestSite,5> pvpRequestSites{{
 {0x1e0a94,0x11bde98,false}, // matchingPvp
 {0x1e0a98,0x11bdf18,false}, // updateMatchingPvp
 {0x1e0a9c,0x11bdf98,false}, // cancelMatchingPvp
 {0x1e0aa0,0x11be018,true},  // fetchPvpNpcProfile
 {0x1e0aa4,0x11be098,false}, // availablePvp
}};
std::uintptr_t pvpImage=0;
unsigned pvpHooks=0,pvpUnavailableReplies=0,pvpRejectedCallbacks=0;
int pvpHookError=0;

using SelectPeriodPanel=void(*)(void *,std::uint32_t,std::uintptr_t);
SelectPeriodPanel originalSelectPanel=nullptr;
constexpr std::uintptr_t periodSceneVtable=0x10c0850;
constexpr std::uintptr_t multiSelectionVtable=0x10c7728;
constexpr std::uintptr_t pvpTopVtable=0x1155da8;
constexpr std::uint32_t fourthBulletOfBullets=460401;
constexpr std::uint32_t multiSelectionTag=0x32b;
constexpr std::uint32_t pvpTopTag=0x32c;
constexpr std::uint32_t pvpMatchingTag=0x32d;
unsigned pvpSelectionRestored=0,pvpSelectionUnavailable=0;
unsigned pvpTopRestored=0,pvpTopUnavailable=0;
int pvpSelectionHook=-999;
SAOBackendClient *__strong pvpBackend;
SAOFourthBoBSearch *__strong activeSearch;
unsigned pvpSearches=0,pvpPairs=0,pvpSearchFailures=0;

bool isFourthBulletOfBullets() {
 auto state=reinterpret_cast<unsigned char *(*)()>(pvpImage+0x10b3c)();
 auto eventId=reinterpret_cast<std::uint32_t (*)(const void *)>(pvpImage+0x900c);
 return state&&eventId(state+0x88)==fourthBulletOfBullets;
}

bool samePlayer(SAOBackendClient *client,NSDictionary *owner,uint64_t userID) {
 if(!owner||userID<100000000||userID>INT32_MAX||![[client existingPublicOwner:nil]isEqual:owner])return false;
 auto api=reinterpret_cast<void *(*)()>(pvpImage+0x3fbe0c)();
 return api&&saomd::scoutRead<uint64_t>(api,0x80)==userID;
}

UIViewController *pvpPresenter() {
 for(UIScene *scene in UIApplication.sharedApplication.connectedScenes){
  if(scene.activationState!=UISceneActivationStateForegroundActive||![scene isKindOfClass:UIWindowScene.class])continue;
  for(UIWindow *window in ((UIWindowScene *)scene).windows)
   if(window.isKeyWindow&&!window.rootViewController.presentedViewController)return window.rootViewController;
 }
 return nil;
}

void previewMatchmaking() {
 if(activeSearch)return;
 UIViewController *root=pvpPresenter();
 if(!root)return;
 auto api=reinterpret_cast<void *(*)()>(pvpImage+0x3fbe0c)();
 auto userID=api?saomd::scoutRead<uint64_t>(api,0x80):0;
 NSDictionary *owner=[pvpBackend existingPublicOwner:nil];
 bool ready=samePlayer(pvpBackend,owner,userID)&&!saomd::scoutRead<const void *>(api,0xb8);
 UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"The 4th Bullet of Bullets"
  message:ready?@"Looking for another player...":@"Matchmaking requires an online profile outside a co-op party."
  preferredStyle:UIAlertControllerStyleAlert];
 if(ready){
  SAOFourthBoBSearch *search=[SAOFourthBoBSearch new];
  search.client=pvpBackend;
  search.owner=owner;
  search.userID=userID;
  search.session=NSUUID.UUID;
  search.alert=alert;
  search.deadline=NSProcessInfo.processInfo.systemUptime+60;
  activeSearch=search;
  [alert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:^(UIAlertAction *){[search close];}]];
  ++pvpSearches;
  [root presentViewController:alert animated:YES completion:^{[search request:@"match"];}];
 }else{
  [alert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:nil]];
  [root presentViewController:alert animated:YES completion:nil];
 }
}

void selectPeriodPanel(void *scene,std::uint32_t tag,std::uintptr_t context) {
 if(!NSThread.isMainThread||!scene||(tag!=multiSelectionTag&&tag!=pvpTopTag&&tag!=pvpMatchingTag)||
    saomd::scoutRead<std::uintptr_t>(scene,0)!=pvpImage+periodSceneVtable){
  originalSelectPanel(scene,tag,context);
  return;
 }
 if(tag==pvpMatchingTag){
  // The normal event button enters tag 0x32d. Keep the original selection
  // open while testing live pairing. Native Photon battle admission is separate.
  if(isFourthBulletOfBullets()&&pvpBackend){previewMatchmaking();return;}
  originalSelectPanel(scene,tag,context);
  return;
 }
 const bool top=tag==pvpTopTag;
 const auto vtable=pvpImage+(top?pvpTopVtable:multiSelectionVtable);
 auto &restored=top?pvpTopRestored:pvpSelectionRestored;
 auto &unavailable=top?pvpTopUnavailable:pvpSelectionUnavailable;
 const auto childForTag=reinterpret_cast<void *(*)(void *,std::uint32_t)>(pvpImage+0x9f57ac);
 auto child=childForTag(scene,tag);
 if(!child){
  // PeriodScene::init skips this child in the offline build. Reproduce only
  // its own create/hide/attach sequence and keep the other offline gates.
  try{
   if(isFourthBulletOfBullets()&&(top?sao_original_pvp_top_resources_ready():sao_original_pvp_selection_resources_ready())){
    // PeriodScene::init creates tag 0x32c with factory aadf4 at z-order 0,
    // and tag 0x32b with factory ab048 at z-order 700.
    auto panel=reinterpret_cast<void *(*)()>(pvpImage+(top?0xaadf4:0xab048))();
    if(panel&&saomd::scoutRead<std::uintptr_t>(panel,0)==vtable){
     reinterpret_cast<void (*)(void *,bool)>(pvpImage+0x9f5438)(panel,false);
     reinterpret_cast<void (*)(void *,void *,std::int32_t,std::uint32_t)>(pvpImage+0x9f612c)(scene,panel,top?0:700,tag);
     child=childForTag(scene,tag);
     if(child==panel)++restored;
    }
   }
  }catch(...){child=nullptr;}
 }
 if(!child||saomd::scoutRead<std::uintptr_t>(child,0)!=vtable){
  // The original function dereferences the target before deciding whether
  // to animate it. Keep the current panel when construction is unavailable.
  ++unavailable;
  return;
 }
 originalSelectPanel(scene,tag,context);
}

void unavailablePvp(void *,const std::string &,const std::string &,std::uint64_t,
                    const saomd::NativeValueMap &,const void *callback) {
 auto context=gum_interceptor_get_current_invocation();
 auto site=context?static_cast<const PvpRequestSite *>(gum_invocation_context_get_replacement_data(context)):nullptr;
 if(!site||!pvpImage||!NSThread.isMainThread)return;
 try{
  auto expected=reinterpret_cast<const void *>(pvpImage+site->callbackTable);
  auto reply=std::make_shared<saomd::NativeCallback>(callback,expected);
  auto closure=saomd::scoutRead<const void *>(callback,0x18);
  auto api=saomd::scoutRead<const void *>(closure,8);
  auto currentApi=reinterpret_cast<void *(*)()>(pvpImage+0x3fbe0c);
  if(!api||api!=currentApi()){++pvpRejectedCallbacks;return;}
  bool npc=site->npcProfile;
  // RealDriver replies asynchronously. Let the original UI finish installing
  // its listeners before invoking the verified failure branch.
  dispatch_async(dispatch_get_main_queue(),^{
   if(api!=currentApi())return;
   try{
    if(npc){
     const std::string reason;
     reply->invoke<void *,bool,const std::string &>(nullptr,false,reason);
    }else{
     const saomd::NativeValueMap empty;
     reply->invoke<const saomd::NativeValueMap &,bool,std::int32_t>(empty,false,-1);
    }
    ++pvpUnavailableReplies;
   }catch(...){++pvpRejectedCallbacks;}
  });
 }catch(...){++pvpRejectedCallbacks;}
}

}

@implementation SAOFourthBoBSearch
- (void)close {
 if(self.closed)return;
 self.closed=YES;
 if(activeSearch==self)activeSearch=nil;
 if(samePlayer(self.client,self.owner,self.userID))
  [self.client requestFourthBoB:self.paired?@"finish":@"cancel" session:self.session completion:^(NSDictionary *,NSError *){}];
}
- (void)request:(NSString *)action {
 if(self.closed)return;
 if(!samePlayer(self.client,self.owner,self.userID)||!self.alert.presentingViewController){[self close];return;}
 [self.client requestFourthBoB:action session:self.session completion:^(NSDictionary *reply,NSError *error){
  if(self.closed){
   if([action isEqual:@"match"]&&samePlayer(self.client,self.owner,self.userID))
    [self.client requestFourthBoB:@"cancel" session:self.session completion:^(NSDictionary *,NSError *){}];
   return;
  }
  if(!samePlayer(self.client,self.owner,self.userID)||!self.alert.presentingViewController){[self close];return;}
  id state=reply[@"state"];
  BOOL valid=!error&&[reply[@"protocol"]isEqual:@1]&&[reply[@"event_id"]isEqual:@460401]&&[reply[@"user_id"]isEqual:@(self.userID)];
  if(valid&&[state isEqual:@"paired"]){
   id wire=reply[@"opponent_user_id"],key=reply[@"room_key"];
   uint64_t peer=[wire isKindOfClass:NSNumber.class]?[wire unsignedLongLongValue]:0;
   NSUUID *room=[key isKindOfClass:NSString.class]?[[NSUUID alloc]initWithUUIDString:key]:nil;
   if(room&&peer>=100000000&&peer<=INT32_MAX&&peer!=self.userID){
    self.paired=YES;
    ++pvpPairs;
    NSString *code=[room.UUIDString substringFromIndex:30];
    self.alert.message=[NSString stringWithFormat:@"Matched with player %llu. Match code %@. Battle entry is disabled in this test.",(unsigned long long)peer,code];
    return;
   }
  }
  if(valid&&[state isEqual:@"waiting"]&&NSProcessInfo.processInfo.systemUptime<self.deadline){
   dispatch_after(dispatch_time(DISPATCH_TIME_NOW,2*NSEC_PER_SEC),dispatch_get_main_queue(),^{[self request:@"poll"];});
   return;
  }
  ++pvpSearchFailures;
  self.alert.message=valid&&[state isEqual:@"waiting"]?@"No opponent joined in time. Close and try again.":@"Matchmaking is unavailable. Close and try again.";
 }];
}
@end

extern "C" void sao_bind_pvp_backend(SAOBackendClient *client) {
 if(NSThread.isMainThread)pvpBackend=client;
}

extern "C" void sao_install_pvp_runtime(void *interceptor,std::uintptr_t image) {
 if(!interceptor||!image||pvpHooks)return;
 auto gum=static_cast<GumInterceptor *>(interceptor);
 pvpImage=image;
 pvpHookError=0;
 gum_interceptor_begin_transaction(gum);
 for(const auto &site:pvpRequestSites){
  GumReplaceOptions options{};
  options.replacement_data=const_cast<PvpRequestSite *>(&site);
  auto target=reinterpret_cast<void *>(image+site.entry);
  auto result=gum_interceptor_replace(gum,target,reinterpret_cast<void *>(unavailablePvp),nullptr,&options);
  if(result!=GUM_REPLACE_OK){
   pvpHookError=(int)result;
   break;
  }
  ++pvpHooks;
 }
 if(pvpHooks!=pvpRequestSites.size()){
  for(unsigned index=0;index<pvpHooks;++index)
   gum_interceptor_revert(gum,reinterpret_cast<void *>(image+pvpRequestSites[index].entry));
  pvpHooks=0;
 }
 auto panelTarget=reinterpret_cast<void *>(image+0xadac8);
 GumReplaceOptions panelOptions{};
 gpointer originalPanel=nullptr;
 pvpSelectionHook=(int)gum_interceptor_replace(gum,panelTarget,
  reinterpret_cast<void *>(selectPeriodPanel),&originalPanel,&panelOptions);
 if(pvpSelectionHook==GUM_REPLACE_OK&&originalPanel)
  originalSelectPanel=reinterpret_cast<SelectPeriodPanel>(originalPanel);
 else if(pvpSelectionHook==GUM_REPLACE_OK){
  gum_interceptor_revert(gum,panelTarget);
  pvpSelectionHook=-999;
 }
 gum_interceptor_end_transaction(gum);
}

extern "C" NSDictionary *sao_pvp_runtime_status(void) {
 return @{@"hooks":@(pvpHooks),@"install_error":@(pvpHookError),
          @"unavailable_replies":@(pvpUnavailableReplies),@"rejected_callbacks":@(pvpRejectedCallbacks),
          @"selection_hook":@(pvpSelectionHook),@"selection_restored":@(pvpSelectionRestored),
          @"top_restored":@(pvpTopRestored),@"top_unavailable":@(pvpTopUnavailable),
          @"selection_unavailable":@(pvpSelectionUnavailable),@"searches":@(pvpSearches),
          @"pairs":@(pvpPairs),@"search_failures":@(pvpSearchFailures)};
}
