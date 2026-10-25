#pragma once
#import <Foundation/Foundation.h>
#include <cstdint>
#import "ScoutNativeCoordinator.h"
// Capture ON ENTRY to the original driver, before any asynchronous HTTP work.
// All handle use/destruction remains on the main/render thread. The original
// callback container may expire after capture; the handle owns a native clone.
extern "C" void *sao_capture_original_scout_draw(const void *container,std::uintptr_t image) noexcept;
extern "C" void sao_release_original_scout_draw(void *handle) noexcept;
extern "C" NSDictionary *sao_read_captured_scout_witness(void *handle,NSString *formationDigest) noexcept;
extern "C" bool sao_deliver_captured_scout_draw(void *handle,NSDictionary *receipt,NSDictionary *selection,
    NSDictionary *before,NSDictionary *after,NSArray *nativeBefore,NSArray *nativeAfter) noexcept;
// Takes ownership of handle on the main thread. formationRead must return a
// verified CURRENT native formation digest, not a saved constant. No bridge
// observation hook calls this entry; driver activation remains separately gated.
extern "C" void sao_resume_captured_scout_draw(void *handle,SAOBackendClient *client,SAOScoutNativeJournal *journal,
    NSArray *mapping,NSString *(^formationRead)(void),SAOReply completion) noexcept;
