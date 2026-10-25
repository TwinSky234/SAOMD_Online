#import "../backend/SAOScoutNativeJournal.h"
#import "../backend/SAOBackendClient.h"
NS_ASSUME_NONNULL_BEGIN
typedef NSDictionary * _Nullable (^SAOReadScoutWitness)(void);
typedef BOOL (^SAOApplyScoutReceipt)(NSDictionary *transaction,NSDictionary *profile,NSArray *mapping);
@interface SAOScoutNativeCoordinator : NSObject
- (instancetype)initWithJournal:(SAOScoutNativeJournal *)journal;
- (nullable NSDictionary *)applySavedTransaction:(NSDictionary *)transaction profile:(NSDictionary *)profile mapping:(NSArray *)mapping
    readWitness:(SAOReadScoutWitness)read apply:(SAOApplyScoutReceipt)apply error:(NSError **)error;
// Explicit Scout recovery only. Does not prepare/register a player or select a
// banner; recoverScout submits only an already-journaled REQUESTED operation.
- (void)finishWithClient:(SAOBackendClient *)client mapping:(NSArray *)mapping readWitness:(SAOReadScoutWitness)read
    apply:(SAOApplyScoutReceipt)apply completion:(SAOReply)completion;
@end
NS_ASSUME_NONNULL_END
