#include <stdint.h>
#ifdef __OBJC__
#import <Foundation/Foundation.h>
#endif
#ifdef __cplusplus
extern "C" {
#endif
void sao_install_external_assets(void *interceptor,uintptr_t image);
#ifdef __OBJC__
NSDictionary *sao_external_assets_status(void);
#endif
#ifdef __cplusplus
}
#endif
