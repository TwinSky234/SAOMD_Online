#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
@interface SAOStartupLedger : NSObject
// Constructor only reads its own metadata; it never touches native saves.
- (nullable instancetype)initWithURL:(NSURL *)file error:(NSError **)error;
- (BOOL)observeBeforeStartup:(BOOL)before credentialExists:(BOOL)credential gameDataExists:(BOOL)data
          formationExists:(BOOL)formation error:(NSError **)error;
// Creates an isolated owner namespace for an empty reinstallation whose
// previous installation's Keychain credential is still present.
- (BOOL)observeReinstallation:(NSError **)error;
- (BOOL)credentialWritten:(NSString *)fingerprint error:(NSError **)error;
- (BOOL)bindOwner:(NSString *)owner fingerprint:(NSString *)fingerprint created:(BOOL)created error:(NSError **)error;
- (nullable NSDictionary *)snapshotForOwner:(NSString *)owner;
- (BOOL)recordOriginalTutorial:(NSNumber *)tutorial owner:(NSString *)owner verifiedMasterIDs:(NSSet *)masterIDs error:(NSError **)error;
// Original GameApi stores these four fields; version is not a tutorial step.
// `versions` comes from verified original masters, not a network response.
- (BOOL)recordOriginalProgress:(NSDictionary *)progress owner:(NSString *)owner verifiedVersions:(NSDictionary *)versions error:(NSError **)error;
- (BOOL)recordVerifiedResources:(NSString *)manifestDigest owner:(NSString *)owner error:(NSError **)error;
- (BOOL)completeOriginalTutorialForOwner:(NSString *)owner error:(NSError **)error;
- (BOOL)adoptDeviceTransferOwner:(NSDictionary *)owner fingerprint:(NSString *)fingerprint
  tutorial:(NSDictionary *)tutorial error:(NSError **)error;
@end
NS_ASSUME_NONNULL_END
