#pragma once
#import "../backend/SAOBackendClient.h"
#ifdef __cplusplus
extern "C" {
#endif
BOOL sao_present_free_shop(SAOBackendClient *client,BOOL(^current)(void),BOOL(^wallet)(NSInteger));
#ifdef __cplusplus
}
#endif
