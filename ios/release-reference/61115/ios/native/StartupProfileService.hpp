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
// The separate empty/fresh branch calls FreshOwnedProfileService, which imports
// only the confirmed pristine starter through the original full parser, after
// saving an import intent. It binds that new owner's numeric UID. A consumed
// import marker cannot serve as a full save/resume snapshot. Existing profiles
// continue through the preservation checks below, never the fresh branch.
// The incoming roster is checked BEFORE adoption. An already hydrated, exact
// owned roster can produce a durable binding at the original consumer's success
// event, before its scene callback constructs the Town SDK. activateCoop must
// install/refresh the private runtime at that point; later completion is status
// only. Rejected transient pointees are released only after excluding live API
// ownership; a throwing scene does not transfer them back to the adapter.
// Success reports native-startup-user-info-overlay, with ownership/UID binding
// false unless the original consumer readback proves full native ownership;
// the backend profile's complete flag is never native proof.
extern "C" bool sao_request_original_startup_profile(SAOBackendClient *client,SAOStartupLedger *ledger,
    const void *container,std::uintptr_t image,void *driver,const std::string *prefix,
    const std::string *userKey,std::uint64_t uid,saomd::StartupProfileDelegate originalDelegate,
    BOOL(^current)(void),BOOL(^adoptedCurrent)(std::uint64_t wireUID),BOOL(^activateCoop)(NSDictionary *binding),SAOReply completion) noexcept;
