#pragma once
#import "../backend/SAOStartupResources.h"
#include <cstdint>
// Original DownloadLayer entry/exit hooks own the active scene generation.
// All scene calls are main-thread only; progress must come from real transfers.
extern "C" void *sao_create_download_screen(std::uintptr_t image) noexcept;
extern "C" void sao_destroy_download_screen(void *screen) noexcept;
extern "C" std::uint64_t sao_download_screen_entered(void *screen,void *layer) noexcept;
// Enrollment can bind after onEnter. Adopt only the still-registered original
// callback; onExit clears that callback before any subsequent transfer.
extern "C" std::uint64_t sao_download_screen_bind_registered(void *screen,std::uintptr_t image) noexcept;
extern "C" bool sao_download_screen_leaving(void *screen,void *layer) noexcept;
extern "C" bool sao_download_screen_progress(void *screen,std::uint64_t token,NSDictionary *progress) noexcept;
// A live feature can show the original DownloadUI without starting the
// retired CDN protocol or replacing the active scene.
extern "C" void *sao_open_download_progress(std::uintptr_t image) noexcept;
extern "C" bool sao_update_download_progress(std::uintptr_t image,void *ui,NSDictionary *progress) noexcept;
extern "C" void sao_close_download_progress(std::uintptr_t image,void *ui) noexcept;
extern "C" void sao_show_original_download_tips(std::uintptr_t image) noexcept;
extern "C" void sao_hide_original_download_tips(std::uintptr_t image) noexcept;
extern "C" bool sao_prepare_original_startup_resources(void *screen,std::uint64_t token,SAOStartupResources *resources,
    NSString *owner,SAOStartupLedger *ledger,BOOL (^ownerIsCurrent)(void),
    void (^completion)(NSDictionary *,NSError *)) noexcept;
