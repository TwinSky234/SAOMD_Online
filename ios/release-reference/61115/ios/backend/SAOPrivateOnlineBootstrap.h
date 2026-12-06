#import "SAOBackendClient.h"
#import "SAOStartupLedger.h"
NS_ASSUME_NONNULL_BEGIN
#ifdef __cplusplus
extern "C" {
#endif
NSArray<NSString *> *SAORequiredPrivateOnlineHooks(void);
// Exact private pilot IDs, optionally followed by iloader's ten-character team suffix.
NSString * _Nullable SAOPrivateOnlineNamespace(NSString *bundle);
// The dedicated private app auto-enables by bundle identity; the diagnostic app
// remains disabled. An explicit Info override can disable a private pilot.
id _Nullable SAOPrivateOnlineConfiguration(NSDictionary *info,NSString *bundle);
NSString *SAOPrivateOnlinePolicy(id _Nullable config,NSString *bundle,NSArray *grafts,BOOL mainThread,BOOL imageMatches);
// No HTTP/registration or native save writes here. Installs only the startup
// dispatcher after explicit private-build opt-in and fresh/same-owner admission.
// Registration, if needed, is driven by the actual native startup action.
NSDictionary *SAOBootstrapPrivateOnline(NSDictionary *config,NSString *bundle,NSArray *grafts,BOOL imageMatches,
 id<SAOAccountVault> vault,NSURL *directory,NSDictionary *facts,SAOSend _Nullable sender,
 BOOL(^install)(SAOBackendClient *client,SAOStartupLedger *ledger));
#ifdef __cplusplus
}
#endif
NS_ASSUME_NONNULL_END
