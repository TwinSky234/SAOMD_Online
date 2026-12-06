#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Own bootstrap intent only, never a saved-party restore. IMPORTING/DELIVERED
// may NOT replay the initial party on a cold restart. A full resume checkpoint
// is a different contract and must preserve later account/formation changes.
@interface SAOFreshOwnedImportJournal : NSObject
- (nullable instancetype)initWithURL:(NSURL *)file error:(NSError **)error;
- (BOOL)prepareOwner:(NSDictionary *)owner enrollment:(NSString *)enrollment identity:(NSDictionary *)identity payload:(NSDictionary *)payload error:(NSError **)error;
- (BOOL)beginDeliveryForOwner:(NSDictionary *)owner enrollment:(NSString *)enrollment error:(NSError **)error;
- (BOOL)deliveredForOwner:(NSDictionary *)owner enrollment:(NSString *)enrollment error:(NSError **)error;
- (nullable NSString *)phase;
@end
NS_ASSUME_NONNULL_END
