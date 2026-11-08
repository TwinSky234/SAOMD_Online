#import <Foundation/Foundation.h>
#include <stdint.h>
#ifdef __OBJC__
@class SAOBackendClient;
#endif
#ifdef __cplusplus
extern "C" {
#endif
BOOL sao_present_public_notice_page(void);
BOOL sao_present_event_notice_page(uint32_t eventID, BOOL rewards);
BOOL sao_present_ranked_event_notice(uint32_t eventID, SAOBackendClient *client);
BOOL sao_present_event_ranking(uint32_t eventID, SAOBackendClient *client);
#ifdef __cplusplus
}
#endif
