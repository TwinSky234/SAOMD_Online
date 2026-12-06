#import <Foundation/Foundation.h>
// Separate from first-clear/trophy queues: repeating a quest is a new run.
@interface SAOQuestRankJournal:NSObject
- (instancetype)initWithURL:(NSURL *)file owner:(NSString *)owner;
- (NSDictionary *)beginQuest:(NSNumber *)quest difficulty:(NSNumber *)difficulty error:(NSError **)error;
- (NSDictionary *)beginQuest:(NSNumber *)quest difficulty:(NSNumber *)difficulty gameplayContext:(NSDictionary *)context error:(NSError **)error;
- (BOOL)observeSave:(NSDictionary *)save error:(NSError **)error;
- (BOOL)observeSave:(NSDictionary *)save nativeDrops:(NSArray<NSNumber *> *)drops error:(NSError **)error;
- (NSDictionary *)current:(NSError **)error;
- (NSDictionary *)completeQuest:(NSNumber *)quest difficulty:(NSNumber *)difficulty elapsed:(NSNumber *)elapsed error:(NSError **)error;
- (NSDictionary *)completeQuest:(NSNumber *)quest difficulty:(NSNumber *)difficulty elapsed:(NSNumber *)elapsed nativeDrops:(NSArray<NSNumber *> *)drops error:(NSError **)error;
- (NSDictionary *)completeQuest:(NSNumber *)quest difficulty:(NSNumber *)difficulty elapsed:(NSNumber *)elapsed nativeDrops:(NSArray<NSNumber *> *)drops eventID:(uint32_t)event eventPoints:(uint32_t)points error:(NSError **)error;
- (NSDictionary *)completeObservedClear:(NSString *)run error:(NSError **)error;
- (NSDictionary *)recoverInterruptedShadowyCastleClear:(NSError **)error;
- (NSArray *)pending:(NSError **)error;
- (NSArray *)pendingRanking:(NSError **)error;
- (BOOL)deliveredRanking:(NSString *)run error:(NSError **)error;
- (BOOL)delivered:(NSString *)run error:(NSError **)error;
- (BOOL)discardDeniedRun:(NSString *)run error:(NSError **)error;
@end
