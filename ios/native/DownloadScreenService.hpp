#pragma once
#import "../backend/SAOStartupResources.h"
#include <cstdint>
// Inactive until exact DownloadLayer enter/exit hooks and startup dispatch are
// installed together. All scene calls are main-thread only.
extern "C" void *sao_create_download_screen(std::uintptr_t image) noexcept;
extern "C" void sao_destroy_download_screen(void *screen) noexcept;
extern "C" std::uint64_t sao_download_screen_entered(void *screen,void *layer) noexcept;
extern "C" bool sao_download_screen_leaving(void *screen,void *layer) noexcept;
extern "C" bool sao_prepare_original_startup_resources(void *screen,std::uint64_t token,SAOStartupResources *resources,
    NSString *owner,SAOStartupLedger *ledger,BOOL (^ownerIsCurrent)(void),
    void (^completion)(NSDictionary *,NSError *)) noexcept;
