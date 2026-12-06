#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Persists only an already observed owned/native binding. It cannot import an
// offline roster, change a numeric UID, restore a formation or create a player.
@interface SAOStartupOwnedBinding : NSObject
- (instancetype)initWithURL:(NSURL *)file;
- (nullable NSDictionary *)confirmProfile:(NSDictionary *)profile identity:(NSDictionary *)identity
    owner:(NSDictionary *)owner enrollment:(NSString *)enrollment nativeRoster:(NSArray *)roster
    formation:(NSDictionary *)formation error:(NSError **)error;
// Used for a verified transfer whose destination has no prior binding.
- (nullable NSDictionary *)confirmProfile:(NSDictionary *)profile identity:(NSDictionary *)identity
    owner:(NSDictionary *)owner enrollment:(NSString *)enrollment nativeRoster:(NSArray *)roster
    formation:(NSDictionary *)formation transferMapping:(nullable NSArray *)transferMapping error:(NSError **)error;
@end
NS_ASSUME_NONNULL_END
