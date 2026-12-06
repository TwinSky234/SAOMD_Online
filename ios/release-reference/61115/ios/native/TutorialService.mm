#import "../backend/SAOStartupLedger.h"
#import "../backend/SAOStartupCallbacks.h"
#import "../backend/SAOTutorialState.h"
#include "NativeCallback.hpp"
#include "NativeJSON.hpp"
#include "TutorialService.hpp"
#include "ScoutRoster.hpp"
#include "frida-gum.h"
#include <functional>
#include <memory>
namespace {
using saomd::TutorialAllData;
struct TutorialHTTPClosure {void *unused=nullptr,*driver=nullptr;
  std::function<void(const TutorialAllData &,bool,const std::string &)> completion;};
static_assert(sizeof(TutorialHTTPClosure)==48);

bool isStatusUpAnimationClear(std::uintptr_t image) {
#if defined(__aarch64__) || defined(__arm64__)
    auto invocation=gum_interceptor_get_current_invocation();
    if(!invocation||
       reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(invocation))!=image+0x41083c)
      return false;
    auto cpu=invocation->cpu_context;
    // GameApi::clearTutorial establishes this frame before calling the driver.
    // The native tutorial manager tail-calls GameApi, retaining the animation
    // completion caller's link register and requiring no stack walk.
    if(!cpu||!cpu->sp||cpu->fp<cpu->sp||cpu->fp-cpu->sp!=0x90)return false;
    return saomd::scoutRead<std::uintptr_t>(reinterpret_cast<const void *>(cpu->fp),8)==image+0x23b98c;
#else
    (void)image;
    return false;
#endif
}
}
// fetchUserTutorialProgress clears its in-memory cache before copying this
// vector. Rehydrate the saved original records, never an unconditional empty
// response (which caused the repeated Scout guide on Android).
extern "C" bool sao_deliver_original_tutorial_progress(SAOStartupLedger *ledger,NSString *owner,
    const void *container,std::uintptr_t image) noexcept {
  if(!ledger||!container||!image||!NSThread.isMainThread)return false;
  try{
    NSDictionary *snapshot=[ledger snapshotForOwner:owner];if(!snapshot)return false;
    saomd::NativeCallback callback(container,reinterpret_cast<void *>(image+0x11baf28));
    auto data=saomd::nativeJSONMap(@{@"rows":snapshot[@"tutorial_progress"]?:@[]});
    const auto &rows=data.asMap().at("rows").asVector();
    callback.invoke<const saomd::NativeValueVector &,bool>(rows,true);return true;
  }catch(...){return false;}
}
// Start/clear use the verified bool,ResponseValue callback. Save first, then
// notify the original UI. Unknown callbacks (including step callers not yet
// identified) are rejected without writing either ledger or original saves.
extern "C" bool sao_ack_original_tutorial_transition(SAOStartupLedger *ledger,NSString *owner,
    NSDictionary *progress,NSDictionary *verifiedVersions,bool clearing,
    const void *container,std::uintptr_t image) noexcept {
  if(!ledger||!container||!image||!NSThread.isMainThread)return false;
  try{
    saomd::NativeCallback callback(container,reinterpret_cast<void *>(image+(clearing?0x11bb028:0x11bafa8)));
    if(![progress[@"clear_state"] isEqual:(clearing?@1:@0)])return false;
    if(!clearing){void *original=nullptr;std::uint32_t type=0,version=0;
      std::memcpy(&original,static_cast<const unsigned char *>(container)+24,8);
      std::memcpy(&type,static_cast<const unsigned char *>(original)+0x10,4);
      std::memcpy(&version,static_cast<const unsigned char *>(original)+0x14,4);
      if(![progress[@"tutorial_type"] isEqual:@(type)]||![progress[@"tutorial_version"] isEqual:@(version)]||![progress[@"step"] isEqual:@0])return false;
    }
    NSError *error=nil;bool saved=[ledger recordOriginalProgress:progress owner:owner verifiedVersions:verifiedVersions error:&error];
    callback.invoke<bool,std::int32_t>(saved,saved?200:-1);return saved;
  }catch(...){return false;}
}
extern "C" bool sao_ack_original_tutorial_request(SAOStartupLedger *ledger,NSString *owner,
    const saomd::NativeValueMap &body,bool clearing,const void *container,std::uintptr_t image,
    BOOL (^ownerIsCurrent)(void),NSDictionary **diagnostic) noexcept {
  NSMutableDictionary *trace=[@{@"operation":clearing?@"clear":@"start",@"saved":@NO} mutableCopy];
  auto reject=[&](NSString *reason){trace[@"reason"]=reason;if(diagnostic)*diagnostic=[trace copy];return false;};
  if(!NSThread.isMainThread||!ledger||!owner||!container||!image)return reject(@"invalid-runtime-context");
  try{
    NSDictionary *state=[ledger snapshotForOwner:owner];
    if(![state[@"original_flow_revision"]isEqual:@1]||![state[@"phase"]isEqual:@"ACCOUNT_BOUND"])return reject(@"inactive-original-enrollment");
    NSDictionary *request=saomd::nativeJSONDictionary(body);
    auto number=[](id n){return [n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&
      [n doubleValue]==[n longLongValue]&&[n longLongValue]>=0&&[n longLongValue]<=INT32_MAX;};
    NSNumber *type=request[@"tutorial_type"],*value=request[clearing?@"step":@"tutorial_version"];
    if(request.count!=2||!number(type)||type.intValue<1||type.intValue>19||!number(value))return reject(@"invalid-original-request");
    trace[@"type"]=type;trace[clearing?@"step":@"version"]=value;
    const void *target=saomd::scoutRead<const void *>(container,24);
    if(!target||saomd::scoutRead<std::uintptr_t>(target,0)!=image+(clearing?0x11bb028:0x11bafa8))return reject(@"unexpected-native-callback");
    const void *api=saomd::scoutRead<const void *>(target,8);
    if(!api||reinterpret_cast<void *(*)()>(image+0x3fbe0c)()!=api)return reject(@"native-profile-mismatch");
    NSNumber *version=nil;
    if(clearing){
      // Clear carries type+step, not version. Use only the version saved by
      // that original guide's preceding start request, never guess version1.
      for(NSDictionary *row in state[@"tutorial_progress"])if([row[@"tutorial_type"]isEqual:type]){version=row[@"tutorial_version"];break;}
      if(!version)return reject(@"missing-original-start");
    }else{
      // GameApi captures the same type/version in this exact callback. That
      // independent native witness prevents acknowledging a substituted body.
      if(saomd::scoutRead<std::uint32_t>(target,0x10)!=type.unsignedIntValue||
         saomd::scoutRead<std::uint32_t>(target,0x14)!=value.unsignedIntValue)return reject(@"captured-start-mismatch");
      version=value;
    }
    saomd::NativeCallback callback(container,reinterpret_cast<void *>(image+(clearing?0x11bb028:0x11bafa8)));
    const bool statusUpClear=clearing&&isStatusUpAnimationClear(image);
    const bool deferReply=clearing&&ownerIsCurrent&&(statusUpClear||[type isEqual:@9]);
    auto deferred=deferReply?std::make_shared<saomd::NativeCallback>(std::move(callback)):nullptr;
    NSError *error=nil;
    BOOL saved=[ledger recordOriginalProgress:
      @{@"tutorial_type":type,@"tutorial_version":version,@"step":clearing?value:@0,@"clear_state":clearing?@1:@0}
      owner:owner verifiedVersions:@{type:version} error:&error];
    trace[@"version"]=version;trace[@"saved"]=@(saved);
    trace[@"reason"]=saved?@"saved":(error?@"durable-write-failed":@"progress-transition-rejected");
    if(error){trace[@"error_domain"]=error.domain;trace[@"error_code"]=@(error.code);}
    if(saved&&deferred){
      // Status Up disables the widget tree after dispatching this clear. Its
      // original success listener enables the Close button and shows the hand.
      // Deliver after the current animation callback has finished that reset.
      trace[@"reply_timing"]=@"after-animation";
      trace[@"status_up_animation_caller"]=@(statusUpClear);
      NSString *enrollment=state[@"enrollment"];
      dispatch_async(dispatch_get_main_queue(),^{
        @try{try{
          if(!ownerIsCurrent()||reinterpret_cast<void *(*)()>(image+0x3fbe0c)()!=api)return;
          auto current=[ledger snapshotForOwner:owner];
          if(![current[@"enrollment"]isEqual:enrollment]||![current[@"tutorial_ids"]containsObject:type])return;
          deferred->invoke<bool,std::int32_t>(true,200);
        }catch(...){}}@catch(NSException *){}
      });
    }else{
      (deferred?*deferred:callback).invoke<bool,std::int32_t>(saved,saved?200:-1);
    }
    if(diagnostic)*diagnostic=[trace copy];
    return true; // Successful deferred replies are queued only after durable save.
  }catch(...){return reject(@"native-callback-exception");}
}
// Original fetchTutorialAll response adapter. Only an independently proven
// fresh enrollment can use this; existing/native account data is never merged.
extern "C" bool sao_deliver_original_tutorial_snapshot(SAOStartupLedger *ledger,NSString *owner,
    const void *container,std::uintptr_t image) noexcept {
  if(!ledger||!container||!image||!NSThread.isMainThread)return false;
  try{
    NSDictionary *snapshot=[ledger snapshotForOwner:owner];if(!snapshot)return false;
    NSArray *records=SAOOriginalTutorialRows(snapshot);if(!records)return false;
    saomd::NativeCallback callback(container,reinterpret_cast<void *>(image+0x11b8788));
    auto data=saomd::nativeJSONMap(@{@"tutorial":records,@"released_function":@[],@"follow_count":@0,@"is_evaluation_enabled":@NO});
    TutorialHTTPClosure closure;bool called=false;
    closure.completion=[&](const TutorialAllData &state,bool ok,const std::string &message){
      if(called)throw std::runtime_error("Duplicate tutorial snapshot callback");called=true;
      callback.invoke<const TutorialAllData &,bool,const std::string &>(state,ok,message);
    };
    const std::int32_t response=200;
    using Parser=void(*)(void *,void *,const saomd::NativeValueMap *,const std::int32_t *);
    reinterpret_cast<Parser>(image+0x5a9268)(&closure,nullptr,&data.asMap(),&response);
    return called;
  }catch(...){return false;}
}
