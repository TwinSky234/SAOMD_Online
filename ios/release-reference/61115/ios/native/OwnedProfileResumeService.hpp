#pragma once
#import "../backend/SAOBackendClient.h"
#import "../backend/SAOStartupLedger.h"
#include <cstdint>
extern "C" bool sao_request_owned_profile_resume(SAOBackendClient *,SAOStartupLedger *,const void *,std::uintptr_t,void *,std::uint64_t,
 BOOL(^)(void),BOOL(^)(std::uint64_t),BOOL(^)(NSDictionary *),SAOReply) noexcept;
