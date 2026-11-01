#include <stdint.h>
#ifdef __OBJC__
#import <Foundation/Foundation.h>
@class SAOStartupLedger;
#endif
#ifdef __cplusplus
extern "C" {
#endif
void sao_install_external_assets(void *interceptor,uintptr_t image);
#ifdef __OBJC__
NSDictionary *sao_external_assets_status(void);
void sao_prepare_scout_resources(void (^completion)(BOOL ready));
BOOL sao_scout_resources_ready(void);
NSString *sao_original_startup_resource_path(NSString *logical);
// Only the independently verified first-profile import calls this barrier.
// Returning accounts are not enrolled/reset by resource preparation.
void sao_prepare_fresh_startup_ui(SAOStartupLedger *ledger,NSString *owner,
    BOOL (^current)(void),void (^completion)(BOOL ready,NSError *error));
#endif
#ifdef __cplusplus
}
#endif
