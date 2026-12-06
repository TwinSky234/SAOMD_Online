#pragma once
#import "../backend/SAOBackendClient.h"
#import "../backend/SAOStartupLedger.h"
#include <cstdint>
// Captures the ORIGINAL callback before HTTP. First pristine fresh enrollment
// only; refuses consumed first-import markers until a full resume checkpoint is
// available. before checks the original UID; adopted checks the validated wire
// UID AFTER the original consumer has adopted the supplied owned models.
extern "C" bool sao_request_fresh_owned_profile(SAOBackendClient *client,SAOStartupLedger *ledger,const void *container,
 std::uintptr_t image,void *driver,std::uint64_t initialUID,BOOL(^before)(void),BOOL(^adopted)(std::uint64_t),
 BOOL(^activateCoop)(NSDictionary *),SAOReply completion) noexcept;
