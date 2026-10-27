#import <Foundation/Foundation.h>
@interface SAOExternalAssets : NSObject
- (instancetype)initWithManifest:(NSData *)manifest expectedSHA:(NSString *)sha bundleRoot:(NSURL *)bundle supportRoot:(NSURL *)support;
- (NSString *)pathForName:(NSString *)name;
- (NSDictionary *)status;
@end
