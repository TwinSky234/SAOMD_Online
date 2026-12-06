#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
@interface SAOScoutJournal : NSObject
// Own metadata only. Constructors never charge, register or touch game saves.
- (instancetype)initWithDirectory:(NSURL *)directory;
// Separate file/contract. Never treats a zero-cost tutorial claim as a paid draw.
- (instancetype)initForTutorialWithDirectory:(NSURL *)directory;
- (nullable NSDictionary *)snapshotForOwner:(NSString *)owner error:(NSError **)error;
- (nullable NSDictionary *)prepareSelection:(NSDictionary *)selection before:(NSDictionary *)before
    nativeRoster:(NSArray *)native formationDigest:(NSString *)formation error:(NSError **)error;
- (nullable NSDictionary *)prepareTutorialBefore:(NSDictionary *)before nativeRoster:(NSArray *)native
    witness:(NSDictionary *)witness formationDigest:(NSString *)formation error:(NSError **)error;
- (BOOL)recordReceipt:(NSDictionary *)receipt owner:(NSString *)owner requestKey:(NSString *)key error:(NSError **)error;
- (BOOL)discardDeclinedMedalSelectionForOwner:(NSString *)owner requestKey:(NSString *)key error:(NSError **)error;
- (BOOL)recordTutorialReceipt:(NSDictionary *)receipt transportKey:(NSString *)transportKey
    owner:(NSString *)owner requestKey:(NSString *)key error:(NSError **)error;
- (BOOL)recordHydratedProfile:(NSDictionary *)after nativeRoster:(NSArray *)native formationDigest:(NSString *)formation
    owner:(NSString *)owner requestKey:(NSString *)key error:(NSError **)error;
- (BOOL)acknowledgeNativeReceipt:(NSString *)drawID nativeRoster:(NSArray *)native formationDigest:(NSString *)formation
    owner:(NSString *)owner requestKey:(NSString *)key error:(NSError **)error;
@end
NS_ASSUME_NONNULL_END
