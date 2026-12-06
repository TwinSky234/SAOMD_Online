#import "ScoutNativeCoordinator.h"
#import "../backend/SAOScoutJournal.h"
#import "../backend/SAOStartupLedger.h"
NS_ASSUME_NONNULL_BEGIN
@interface SAOTutorialScoutCoordinator : NSObject
// Distinct tutorial journals; constructor performs no HTTP or game-save writes.
- (instancetype)initWithDirectory:(NSURL *)directory;
// Explicit original type4 draw only. Fresh enrollment + current native owner
// must be independently proven by the caller. A saved transaction can recover
// with nil before/mapping; its original before-witness is never replaced.
// checkpoint must save and read back the complete native profile before YES.
- (void)startWithClient:(SAOBackendClient *)client ledger:(SAOStartupLedger *)ledger
    before:(nullable NSDictionary *)before nativeBefore:(nullable NSArray *)native
    formationDigest:(NSString *)formation current:(BOOL(^)(void))current
    readWitness:(SAOReadScoutWitness)read apply:(SAOApplyScoutReceipt)apply
    checkpoint:(BOOL(^)(NSDictionary *profile))checkpoint completion:(SAOReply)completion;
@end
NS_ASSUME_NONNULL_END
