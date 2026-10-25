#import "../backend/SAOStartupLedger.h"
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
// Original fetchTutorialAll response adapter. Only an independently proven
// fresh enrollment can use this; existing/native account data is never merged.
extern "C" bool sao_deliver_original_tutorial_snapshot(SAOStartupLedger *ledger,NSString *owner,
    const void *container,std::uintptr_t image) noexcept {
  if(!ledger||!container||!image||!NSThread.isMainThread)return false;
  try{
    NSDictionary *snapshot=[ledger snapshotForOwner:owner];if(!snapshot)return false;
    saomd::NativeCallback callback(container,reinterpret_cast<void *>(image+0x11b8788));
    auto data=saomd::nativeJSONMap(@{@"tutorial":snapshot[@"tutorial_ids"],@"released_function":@[],@"follow_count":@0,@"is_evaluation_enabled":@NO});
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
