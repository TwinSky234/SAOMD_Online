#import <Foundation/Foundation.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
BOOL sao_present_public_notice_page(void);
BOOL sao_present_event_notice_page(uint32_t eventID, BOOL rewards);
#ifdef __cplusplus
}
#endif
