#pragma once
#import <Foundation/Foundation.h>
#include <cstdint>
#import "ScoutNativeCoordinator.h"
@class SAOStartupLedger;
extern "C" bool sao_request_original_tutorial_scout(SAOBackendClient *,SAOStartupLedger *,const void *,std::uintptr_t,
 BOOL(^current)(void),BOOL(^resources)(NSDictionary *),SAOReply) noexcept;
extern "C" void sao_set_scout_profile_commit(BOOL(^commit)(NSDictionary *profile));
extern "C" bool sao_fail_original_scout_draw(const void *container,std::uintptr_t image) noexcept;
struct SAOOriginalScoutDrawHeader {std::uint32_t banner,count,route;};
// Read the verified native GameApi callback at the original driver's entry.
// This does not retain the UI, call the callback or submit a draw.
extern "C" bool sao_original_scout_draw_header(const void *container,std::uintptr_t image,
    SAOOriginalScoutDrawHeader *header) noexcept;
// Capture ON ENTRY to the original driver, before any asynchronous HTTP work.
// All handle use/destruction remains on the main/render thread. The original
// callback container may expire after capture; the handle owns a native clone.
extern "C" void *sao_capture_original_scout_draw(const void *container,std::uintptr_t image) noexcept;
// Separate original type4/id4005 single-draw adapter. These entries perform no
// HTTP, grant or request routing; a fresh-owner durable coordinator is required.
extern "C" void *sao_capture_original_tutorial_scout_draw(const void *container,std::uintptr_t image) noexcept;
extern "C" bool sao_deliver_captured_tutorial_scout_draw(void *handle,NSDictionary *receipt,
    NSDictionary *before,NSDictionary *after,NSArray *nativeBefore,NSArray *nativeAfter) noexcept;
extern "C" void sao_release_original_scout_draw(void *handle) noexcept;
extern "C" NSDictionary *sao_read_captured_scout_witness(void *handle,NSString *formationDigest) noexcept;
extern "C" bool sao_deliver_captured_scout_draw(void *handle,NSDictionary *receipt,NSDictionary *selection,
    NSDictionary *before,NSDictionary *after,NSArray *nativeBefore,NSArray *nativeAfter) noexcept;
// Takes ownership of handle on the main thread. formationRead must return a
// verified CURRENT native formation digest, not a saved constant. No bridge
// observation hook calls this entry; driver activation remains separately gated.
extern "C" void sao_resume_captured_scout_draw(void *handle,SAOBackendClient *client,SAOScoutNativeJournal *journal,
    NSArray *mapping,NSString *(^formationRead)(void),SAOReply completion) noexcept;
// Explicit native draw action: capture first, fetch authenticated catalogue and
// profile, preflight all pool resources, persist request, then submit/recover and
// deliver. current must identify the same native scene/request generation.
extern "C" bool sao_request_original_scout_draw(SAOBackendClient *client,SAOScoutNativeJournal *journal,
    const void *container,std::uintptr_t image,std::uint32_t event,bool recordCrystalsOnly,
    BOOL(^current)(void),BOOL(^resourcesReady)(NSDictionary *selection),SAOReply completion) noexcept;
struct SAOSelectedCharacterCrystalDraw {std::uint32_t eventID,masterID,catalogBanner;};
// A stock selectable campaign can present one native banner for several
// independently scoped, deterministic Scout quotes.
extern "C" bool sao_request_original_selected_character_crystal_draw(SAOBackendClient *client,SAOScoutNativeJournal *journal,
    const void *container,std::uintptr_t image,SAOSelectedCharacterCrystalDraw choice,
    BOOL(^current)(void),BOOL(^resourcesReady)(NSDictionary *selection),SAOReply completion) noexcept;
