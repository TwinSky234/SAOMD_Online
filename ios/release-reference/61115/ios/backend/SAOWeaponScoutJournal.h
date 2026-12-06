#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Separate weapon-only intent/receipt journal. Never edits a game save or sends
// an HTTP request. The caller must checkpoint/read back before markCheckpointed.
@interface SAOWeaponScoutJournal : NSObject
- (instancetype)initWithDirectory:(NSURL *)directory;
- (nullable NSDictionary *)snapshotForOwner:(NSString *)owner error:(NSError **)error;
- (nullable NSDictionary *)prepareRequest:(NSDictionary *)request owner:(NSString *)owner error:(NSError **)error;
- (BOOL)discardEndedRotation:(NSDictionary *)reply owner:(NSString *)owner error:(NSError **)error;
- (BOOL)recordReceipt:(NSDictionary *)receipt owner:(NSString *)owner requestKey:(NSString *)key error:(NSError **)error;
- (nullable NSString *)decisionForOwner:(NSString *)owner requestKey:(NSString *)key witness:(NSDictionary *)witness error:(NSError **)error;
- (BOOL)beginApplyingOwner:(NSString *)owner requestKey:(NSString *)key witness:(NSDictionary *)witness error:(NSError **)error;
- (BOOL)markCheckpointedOwner:(NSString *)owner requestKey:(NSString *)key witness:(NSDictionary *)witness error:(NSError **)error;
- (BOOL)recordAcknowledgement:(NSDictionary *)reply owner:(NSString *)owner requestKey:(NSString *)key witness:(NSDictionary *)witness error:(NSError **)error;
@end
// Canonical hashes are compatible with the server for the ASCII bounded
// request/witness schema. No arbitrary strings or floating-point values allowed.
#ifdef __cplusplus
extern "C" {
#endif
NSString * _Nullable SAOWeaponScoutRequestFingerprint(NSDictionary *request);
NSDictionary * _Nullable SAOWeaponScoutExpectedWitness(NSDictionary *request,NSDictionary *receipt,NSString *owner);
#ifdef __cplusplus
}
#endif
NS_ASSUME_NONNULL_END
