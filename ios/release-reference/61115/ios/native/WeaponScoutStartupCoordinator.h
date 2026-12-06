#import "../backend/SAOBackendClient.h"
#import "WeaponScoutCoordinator.h"
NS_ASSUME_NONNULL_BEGIN
typedef NSDictionary * _Nullable (^SAOReadWeaponCheckpoint)(void);
// Calls the original full-profile parser once and commits its complete native
// readback before returning the owned binding. Never invokes a Scout consumer.
typedef NSDictionary * _Nullable (^SAOLoadWeaponCheckpoint)(NSDictionary *projected,NSDictionary *transaction,NSDictionary *profile);
typedef BOOL (^SAOVerifyWeaponCheckpoint)(NSDictionary *expected,NSDictionary *profile);
@interface SAOWeaponScoutStartupCoordinator : NSObject
- (void)resumeWithClient:(SAOBackendClient *)client readCheckpoint:(SAOReadWeaponCheckpoint)readCheckpoint
    load:(SAOLoadWeaponCheckpoint)load readWitness:(SAOReadWeaponWitness)readWitness
    verifyCheckpoint:(SAOVerifyWeaponCheckpoint)verify completion:(SAOReply)completion;
@end
NS_ASSUME_NONNULL_END
