#pragma once
#import "../backend/SAOBackendClient.h"
#import "../backend/SAOStartupLedger.h"
#include <cstdint>
extern "C" bool sao_save_original_startup_name_guarded(SAOBackendClient *client,SAOStartupLedger *ledger,NSString *owner,
    const void *container,std::uintptr_t image,BOOL(^current)(void),void(^completion)(BOOL,NSError *)) noexcept;
