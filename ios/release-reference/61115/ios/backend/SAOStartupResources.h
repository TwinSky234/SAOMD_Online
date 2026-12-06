#import <Foundation/Foundation.h>
#import "SAOStartupLedger.h"
NS_ASSUME_NONNULL_BEGIN
typedef void (^SAOResourceSend)(NSURL *url,NSUInteger limit,void (^complete)(NSInteger status,NSData * _Nullable bytes,NSError * _Nullable error));
typedef void (^SAOResourceProgress)(NSDictionary *progress);
@interface SAOStartupResources : NSObject
// Constructor performs no HTTP or writes. bundleDirectory is QAGL.app/en;
// cacheDirectory is a dedicated private asset cache, never the game's save dir.
- (instancetype)initWithBundleDirectory:(NSURL *)bundleDirectory cacheDirectory:(NSURL *)cacheDirectory sender:(nullable SAOResourceSend)sender;
- (void)prepareForFreshOwner:(NSString *)owner ledger:(SAOStartupLedger *)ledger
    ownerIsCurrent:(BOOL (^)(void))ownerIsCurrent progress:(SAOResourceProgress)progress
    completion:(void (^)(NSDictionary * _Nullable result,NSError * _Nullable error))completion;
@end
NS_ASSUME_NONNULL_END
