#pragma once
#import "../backend/SAOBackendClient.h"
#import "../backend/SAOStartupLedger.h"
#include <cstdint>
// Only the actual registration driver dispatcher may initiate this operation.
// The ledger must already belong to a verified fresh app namespace; no scene
// observer, constructor or existing-save path enrolls a player through it.
extern "C" bool sao_register_original_fresh_player(SAOBackendClient *client,SAOStartupLedger *ledger,
    const void *container,std::uintptr_t image,BOOL(^current)(void),SAOReply completion) noexcept;
