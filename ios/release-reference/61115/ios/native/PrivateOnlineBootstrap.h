#import <Foundation/Foundation.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
void sao_bootstrap_private_online(void *interceptor,uintptr_t image,NSArray *grafts);
NSDictionary *sao_private_online_bootstrap_status(void);
#ifdef __cplusplus
}
#endif
