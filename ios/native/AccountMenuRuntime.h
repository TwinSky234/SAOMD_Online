#pragma once
#import "../backend/SAOBackendClient.h"
#include <cstdint>
extern "C" void *sao_install_account_menu_runtime(void *interceptor,std::uintptr_t image,SAOBackendClient *client,BOOL(^current)(void));
extern "C" NSDictionary *sao_account_menu_runtime_status(void *runtime);
