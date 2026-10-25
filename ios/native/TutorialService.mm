#import "../backend/SAOStartupLedger.h"
#import "../backend/SAOStartupCallbacks.h"
#import "../backend/SAOTutorialState.h"
#include "NativeCallback.hpp"
#include "NativeJSON.hpp"
#include <functional>
namespace {
struct TutorialAllData {saomd::NativeValueVector tutorials,released;std::int32_t follow=0;bool evaluation=false;};
static_assert(sizeof(TutorialAllData)==56);
static_assert(offsetof(TutorialAllData,follow)==48);
struct TutorialHTTPClosure {void *unused=nullptr,*driver=nullptr;
  std::function<void(const TutorialAllData &,bool,const std::string &)> completion;};
static_assert(sizeof(TutorialHTTPClosure)==48);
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
