#import <Foundation/Foundation.h>
// Signed manifest plus static files copied separately; never an account path.
#ifdef __cplusplus
extern "C" {
#endif
NSString *SAOScoutArtPath(NSString *key);
// Resolve the system-owned support path before enforcing cache containment.
NSURL *SAOScoutArtCacheRoot(NSURL *support);
#ifdef __cplusplus
}
#endif
