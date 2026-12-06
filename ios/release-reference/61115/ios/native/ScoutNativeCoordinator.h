#import "../backend/SAOScoutNativeJournal.h"
#import "../backend/SAOBackendClient.h"
NS_ASSUME_NONNULL_BEGIN
typedef NSDictionary * _Nullable (^SAOReadScoutWitness)(void);
typedef BOOL (^SAOApplyScoutReceipt)(NSDictionary *transaction,NSDictionary *profile,NSArray *mapping);
typedef NSArray * _Nullable (^SAOScoutMapping)(NSDictionary *transaction,NSDictionary *profile);
@interface SAOScoutNativeCoordinator : NSObject
// Commit verified native ownership/checkpoint before marking a receipt delivered.
@property(copy,nullable) BOOL (^profileReady)(NSDictionary *profile);
- (instancetype)initWithJournal:(SAOScoutNativeJournal *)journal;
- (nullable NSDictionary *)applySavedTransaction:(NSDictionary *)transaction profile:(NSDictionary *)profile mapping:(NSArray *)mapping
    readWitness:(SAOReadScoutWitness)read apply:(SAOApplyScoutReceipt)apply error:(NSError **)error;
// Explicit Scout recovery only. Does not prepare/register a player or select a
// banner; recoverScout submits only an already-journaled REQUESTED operation.
- (void)finishWithClient:(SAOBackendClient *)client mapping:(NSArray *)mapping readWitness:(SAOReadScoutWitness)read
    apply:(SAOApplyScoutReceipt)apply completion:(SAOReply)completion;
// A new draw's characters are unknown until the saved receipt/profile arrives.
// Resolve from that transaction's original mapping, never the current roster.
- (void)finishWithClient:(SAOBackendClient *)client mappingForTransaction:(SAOScoutMapping)mapping
    readWitness:(SAOReadScoutWitness)read apply:(SAOApplyScoutReceipt)apply completion:(SAOReply)completion;
@end
NS_ASSUME_NONNULL_END
