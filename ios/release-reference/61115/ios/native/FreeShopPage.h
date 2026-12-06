#pragma once
#import "../backend/SAOBackendClient.h"

#ifdef __cplusplus
extern "C" {
#endif
void sao_run_free_checkout(SAOBackendClient *client, NSString *product,
                           BOOL(^current)(void), BOOL(^wallet)(NSInteger));
#ifdef __cplusplus
}
#endif
