#pragma once
#import "../backend/SAOBackendClient.h"
#include <stdint.h>
extern "C" void *sao_install_skill_runtime(void *gum,uintptr_t image,SAOBackendClient *client,BOOL(^current)(void));
extern "C" NSDictionary *sao_skill_runtime_status(void *runtime);
