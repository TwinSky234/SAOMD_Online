#import <Foundation/Foundation.h>
#import "../backend/SAOBackendClient.h"
#import "../backend/SAOStartupLedger.h"
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
// Explicit fresh-namespace startup activation. The ledger must ALREADY record
// the verified empty namespace (or its same-owner durable restart). This never
// observes/enrolls an existing save on behalf of the caller.
void *sao_install_startup_runtime(void *interceptor,uintptr_t image,SAOBackendClient *client,SAOStartupLedger *ledger);
BOOL sao_uninstall_startup_runtime(void *runtime);
NSDictionary *sao_startup_runtime_status(void *runtime);
BOOL sao_checkpoint_owned_party(void);
BOOL sao_read_startup_entry_policy(SAOReply completion);
#ifdef __cplusplus
}
#endif
