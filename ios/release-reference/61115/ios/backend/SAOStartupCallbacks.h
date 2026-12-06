#import "SAOStartupLedger.h"
NS_ASSUME_NONNULL_BEGIN
// Keep callback-facing declarations separate from the local editor's original
// enrollment header. All writes still go through the same fresh-only ledger.
@interface SAOStartupLedger (OriginalCallbacks)
- (BOOL)recordOriginalProgress:(NSDictionary *)progress owner:(NSString *)owner verifiedVersions:(NSDictionary *)versions error:(NSError **)error;
- (BOOL)recordOriginalRegistration:(NSDictionary *)receipt owner:(NSString *)owner error:(NSError **)error;
- (BOOL)recordNameIntent:(NSString *)name expectedName:(NSString *)expected owner:(NSString *)owner error:(NSError **)error;
- (BOOL)recordVerifiedName:(NSString *)name owner:(NSString *)owner error:(NSError **)error;
@end
NS_ASSUME_NONNULL_END
