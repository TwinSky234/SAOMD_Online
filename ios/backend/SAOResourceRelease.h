#import <Foundation/Foundation.h>

@interface SAOResourceRelease : NSObject
- (instancetype)initWithInventory:(NSData *)inventory
                      manifestSHA:(NSString *)manifestSHA
                          baseSHA:(NSString *)baseSHA
                           origin:(NSURL *)origin
                      supportRoot:(NSURL *)support;
- (BOOL)baseReady;
- (BOOL)repairPending;
- (BOOL)scheduleRepair;
- (BOOL)sectionDownloadsEnabled;
- (NSArray<NSString *> *)sectionPathsForRequests:(NSArray<NSString *> *)requests;
- (NSArray<NSString *> *)scoutResourcePaths;
- (BOOL)hasPatchForPath:(NSString *)path;
- (void)preparePaths:(NSArray<NSString *> *)paths progress:(void (^)(NSDictionary *))progress
          completion:(void (^)(BOOL, NSString *))completion;
- (NSString *)pathForPatchedAsset:(NSString *)path;
- (BOOL)hasVerifiedStarterPlan;
- (void)prepareTutorialStarterWithProgress:(void (^)(NSDictionary *))progress
                                completion:(void (^)(NSIndexSet *, NSString *))completion;
- (void)prepareStartupWithProgress:(void (^)(NSDictionary *))progress
                       completion:(void (^)(NSIndexSet *, NSString *))completion;
- (void)prepareWithProgress:(void (^)(NSDictionary *))progress
                 completion:(void (^)(BOOL, NSString *))completion;
@end
