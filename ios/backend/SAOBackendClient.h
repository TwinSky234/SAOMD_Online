// AI-assisted iOS transport for existing registered Android backend contracts.
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
typedef void (^SAOReply)(NSDictionary * _Nullable reply, NSError * _Nullable error);
typedef void (^SAOSend)(NSURLRequest *request, void (^complete)(NSInteger status, NSData * _Nullable data, NSError * _Nullable error));

@protocol SAOAccountVault <NSObject>
- (nullable NSDictionary *)load:(NSError **)error;
- (BOOL)store:(NSDictionary *)record error:(NSError **)error;
@end

@interface SAOKeychainVault : NSObject <SAOAccountVault>
- (instancetype)initWithService:(NSString *)service;
@end

@interface SAOBackendClient : NSObject
// A nil sender selects ephemeral URLSession with redirects/cookies disabled.
- (instancetype)initWithVault:(id<SAOAccountVault>)vault sender:(nullable SAOSend)sender;
- (instancetype)initWithVault:(id<SAOAccountVault>)vault sender:(nullable SAOSend)sender
              journalDirectory:(NSURL *)directory;
- (nullable NSDictionary *)existingPublicOwner:(NSError **)error;
// Explicit action only. Never invoked by constructors or scene observers.
- (void)registerFreshPlayerWithCompletion:(SAOReply)completion;
- (void)readPath:(NSString *)path completion:(SAOReply)completion;
- (void)readMissionListWithCompletion:(SAOReply)completion;
- (void)readGiftPage:(NSInteger)page completion:(SAOReply)completion;
// Existing registered owner only; allocates a numeric multiplayer mapping, not
// a new player/account. Directory reservations never imply Photon connection.
- (void)ensureMultiplayerIdentityWithCompletion:(SAOReply)completion;
- (void)requestCoopDirectory:(NSDictionary *)request completion:(SAOReply)completion;
// Calls only allowlisted registered operations. Party/formation merge is blocked.
- (void)mutatePath:(NSString *)path body:(NSDictionary *)body
          expectedScope:(nullable NSString *)scope completion:(SAOReply)completion;
// Clear a saved request only after the original native consumer acknowledged it.
- (void)acknowledgePath:(NSString *)path requestKey:(NSString *)key completion:(SAOReply)completion;
- (void)close;
@end
NS_ASSUME_NONNULL_END
