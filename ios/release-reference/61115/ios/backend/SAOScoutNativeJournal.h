#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Separate native-application intent. Never posts a draw, changes a roster,
// restores a formation or acknowledges the backend Scout journal by itself.
@interface SAOScoutNativeJournal : NSObject
- (instancetype)initWithDirectory:(NSURL *)directory;
- (instancetype)initForTutorialWithDirectory:(NSURL *)directory;
- (nullable NSDictionary *)prepareTransaction:(NSDictionary *)transaction profile:(NSDictionary *)after
    nativeMapping:(NSArray *)mapping observed:(NSDictionary *)before error:(NSError **)error;
// "apply" only for an exact before witness; "confirm" for exact expected after.
// Any partial/foreign state is an error and must NOT replay the native callback.
- (nullable NSString *)decisionForOwner:(NSString *)owner requestKey:(NSString *)key
    observed:(NSDictionary *)observed error:(NSError **)error;
- (BOOL)confirmForOwner:(NSString *)owner requestKey:(NSString *)key observed:(NSDictionary *)observed error:(NSError **)error;
@end
NS_ASSUME_NONNULL_END
