#pragma once
#import "../backend/SAOBackendClient.h"
#import "../backend/SAOStartupLedger.h"
#include <cstdint>
#include <string>
#include "StartupProfileDelivery.hpp"
// Fresh-owned startup fetchUserAll DRIVER action, before its callback expires.
// Uses the ORIGINAL cache-loading delegate, then overlays confirmed name/rank
// on its transient UserInfo. Its complete party/inventory/title payload is
// forwarded unchanged; no incomplete backend snapshot replaces those records.
// Does not change a numeric UID or synthesize backend character ownership.
// An already hydrated, exact owned roster can instead produce a durable binding
// after the original consumer returns; only that proof may activate Photon.
// Success reports native-startup-user-info-overlay, with ownership/UID binding
// false unless the original consumer readback proves full native ownership;
// the backend profile's complete flag is never native proof.
extern "C" bool sao_request_original_startup_profile(SAOBackendClient *client,SAOStartupLedger *ledger,
    const void *container,std::uintptr_t image,void *driver,const std::string *prefix,
    const std::string *userKey,std::uint64_t uid,saomd::StartupProfileDelegate originalDelegate,
    BOOL(^current)(void),BOOL(^activateCoop)(NSDictionary *binding),SAOReply completion) noexcept;
