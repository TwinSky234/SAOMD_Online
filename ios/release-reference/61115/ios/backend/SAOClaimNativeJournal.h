#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Immutable per-request native application intent. No HTTP, native write,
// claim callback or account/formation reset occurs inside this journal.
@interface SAOClaimNativeJournal : NSObject
- (instancetype)initWithDirectory:(NSURL *)directory;
- (nullable NSDictionary *)readOwner:(NSString *)owner key:(NSString *)key error:(NSError **)error;
- (nullable NSDictionary *)prepareOwner:(NSString *)owner key:(NSString *)key kind:(NSString *)kind selection:(NSArray *)selection all:(BOOL)all receipt:(NSDictionary *)receipt before:(NSDictionary *)before error:(NSError **)error;
- (nullable NSString *)decision:(NSDictionary *)record observed:(NSDictionary *)observed error:(NSError **)error;
@end
NS_ASSUME_NONNULL_END
