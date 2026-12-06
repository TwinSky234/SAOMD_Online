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
- (NSString *)pathForPatchedAsset:(NSString *)path;
- (BOOL)hasVerifiedStarterPlan;
- (void)prepareTutorialStarterWithProgress:(void (^)(NSDictionary *))progress
                                completion:(void (^)(NSIndexSet *, NSString *))completion;
- (void)prepareStartupWithProgress:(void (^)(NSDictionary *))progress
                       completion:(void (^)(NSIndexSet *, NSString *))completion;
- (void)prepareWithProgress:(void (^)(NSDictionary *))progress
                 completion:(void (^)(BOOL, NSString *))completion;
@end
