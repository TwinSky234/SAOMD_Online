#import <Foundation/Foundation.h>
// Signed manifest plus static files copied separately; never an account path.
#ifdef __cplusplus
extern "C" {
#endif
NSString *SAOScoutArtPath(NSString *key);
// Replace the current catalogue's original filename -> verified cache key map.
// No alias can point at an arbitrary file or replace a main-story resource.
BOOL SAOScoutArtSetAliases(NSDictionary<NSString *,NSString *> *aliases);
NSString *SAOScoutArtOriginalPath(NSString *logicalName);
// Resolve the system-owned support path before enforcing cache containment.
NSURL *SAOScoutArtCacheRoot(NSURL *support);
#ifdef __cplusplus
}
#endif
