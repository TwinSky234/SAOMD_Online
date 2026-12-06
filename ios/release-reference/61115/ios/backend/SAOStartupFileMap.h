#import "SAOStartupResources.h"
NS_ASSUME_NONNULL_BEGIN
// Maps only the pinned startup UI subset, never a release manifest or save path.
@interface SAOStartupFileMap:NSObject
- (nullable instancetype)initWithResult:(NSDictionary *)result bundleDirectory:(NSURL *)bundle cacheDirectory:(NSURL *)cache
    owner:(NSString *)owner ledger:(SAOStartupLedger *)ledger ownerIsCurrent:(BOOL(^)(void))current;
- (nullable NSString *)pathForOriginalName:(NSString *)name;
@end
NS_ASSUME_NONNULL_END
