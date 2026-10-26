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
// Does not bind a numeric wire UID or hydrate backend character ownership.
// Success reports native-startup-user-info-overlay, with ownership/UID binding
// explicitly false; the backend profile's complete flag is never native proof.
extern "C" bool sao_request_original_startup_profile(SAOBackendClient *client,SAOStartupLedger *ledger,
    const void *container,std::uintptr_t image,void *driver,const std::string *prefix,
    const std::string *userKey,std::uint64_t uid,saomd::StartupProfileDelegate originalDelegate,
    BOOL(^current)(void),SAOReply completion) noexcept;
