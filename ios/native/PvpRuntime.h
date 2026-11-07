#pragma once
#import <Foundation/Foundation.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif
void sao_install_pvp_runtime(void *interceptor,uintptr_t image);
NSDictionary *sao_pvp_runtime_status(void);
#ifdef __cplusplus
}
#endif
