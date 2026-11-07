#include "PvpRuntime.h"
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
 gum_interceptor_end_transaction(gum);
}

extern "C" NSDictionary *sao_pvp_runtime_status(void) {
 return @{@"hooks":@(pvpHooks),@"install_error":@(pvpHookError),
          @"unavailable_replies":@(pvpUnavailableReplies),@"rejected_callbacks":@(pvpRejectedCallbacks)};
}
