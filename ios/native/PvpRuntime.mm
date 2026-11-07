#include "PvpRuntime.h"
#include "ExternalAssetRuntime.h"
#include "NativeCallback.hpp"
#include "ScoutRoster.hpp"
#include "NativeValue.hpp"
#include "frida-gum.h"
#import <dispatch/dispatch.h>
#include <array>
#include <memory>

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
constexpr std::uint32_t fourthBulletOfBullets=460401;
constexpr std::uint32_t multiSelectionTag=0x32b;
unsigned pvpSelectionRestored=0,pvpSelectionUnavailable=0;
int pvpSelectionHook=-999;

void selectPeriodPanel(void *scene,std::uint32_t tag,std::uintptr_t context) {
 if(!NSThread.isMainThread||!scene||tag!=multiSelectionTag||
    saomd::scoutRead<std::uintptr_t>(scene,0)!=pvpImage+periodSceneVtable){
  originalSelectPanel(scene,tag,context);
  return;
 }
 const auto childForTag=reinterpret_cast<void *(*)(void *,std::uint32_t)>(pvpImage+0x9f57ac);
 auto child=childForTag(scene,tag);
 if(!child){
  // PeriodScene::init skips this child in the offline build. Reproduce only
  // its own create/hide/attach sequence and keep the other offline gates.
  try{
   auto state=reinterpret_cast<unsigned char *(*)()>(pvpImage+0x10b3c)();
   auto eventId=reinterpret_cast<std::uint32_t (*)(const void *)>(pvpImage+0x900c);
   if(state&&eventId(state+0x88)==fourthBulletOfBullets&&sao_original_pvp_selection_resources_ready()){
    auto selection=reinterpret_cast<void *(*)()>(pvpImage+0xab048)();
    if(selection&&saomd::scoutRead<std::uintptr_t>(selection,0)==pvpImage+multiSelectionVtable){
     reinterpret_cast<void (*)(void *,bool)>(pvpImage+0x9f5438)(selection,false);
     reinterpret_cast<void (*)(void *,void *,std::int32_t,std::uint32_t)>(pvpImage+0x9f612c)(scene,selection,700,tag);
     child=childForTag(scene,tag);
     if(child==selection)++pvpSelectionRestored;
    }
   }
  }catch(...){child=nullptr;}
 }
 if(!child||saomd::scoutRead<std::uintptr_t>(child,0)!=pvpImage+multiSelectionVtable){
  // The original function dereferences the target before deciding whether
  // to animate it. Keep the current panel when construction is unavailable.
  ++pvpSelectionUnavailable;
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
          @"selection_unavailable":@(pvpSelectionUnavailable)};
}
