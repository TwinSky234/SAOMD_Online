#pragma once
#import "../backend/SAOBackendClient.h"
#include <cstdint>
@class SAOStartupLedger;
extern "C" void *sao_install_account_menu_runtime(void *interceptor,std::uintptr_t image,SAOBackendClient *client,BOOL(^current)(void),SAOStartupLedger *ledger);
extern "C" NSDictionary *sao_account_menu_runtime_status(void *runtime);
extern "C" BOOL sao_account_menu_adopt_verified_roster(void *runtime);
BOOL SAOHandleAccountMenuEvent(std::uintptr_t site);
