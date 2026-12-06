#import <Foundation/Foundation.h>
@interface SAOExternalAssets : NSObject
- (instancetype)initWithManifest:(NSData *)manifest expectedSHA:(NSString *)sha bundleRoot:(NSURL *)bundle supportRoot:(NSURL *)support;
- (instancetype)initWithManifest:(NSData *)manifest expectedSHA:(NSString *)sha bundleRoot:(NSURL *)bundle
                     supportRoot:(NSURL *)support installedStartupRows:(NSIndexSet *)startupRows;
- (NSString *)pathForName:(NSString *)name;
- (NSDictionary *)status;
// Read-only integrity preflight for the existing archive. No downloads or saves.
- (BOOL)verifyAllFiles;
// Shared Scout UI/animation preflight; unrelated quests/events are not scanned.
// Individual character/weapon files still pass pathForName's hash on first use.
- (BOOL)verifyScoutFiles;
@end
