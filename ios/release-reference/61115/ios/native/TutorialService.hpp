#pragma once
#import "../backend/SAOStartupLedger.h"
#include "NativeValue.hpp"
#include <functional>
namespace saomd {
struct TutorialAllData {NativeValueVector tutorials,released;std::int32_t follow=0;bool evaluation=false;};
static_assert(sizeof(TutorialAllData)==56);
static_assert(offsetof(TutorialAllData,follow)==48);
using TutorialAllReply=std::function<void(const TutorialAllData &,bool,const std::string &)>;
using TutorialProgressReply=std::function<void(const NativeValueVector &,bool)>;
}
extern "C" bool sao_deliver_original_tutorial_snapshot(SAOStartupLedger *,NSString *,const void *,std::uintptr_t) noexcept;
extern "C" bool sao_deliver_original_tutorial_progress(SAOStartupLedger *,NSString *,const void *,std::uintptr_t) noexcept;
// Called only from original start/clear driver entries, never a scene timer.
extern "C" bool sao_ack_original_tutorial_request(SAOStartupLedger *,NSString *,
    const saomd::NativeValueMap &,bool clearing,const void *,std::uintptr_t,BOOL (^ownerIsCurrent)(void),NSDictionary **diagnostic) noexcept;
