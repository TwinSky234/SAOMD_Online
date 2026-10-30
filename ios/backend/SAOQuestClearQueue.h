#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Durable, owner-bound queue of observed clears, not a way to clear a quest by
// reading its list. No credential, inventory or formation is stored/changed.
@interface SAOQuestClearQueue:NSObject
- (nullable instancetype)initWithDirectory:(NSURL *)directory owner:(NSString *)owner;
- (BOOL)enqueue:(NSDictionary *)selection error:(NSError **)error;
- (nullable NSDictionary *)head:(NSError **)error;
- (nullable NSArray<NSDictionary *> *)completed:(NSError **)error;
- (BOOL)completeHead:(NSDictionary *)selection error:(NSError **)error;
@end
NS_ASSUME_NONNULL_END
