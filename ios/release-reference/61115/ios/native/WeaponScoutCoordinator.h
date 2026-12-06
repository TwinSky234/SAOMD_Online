#import "../backend/SAOBackendClient.h"
NS_ASSUME_NONNULL_BEGIN
typedef NSDictionary * _Nullable (^SAOReadWeaponWitness)(void);
typedef BOOL (^SAOApplyWeaponReceipt)(NSDictionary *transaction);
typedef BOOL (^SAOCommitWeaponProfile)(NSDictionary *profile);
@interface SAOWeaponScoutCoordinator : NSObject
// Requires a durable existing request. Checkpoint commits and native reads are
// performed on main; backend/journal operations retain their own serial queue.
- (void)finishWithClient:(SAOBackendClient *)client readWitness:(SAOReadWeaponWitness)read
    apply:(SAOApplyWeaponReceipt)apply commit:(SAOCommitWeaponProfile)commit completion:(SAOReply)completion;
@end
NS_ASSUME_NONNULL_END
