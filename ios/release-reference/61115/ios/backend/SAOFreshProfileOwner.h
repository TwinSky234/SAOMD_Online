#import "SAOBackendClient.h"
#import "SAOStartupLedger.h"
NS_ASSUME_NONNULL_BEGIN
#ifdef __cplusplus
extern "C" {
#endif
// Native startup may skip the offline APK's registration driver. This explicit
// profile action completes the SAME fresh enrollment before owned-profile HTTP.
// No constructor, general scene observer or existing-save import calls this.
void SAOEnsureFreshProfileOwner(SAOBackendClient *client,SAOStartupLedger *ledger,BOOL(^current)(void),SAOReply completion);
#ifdef __cplusplus
}
#endif
NS_ASSUME_NONNULL_END
