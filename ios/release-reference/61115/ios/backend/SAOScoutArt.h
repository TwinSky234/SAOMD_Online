#import <Foundation/Foundation.h>
#import "SAOStartupResources.h"
typedef void (^SAOScoutArtSend)(NSURL *,NSUInteger,void (^)(NSInteger,NSData *,NSError *));
@interface SAOScoutArtStore : NSObject
// Signed metadata in production; isolated cache/sender in tests. No constructor IO.
- (instancetype)initWithManifest:(NSData *)manifest root:(NSURL *)root sender:(SAOScoutArtSend)sender;
- (NSString *)pathForKey:(NSString *)key;
- (void)prepareKeys:(NSArray<NSString *> *)keys current:(BOOL(^)(void))current completion:(void (^)(NSDictionary *,NSError *))completion;
- (void)prepareKeys:(NSArray<NSString *> *)keys current:(BOOL(^)(void))current progress:(SAOResourceProgress)progress completion:(void (^)(NSDictionary *,NSError *))completion;
@end
// Signed manifest plus static files copied separately; never an account path.
#ifdef __cplusplus
extern "C" {
#endif
NSString *SAOScoutArtPath(NSString *key);
NSString *SAOScoutArtStaticPath(NSString *key);
void SAOScoutArtRecordLivePaths(NSDictionary<NSString *,NSString *> *paths);
// Replace the current catalogue's original filename -> verified cache key map.
// No alias can point at an arbitrary file or replace a main-story resource.
BOOL SAOScoutArtSetAliases(NSDictionary<NSString *,NSString *> *aliases);
BOOL SAOScoutArtSetTownAliases(NSDictionary<NSString *,NSString *> *aliases);
void SAOScoutArtPrepareKeys(NSArray<NSString *> *keys,BOOL(^current)(void),void (^completion)(NSDictionary *,NSError *));
void SAOScoutArtPrepareKeysWithProgress(NSArray<NSString *> *keys,BOOL(^current)(void),SAOResourceProgress progress,void (^completion)(NSDictionary *,NSError *));
NSString *SAOScoutArtOriginalPath(NSString *logicalName);
// Resolve the system-owned support path before enforcing cache containment.
NSURL *SAOScoutArtCacheRoot(NSURL *support);
#ifdef __cplusplus
}
#endif
