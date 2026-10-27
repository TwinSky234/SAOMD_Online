#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
@interface SAOProfileResumeCheckpoint : NSObject
- (instancetype)initWithURL:(NSURL *)file;
- (nullable NSDictionary *)readOwner:(NSDictionary *)owner enrollment:(NSString *)enrollment error:(NSError **)error;
// Recovery candidate only: integrity/owner/enrollment checked, but quarantine is retained.
// Caller must authenticate, merge without conflicts and validate native readback
// before writeSnapshot may commit it again. Never use as a ready profile.
- (nullable NSDictionary *)recoveryCandidateForOwner:(NSDictionary *)owner enrollment:(NSString *)enrollment error:(NSError **)error;
- (BOOL)writeSnapshot:(NSDictionary *)snapshot owner:(NSDictionary *)owner enrollment:(NSString *)enrollment error:(NSError **)error;
- (BOOL)invalidateOwner:(NSDictionary *)owner enrollment:(NSString *)enrollment error:(NSError **)error;
@end
// Merge only validated same-owner cloud changes; conflicting wallet/progress is refused.
NSDictionary * _Nullable SAOMergeProfileResume(NSDictionary *snapshot,NSDictionary *server,NSDictionary *identity,NSDictionary *owner);
NS_ASSUME_NONNULL_END
