#pragma once
#import "../backend/SAOStartupFileMap.h"
#include <cstdint>
// Entry of original dialog-factory b2f978, from the two pinned StartScene
// callers only. The replacement is an original-ABI std::function<void()>.
// Keep handle through the factory call AND the pending resource callback.
// The dialog owns a cloned wrapper after factory return. current MUST verify
// active scene generation/owner without dereferencing a retired raw scene.
extern "C" void *sao_capture_startup_completion(SAOStartupLedger *ledger,NSString *owner,
    const void *container,std::uintptr_t image,std::uintptr_t returnAddress,BOOL(^current)(void),const void **replacement) noexcept;
extern "C" bool sao_startup_completion_resources_ready(void *handle,SAOStartupFileMap *files) noexcept;
// Cancel on scene exit/owner change before releasing the coordinator's handle.
// A late original event retains only an inert, cancelled gate.
extern "C" void sao_cancel_startup_completion(void *handle) noexcept;
extern "C" void sao_release_startup_completion(void *handle) noexcept;
