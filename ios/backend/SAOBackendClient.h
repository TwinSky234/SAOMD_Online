// AI-assisted iOS transport for existing registered Android backend contracts.
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
typedef void (^SAOReply)(NSDictionary * _Nullable reply, NSError * _Nullable error);
typedef void (^SAOSend)(NSURLRequest *request, void (^complete)(NSInteger status, NSData * _Nullable data, NSError * _Nullable error));
FOUNDATION_EXPORT NSString * const SAOGuildWalletRecoveryProfilePath;
@class SAOStartupLedger;

@protocol SAOAccountVault <NSObject>
- (nullable NSDictionary *)load:(NSError **)error;
- (BOOL)store:(NSDictionary *)record error:(NSError **)error;
@end

@interface SAOKeychainVault : NSObject <SAOAccountVault>
- (instancetype)initWithService:(NSString *)service;
// Explicit signed reset only: preserve the old record in a separate Keychain
// service, verify it, then remove only the exact matching active owner.
- (BOOL)archiveAndForgetOwner:(NSString *)owner fingerprint:(NSString *)fingerprint error:(NSError **)error;
@end
#ifdef __cplusplus
extern "C" {
#endif
BOOL SAOAccountResetMatches(NSDictionary *record,NSString *owner,NSString *fingerprint);
#ifdef __cplusplus
}
#endif

@interface SAOBackendClient : NSObject
// A nil sender selects ephemeral URLSession with redirects/cookies disabled.
- (instancetype)initWithVault:(id<SAOAccountVault>)vault sender:(nullable SAOSend)sender;
- (instancetype)initWithVault:(id<SAOAccountVault>)vault sender:(nullable SAOSend)sender
              journalDirectory:(NSURL *)directory;
- (nullable NSDictionary *)existingPublicOwner:(NSError **)error;
// Explicit action only. Never invoked by constructors or scene observers.
- (void)registerFreshPlayerWithCompletion:(SAOReply)completion;
// Original new-player registration: requires an independently observed empty
// app namespace and a durable enrollment/credential request before HTTP.
- (void)registerFreshPlayerWithLedger:(SAOStartupLedger *)ledger completion:(SAOReply)completion;
// Fresh enrollment only: freeze expected/name before HTTP; confirm through a
// subsequent owned-profile read. No generic rename or formation merge path.
- (void)saveEstablishedName:(NSString *)name expectedName:(NSString *)previous
                     comment:(NSString *)comment expectedComment:(NSString *)previousComment
                       owner:(NSString *)player completion:(SAOReply)completion;
- (void)saveFreshStartupName:(NSString *)name owner:(NSString *)owner ledger:(SAOStartupLedger *)ledger completion:(SAOReply)completion;
- (void)saveDisplayTitle:(uint32_t)title owner:(NSString *)player completion:(SAOReply)completion;
- (void)readPath:(NSString *)path completion:(SAOReply)completion;
- (void)readEntryPolicyWithCompletion:(SAOReply)completion;
- (void)requestSocialAction:(NSString *)action input:(NSDictionary *)input completion:(SAOReply)completion;
- (void)issueDeviceTransfer:(NSDictionary *)packet password:(NSString *)password completion:(SAOReply)completion;
- (void)previewDeviceTransfer:(NSDictionary *)input completion:(SAOReply)completion;
- (void)completeDeviceTransfer:(NSDictionary *)input completion:(SAOReply)completion;
- (void)startQuestRank:(NSDictionary *)selection completion:(SAOReply)completion;
- (void)completeQuestRank:(NSDictionary *)selection completion:(SAOReply)completion;
- (void)readRankingEvent:(uint32_t)event completion:(SAOReply)completion;
- (void)readRankingEvent:(uint32_t)event run:(NSString *)run completion:(SAOReply)completion;
- (void)queueRankingRewards:(uint32_t)event completion:(SAOReply)completion;
- (void)saveRankingResult:(NSString *)run evidence:(NSDictionary *)evidence completion:(SAOReply)completion;
- (void)abilityProfile:(NSNumber *)master completion:(SAOReply)completion;
- (void)executeGameplay:(NSDictionary *)request completion:(SAOReply)completion;
- (void)exchangeOffersWithCompletion:(SAOReply)completion;
- (void)readRankingEpExchange:(uint32_t)event completion:(SAOReply)completion;
- (void)redeemRankingEpExchange:(NSDictionary *)selection completion:(SAOReply)completion;
- (void)cancelUncommittedStrengthen:(NSDictionary *)request completion:(SAOReply)completion;
- (void)pendingGameplayWithCompletion:(SAOReply)completion;
- (void)acknowledgeGameplay:(NSString *)key witness:(NSDictionary *)witness completion:(SAOReply)completion;
- (void)readMissionListWithCompletion:(SAOReply)completion;
- (void)recordTownChatMissionForPlayer:(NSString *)player completion:(SAOReply)completion;
- (void)readGiftPage:(NSInteger)page completion:(SAOReply)completion;
// Explicit free-order action only. A persisted request is reused until its
// completed/expired session is acknowledged; network retries never start a new order.
- (void)startFreeDiamondCheckout:(NSString *)product completion:(SAOReply)completion;
- (void)recoverFreeDiamondCheckoutWithCompletion:(SAOReply)completion;
// Call only after consuming the server result. Does not change the native wallet.
- (void)acknowledgeFreeDiamondCheckout:(NSString *)session completion:(SAOReply)completion;
- (void)recoverStoryClearWithCompletion:(SAOReply)completion;
// The caller must retain the observed trophy witness until this idempotent
// server operation succeeds. This creates Gift Box entries, never a wallet grant.
- (void)submitStoryObjectives:(NSDictionary *)selection completion:(SAOReply)completion;
// Existing registered owner only; allocates a numeric multiplayer mapping, not
// a new player/account. Directory reservations never imply Photon connection.
- (void)ensureMultiplayerIdentityWithCompletion:(SAOReply)completion;
- (void)requestCoopDirectory:(NSDictionary *)request completion:(SAOReply)completion;
- (void)requestFourthBoB:(NSString *)action session:(NSUUID *)session completion:(SAOReply)completion;
- (void)submitFourthBoBResult:(NSDictionary *)evidence session:(NSUUID *)session completion:(SAOReply)completion;
// Called only by an explicit native Scout action after verified roster/resource
// preflight. Preparing saves the operation BEFORE any HTTP draw is submitted.
- (void)prepareScoutSelection:(NSDictionary *)selection before:(NSDictionary *)profile nativeRoster:(NSArray *)native
             formationDigest:(NSString *)formation completion:(SAOReply)completion;
// REQUESTED reuses its persisted key. RECEIPT/HYDRATED only refresh ownership;
// DELIVERED never submits another draw. No generic mutation route can draw.
- (void)recoverScoutWithCompletion:(SAOReply)completion;
// Local, owner-checked journal inspection only; never submits a saved draw.
- (void)pendingScoutWithCompletion:(SAOReply)completion;
- (void)recordScoutNativeProfile:(NSDictionary *)profile nativeRoster:(NSArray *)native formationDigest:(NSString *)formation
                     requestKey:(NSString *)key completion:(SAOReply)completion;
- (void)acknowledgeScoutDraw:(NSString *)drawID nativeRoster:(NSArray *)native formationDigest:(NSString *)formation
                requestKey:(NSString *)key completion:(SAOReply)completion;
// Weapon-only transactions use a distinct journal and endpoint. These calls do
// not activate a banner, invoke a native reward callback or edit a formation.
- (void)prepareWeaponScout:(NSDictionary *)request completion:(SAOReply)completion;
- (void)pendingWeaponScoutWithCompletion:(SAOReply)completion;
- (void)recoverWeaponScoutWithCompletion:(SAOReply)completion;
- (void)beginWeaponScoutApplication:(NSString *)key witness:(NSDictionary *)witness completion:(SAOReply)completion;
// Call only AFTER committing and reading back the complete native checkpoint.
- (void)checkpointWeaponScout:(NSString *)key witness:(NSDictionary *)witness completion:(SAOReply)completion;
- (void)acknowledgeWeaponScout:(NSString *)key witness:(NSDictionary *)witness completion:(SAOReply)completion;
// A saved material ticket draw can be replayed without spending a second ticket.
- (void)redeemMaterialTicket:(nullable NSDictionary *)selection event:(uint32_t)event completion:(SAOReply)completion;
// Calls only allowlisted registered operations. Party/formation merge is blocked.
- (void)mutatePath:(NSString *)path body:(NSDictionary *)body
          expectedScope:(nullable NSString *)scope completion:(SAOReply)completion;
// Clear a saved request only after the original native consumer acknowledged it.
- (void)acknowledgePath:(NSString *)path requestKey:(NSString *)key completion:(SAOReply)completion;
- (void)close;
@end
NS_ASSUME_NONNULL_END
