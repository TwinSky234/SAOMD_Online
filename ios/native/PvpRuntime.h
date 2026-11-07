#pragma once
#import <Foundation/Foundation.h>
#include <stdint.h>
@class SAOBackendClient;

#ifdef __cplusplus
extern "C" {
#endif
void sao_install_pvp_runtime(void *interceptor,uintptr_t image);
void sao_bind_pvp_backend(SAOBackendClient *client);
NSDictionary *sao_pvp_runtime_status(void);
#ifdef __cplusplus
}
#endif
