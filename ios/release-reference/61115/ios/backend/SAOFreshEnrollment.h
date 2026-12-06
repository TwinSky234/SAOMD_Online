#import "SAOStartupLedger.h"
NS_ASSUME_NONNULL_BEGIN
@interface SAOStartupLedger (FreshEnrollment)
// Own local enrollment metadata only; never exports a credential or game save.
- (nullable NSDictionary *)freshRegistrationState;
// Save before HTTP. A lost created=true response may subsequently be recovered
// with created=false only for this enrollment's same persisted credential.
- (BOOL)recordRegistrationRequest:(NSString *)fingerprint enrollment:(NSString *)enrollment error:(NSError **)error;
@end
NS_ASSUME_NONNULL_END
