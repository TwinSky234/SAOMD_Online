#import "DeviceTransfer.h"
#import "../backend/SAOFreshEnrollment.h"
#import "../backend/SAOProfileResumeCheckpoint.h"
#import "../backend/SAOCoopContract.h"
#import "../backend/SAOQuestClearQueue.h"
#import "StartupRuntime.h"
#include "NativeProfileSnapshot.hpp"
#import <CommonCrypto/CommonDigest.h>
#import <Security/Security.h>
#include "frida-gum.h"
#include <cstring>
#include <functional>
#include <memory>
#include <string>

namespace {
SAOBackendClient *__strong backend;
SAOStartupLedger *__strong startupLedger;
SAOKeychainVault *__strong ownerVault;
SAOKeychainVault *__strong claimVault;
uintptr_t nativeImage;
bool requesting = false;
bool nativeHooksReady = false;
NSString *const pendingName = @"device-transfer-pending-v1.json";

BOOL match(id value, NSString *pattern) {
  if (![value isKindOfClass:NSString.class]) return NO;
  NSRange range = [value rangeOfString:pattern options:NSRegularExpressionSearch];
  return range.location == 0 && range.length == [value length];
}

BOOL amount(id value) {
  return [value isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)value) != CFBooleanGetTypeID() &&
    [value longLongValue] >= 0 && [value longLongValue] <= INT32_MAX && [value doubleValue] == [value longLongValue];
}

NSString *secret() {
  unsigned char bytes[32];
  if (SecRandomCopyBytes(kSecRandomDefault, sizeof(bytes), bytes) != errSecSuccess) return nil;
  NSString *base64 = [[NSData dataWithBytes:bytes length:sizeof(bytes)] base64EncodedStringWithOptions:0];
  return [[[base64 stringByReplacingOccurrencesOfString:@"+" withString:@"-"]
    stringByReplacingOccurrencesOfString:@"/" withString:@"_"] stringByReplacingOccurrencesOfString:@"=" withString:@""];
}

NSString *fingerprint(NSString *credential) {
  NSData *data = [credential dataUsingEncoding:NSUTF8StringEncoding];
  unsigned char hash[CC_SHA256_DIGEST_LENGTH];
  CC_SHA256(data.bytes, (CC_LONG)data.length, hash);
  NSMutableString *result = [NSMutableString stringWithCapacity:64];
  for (auto byte : hash) [result appendFormat:@"%02x", byte];
  return result;
}

NSDictionary *readPending() {
  NSURL *url = SAOProfileStateURL(pendingName);
  NSDictionary *attr = [NSFileManager.defaultManager attributesOfItemAtPath:url.path error:nil];
  if (![attr[NSFileType] isEqual:NSFileTypeRegular] || [attr fileSize] > 2101248 ||
      ![url.URLByResolvingSymlinksInPath.path isEqual:url.path]) return nil;
  NSData *data = [NSData dataWithContentsOfURL:url];
  id value = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
  return [value isKindOfClass:NSDictionary.class] && [value[@"schema"] isEqual:@1] ? value : nil;
}

BOOL writePending(NSDictionary *pending) {
  NSURL *url = SAOProfileStateURL(pendingName);
  if (![url.URLByResolvingSymlinksInPath.path isEqual:url.path]) return NO;
  NSData *data = [NSJSONSerialization dataWithJSONObject:pending options:NSJSONWritingSortedKeys error:nil];
  if (!data || data.length > 2101248 ||
      ![data writeToURL:url options:NSDataWritingAtomic|NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication error:nil]) return NO;
  [url setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
  return [readPending() isEqual:pending];
}

SAOKeychainVault *pendingVault(NSString *namespaceName) {
  return [[SAOKeychainVault alloc] initWithService:[namespaceName stringByAppendingString:@".device-transfer"]];
}

NSDictionary *publicOwner(NSDictionary *record) {
  if (![record isKindOfClass:NSDictionary.class] ||
      !match(record[@"player_id"], @"[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}") ||
      !match(record[@"player_code"], @"SAO-[A-F0-9]{20}")) return nil;
  return @{@"player_id":record[@"player_id"], @"player_code":record[@"player_code"]};
}

BOOL validPreview(NSDictionary *preview) {
  @try {
    NSDictionary *owner = publicOwner(preview), *packet = preview[@"packet"], *snapshot = packet[@"snapshot"];
    if (!owner || ![packet[@"version"] isEqual:@1] ||
        !match(preview[@"transfer_id"], @"[A-F0-9]{20}") || ![preview[@"destination_platform"] isEqual:@"ios"] ||
        ![@[@"ios",@"android"] containsObject:preview[@"source_platform"]] || !amount(preview[@"diamonds"]) ||
        !amount(preview[@"diamonds_lost"]) || ![preview[@"display_name"] isKindOfClass:NSString.class] ||
        !SAOValidMultiplayerIdentity(snapshot[@"identity"], owner)) return NO;
    BOOL cross = ![preview[@"source_platform"] isEqual:@"ios"];
    if (![preview[@"diamonds_lost"] isEqual:cross ? preview[@"diamonds"] : @0]) return NO;
    auto selected = snapshot[@"formation"][@"selected_formation"];
    return amount(selected) && [selected intValue] > 0 &&
      [snapshot[@"preferences"][@"OfflinePartyId"] isEqual:selected] &&
      [snapshot[@"payload"][@"user"][@"info"][@"current_party_id"] isEqual:selected] &&
      SAOMergeProfileResume(snapshot,snapshot[@"backend_profile"],snapshot[@"identity"],owner) != nil;
  } @catch (NSException *exception) { return NO; }
}

BOOL adopt(NSDictionary *pending, SAOStartupLedger *ledger, SAOKeychainVault *vault, SAOKeychainVault *secrets) {
  NSDictionary *preview = pending[@"preview"], *receipt = pending[@"receipt"], *owner = publicOwner(receipt);
  if (!owner || !validPreview(preview) || ![owner isEqual:publicOwner(preview)] ||
      ![receipt[@"transfer_id"] isEqual:preview[@"transfer_id"]] || ![receipt[@"platform"] isEqual:@"ios"] ||
      ![receipt[@"diamonds_lost"] isEqual:preview[@"diamonds_lost"]] || !amount(receipt[@"diamonds"]) ||
      [receipt[@"diamonds"] longLongValue] != [preview[@"diamonds"] longLongValue] - [preview[@"diamonds_lost"] longLongValue]) return NO;
  NSError *error = nil;
  NSDictionary *secretRecord = [secrets load:&error];
  if (error || ![secretRecord[@"transfer_id"] isEqual:receipt[@"transfer_id"]]) return NO;
  NSDictionary *state = [ledger freshRegistrationState];
  NSString *enrollment = state[@"enrollment"];
  if (!enrollment || ![enrollment isEqual:pending[@"enrollment"]]) return NO;
  NSMutableDictionary *record = [owner mutableCopy];
  record[@"credential"] = secretRecord[@"credential"];
  record[@"ios_enrollment"] = enrollment;
  NSDictionary *before = [vault load:&error];
  if (error || (before && ![before isEqual:record]) ||
      (![[state objectForKey:@"phase"] isEqual:@"OBSERVED"] &&
       !([state[@"device_transfer"] isEqual:@YES] && [state[@"original_registration"] isEqual:owner] &&
         [state[@"fingerprint"] isEqual:fingerprint(record[@"credential"])]))) return NO;
  NSDictionary *packet = preview[@"packet"];
  NSMutableDictionary *snapshot = [packet[@"snapshot"] mutableCopy];
  NSMutableDictionary *profile = [snapshot[@"backend_profile"] mutableCopy];
  NSMutableDictionary *player = [profile[@"player"] mutableCopy];
  player[@"diamonds"] = receipt[@"diamonds"];
  profile[@"player"] = player;
  snapshot[@"backend_profile"] = profile;
  snapshot[@"wallet"] = receipt[@"diamonds"];
  snapshot[@"device_transfer_pending"] = @YES;
  auto journal = [[SAOProfileResumeCheckpoint alloc] initWithURL:SAOProfileStateURL(@"owned-profile-resume-v1.json")];
  if (![journal writeSnapshot:snapshot owner:owner enrollment:enrollment error:&error] ||
      ![[journal readOwner:owner enrollment:enrollment error:&error] isEqual:snapshot] ||
      ![ledger adoptDeviceTransferOwner:owner fingerprint:fingerprint(record[@"credential"]) tutorial:packet[@"tutorial"] error:&error] ||
      (!before && ![vault store:record error:&error]) || ![[vault load:&error] isEqual:record]) return NO;
  [NSFileManager.defaultManager removeItemAtURL:SAOProfileStateURL(pendingName) error:nil];
  return YES;
}

template<class Function> Function game(uintptr_t offset) {
  return reinterpret_cast<Function>(nativeImage + offset);
}

template<class T> T field(const void *object, size_t offset) {
  T value{};
  if (object) std::memcpy(&value, static_cast<const char *>(object) + offset, sizeof(value));
  return value;
}

constexpr uintptr_t passwordTable = 0x10adcb0;
constexpr uintptr_t inputTable = 0x10e6cc8;
constexpr uintptr_t confirmationTable = 0x12675f0;
NSDictionary *__strong confirmation;
void *confirmationScreen = nullptr;
std::shared_ptr<void> confirmationInput;

bool screenIs(void *screen, uintptr_t table) {
  return screen && field<uintptr_t>(screen, 0) == nativeImage + table;
}

bool isAttached(void *screen) {
  auto table = field<uintptr_t>(screen, 0);
  auto parent = field<void *(*)(void *)>(reinterpret_cast<void *>(table), 0x248);
  return parent && parent(screen);
}

std::shared_ptr<void> retainScreen(void *screen) {
  game<void(*)(void *)>(0xb6a9a4)(screen);
  auto release = game<void(*)(void *)>(0xb6a9b4);
  return {screen, [release](void *value) { release(value); }};
}

void *findNode(void *root, const char *name) {
  if (!root) return nullptr;
  return game<void *(*)(void *, const std::string &)>(0x15a0ec)(root, std::string(name));
}

void *castNode(void *node, uintptr_t type) {
  return node ? game<void *(*)(void *, const void *, const void *, ptrdiff_t)>(0xdaf4cc)
    (node, reinterpret_cast<const void *>(nativeImage + 0x12a6168),
           reinterpret_cast<const void *>(nativeImage + type), 0) : nullptr;
}

NSString *inputText(void *root, const char *name, int tag, size_t maxLength) {
  auto anchor = findNode(root, name);
  auto child = anchor ? game<void *(*)(void *, int)>(0x9f57ac)(anchor, tag) : nullptr;
  auto edit = castNode(child, 0x129f7d8);
  auto value = edit ? game<const char *(*)(void *)>(0x98a74c)(edit) : nullptr;
  if (!value) return nil;
  size_t length = strnlen(value, maxLength + 1);
  if (length > maxLength) return nil;
  return [[NSString alloc] initWithBytes:value length:length encoding:NSUTF8StringEncoding];
}

bool setLabel(void *root, const char *name, NSString *text) {
  auto label = castNode(findNode(root, name), 0x12a2878);
  if (!label || !text.UTF8String) return false;
  game<void(*)(void *, const std::string &)>(0x9ba97c)(label, std::string(text.UTF8String));
  return true;
}

void message(NSString *text) {
  if (!text.UTF8String) return;
  using Action = std::function<void()>;
  const Action empty;
  game<void(*)(int, const std::string &, int, const Action &, const Action &, const Action &, const void *)>
    (0xe73f4)(1, std::string(text.UTF8String), 1, empty, empty, empty, nullptr);
}

void requestFailed(NSError *error) {
  message([error.domain isEqual:@"org.saomd.transfer"] ?
    error.localizedDescription : @"Could not complete the request. Please try again.");
}

void beginRequest() {
  requesting = true;
  game<void(*)()>(0x89140)();
}

void endRequest() {
  requesting = false;
  game<void(*)()>(0x89150)();
}

void dispatchWithData(const char *channel, const void *data) {
  game<void(*)(const void *, const char *)>(0xd2d8)(&data, channel);
}

NSDictionary *sourcePacket() {
  NSDictionary *owner = [backend existingPublicOwner:nil], *state = [startupLedger snapshotForOwner:owner[@"player_id"]];
  if (!owner || !state || !sao_checkpoint_owned_party()) return nil;
    // Do not move the login credential while earned quest/trophy records are
    // still queued only on this device. They must first reach the account.
    NSURL *questDirectory=[[[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask]firstObject]
      URLByAppendingPathComponent:@"SAOMDOnline/quest-clears-v1"];
    auto questQueue=[[SAOQuestClearQueue alloc]initWithDirectory:questDirectory owner:owner[@"player_id"]];
    NSError *questError=nil;
    auto pendingClear=[questQueue head:&questError];
    auto pendingTrophies=[questQueue pendingObjectives:&questError];
    if(!questQueue||questError||pendingClear||!pendingTrophies||pendingTrophies.count)return nil;
  auto journal = [[SAOProfileResumeCheckpoint alloc] initWithURL:SAOProfileStateURL(@"owned-profile-resume-v1.json")];
  NSMutableDictionary *snapshot = [[journal readOwner:owner enrollment:state[@"enrollment"] error:nil] mutableCopy];
  if (!snapshot) return nil;
  // These are game selections. Installation IDs and local preferences stay on the source.
  snapshot[@"preferences"] = @{@"OfflinePartyId":snapshot[@"preferences"][@"OfflinePartyId"] ?: @0};
  return @{@"version":@1,@"snapshot":snapshot,
    @"tutorial":@{@"ids":state[@"tutorial_ids"],@"progress":state[@"tutorial_progress"],@"complete":@([state[@"phase"] isEqual:@"COMPLETE"])}};
}

void enterPassword(void *screen) {
  if (!screenIs(screen, passwordTable)) return;
  auto root = field<void *>(screen, 0x728);
  setLabel(root, "text_info", @"Set a password using 8 to 32 letters and numbers.");
  setLabel(root, "text_code_number", @"");
}

void submitPassword(void *screen, void *, int phase) {
  if (phase != 2 || requesting || !screenIs(screen, passwordTable)) return;
  auto password = inputText(field<void *>(screen, 0x728), "tentative_name", 1, 32);
  if (!match(password, @"[A-Za-z0-9]{8,32}")) { message(@"Use 8 to 32 letters and numbers."); return; }
  auto packet = sourcePacket();
  if (!packet) { message(@"Open Town and let your account finish saving before trying again."); return; }
  auto retained = retainScreen(screen);
  beginRequest();
  [backend readPath:@"/saomd-api/v1/owned-profile?recover_social=1" completion:^(NSDictionary *profile, NSError *problem) {
    if (!isAttached(retained.get())) { endRequest(); return; }
    NSDictionary *owner = [backend existingPublicOwner:nil], *snapshot = packet[@"snapshot"];
    NSDictionary *merged = problem ? nil : SAOMergeProfileResume(snapshot, profile, snapshot[@"identity"], owner);
    if (!merged || ![merged[@"wallet"] isEqual:profile[@"player"][@"diamonds"]]) {
      endRequest();
      message(@"The account save is still syncing. Reopen the game and try again.");
      return;
    }
    NSMutableDictionary *currentSnapshot = [snapshot mutableCopy];
    currentSnapshot[@"payload"] = merged[@"payload"];
    currentSnapshot[@"wallet"] = merged[@"wallet"];
    currentSnapshot[@"backend_profile"] = profile;
    NSMutableDictionary *currentPacket = [packet mutableCopy];
    currentPacket[@"snapshot"] = currentSnapshot;
    [backend issueDeviceTransfer:currentPacket password:password completion:^(NSDictionary *reply, NSError *error) {
      endRequest();
      if (!isAttached(retained.get())) return;
      NSString *code = reply[@"transfer_id"];
      if (error || !match(code, @"[A-F0-9]{20}")) { requestFailed(error); return; }
      // The original completion dialog takes a pointer to a code string in its event payload.
      const std::string value(code.UTF8String);
      game<void(*)()>(0x6bea4)();
      dispatchWithData("ShowMigrationSettingCompletePopupEvent::eventName", &value);
    }];
  }];
}

void complete(NSDictionary *pending, std::shared_ptr<void> input = {}) {
  NSDictionary *preview = pending[@"preview"], *secrets = [claimVault load:nil];
  if (![secrets[@"transfer_id"] isEqual:preview[@"transfer_id"]] || !match(secrets[@"claim_key"], @"[A-Za-z0-9_-]{43}")) {
    message(@"Transfer settings could not be read."); return;
  }
  beginRequest();
  [backend completeDeviceTransfer:@{@"transfer_id":preview[@"transfer_id"],@"claim_key":secrets[@"claim_key"],
     @"confirm_diamond_loss":pending[@"confirm_diamond_loss"]} completion:^(NSDictionary *receipt, NSError *error) {
    endRequest();
    if (error || !receipt) {
      if ([error.domain isEqual:@"org.saomd.transfer"] && (error.code == 404 || error.code == 409))
        [NSFileManager.defaultManager removeItemAtURL:SAOProfileStateURL(pendingName) error:nil];
      requestFailed(error);
      return;
    }
    NSMutableDictionary *next = [pending mutableCopy];
    next[@"receipt"] = receipt;
    if (!writePending(next) || !adopt(next, startupLedger, ownerVault, claimVault)) {
      message(@"Reopen the game to finish restoring your save."); return;
    }
    if (input && isAttached(input.get())) game<void(*)()>(0x10b0ec)();
    message(@"Data transfer complete. Tap Link Start to load your account.");
  }];
}

bool availableDestination() {
  NSError *error = nil;
  NSDictionary *credential = [ownerVault load:&error];
  return !error && !credential && [[startupLedger freshRegistrationState][@"phase"] isEqual:@"OBSERVED"];
}

bool resumePending() {
  NSDictionary *pending = readPending();
  if (!pending) return false;
  if (pending[@"receipt"]) {
    BOOL applied = adopt(pending, startupLedger, ownerVault, claimVault);
    message(applied ? @"Data transfer complete. Tap Link Start to load your account." : @"Reopen the game to finish restoring your save.");
  } else complete(pending);
  return true;
}

void enterConfirmation(void *screen) {
  game<void(*)(void *)>(0xb0c794)(screen);  // Original PopupUI::onEnter.
  if (!screenIs(screen, confirmationTable) || !confirmation) return;
  NSDictionary *preview = confirmation[@"preview"], *snapshot = preview[@"packet"][@"snapshot"];
  auto root = field<void *>(screen, 0x788);
  NSString *rank = [snapshot[@"payload"][@"user"][@"info"][@"rank"] description];
  NSString *wireID = [snapshot[@"identity"][@"native_user_id"] description];
  bool visible =
    setLabel(root, "text_user_id_number", wireID) &&
    setLabel(root, "text_user_name_text", preview[@"display_name"]) &&
    setLabel(root, "text_user_rank_number", rank) &&
    setLabel(root, "text_diamond_possession_number", [preview[@"diamonds"] stringValue]);
  bool cross = ![preview[@"source_platform"] isEqual:@"ios"];
  NSString *notice = cross ?
    [NSString stringWithFormat:@"This transfer removes all %@ Memory Diamonds.", preview[@"diamonds_lost"]] :
    @"Transfer this account to this device? Your Memory Diamonds carry over.";
  visible = setLabel(root, "text_info", notice) && visible;
  if (visible) confirmationScreen = screen;
  else message(@"The account details could not be displayed. Return to Data Transfer and try again.");
}

void submitConfirmation(void *screen) {
  if (requesting || screen != confirmationScreen || !screenIs(screen, confirmationTable) || !confirmation) return;
  NSDictionary *preview = confirmation[@"preview"];
  NSDictionary *state = [startupLedger freshRegistrationState];
  NSError *error = nil;
  if (!availableDestination() ||
      ![claimVault store:@{@"credential":confirmation[@"credential"],@"claim_key":confirmation[@"claim"],@"transfer_id":preview[@"transfer_id"]} error:&error]) {
    message(@"This installation is already linked or could not save the transfer."); return;
  }
  BOOL cross = ![preview[@"source_platform"] isEqual:@"ios"];
  NSDictionary *pending = @{@"schema":@1,@"preview":preview,@"enrollment":state[@"enrollment"],@"confirm_diamond_loss":@(cross)};
  if (!writePending(pending)) { message(@"Could not save the transfer on this device."); return; }
  confirmationScreen = nullptr;
  confirmation = nil;
  auto input = std::move(confirmationInput);
  game<void(*)()>(0x6f77dc)();
  complete(pending, std::move(input));
}

void submitInput(void *screen, void *, int phase) {
  if (phase != 2 || requesting || !screenIs(screen, inputTable)) return;
  if (resumePending()) return;
  if (!availableDestination()) { message(@"Open Data Transfer on an installation that has no account yet."); return; }
  auto root = field<void *>(screen, 0x710);
  NSString *code = [inputText(root, "tentative_name_1", 1, 20) uppercaseString];
  NSString *password = inputText(root, "tentative_name_2", 2, 32);
  if (!match(code, @"[A-F0-9]{20}") || !match(password, @"[A-Za-z0-9]{8,32}")) {
    message(@"Check your Transfer ID and password."); return;
  }
  NSString *claim = secret(), *credential = secret();
  if (!claim || !credential) { requestFailed(nil); return; }
  auto retained = retainScreen(screen);
  confirmationScreen = nullptr;
  confirmation = nil;
  confirmationInput.reset();
  beginRequest();
  [backend previewDeviceTransfer:@{@"platform":@"ios",@"transfer_id":code,@"password":password,@"claim_key":claim,
      @"credential_hash":fingerprint(credential)} completion:^(NSDictionary *preview, NSError *problem) {
    endRequest();
    if (!isAttached(retained.get())) return;
    if (problem || !validPreview(preview) || ![preview[@"transfer_id"] isEqual:code]) { requestFailed(problem); return; }
    NSString *userID = [preview[@"packet"][@"snapshot"][@"identity"][@"native_user_id"] description];
    if (!match(userID, @"[1-9][0-9]{8,9}")) { requestFailed(nil); return; }
    confirmation = @{@"preview":preview,@"claim":claim,@"credential":credential};
    confirmationInput = retained;
    // Native confirmation parses its third string as an unsigned decimal ID.
    // The authenticated preview supplies that public ID; legacy credentials stay empty.
    struct NativeConfirmResult {
      const void *type;
      std::string legacyCode, legacyCredential, userID;
      const void *platformType;
      uint64_t platformFields[3];
    } native{
      reinterpret_cast<const void *>(nativeImage + 0x119a988), {}, {}, std::string(userID.UTF8String),
      reinterpret_cast<const void *>(nativeImage + 0x11f3500), {}
    };
    static_assert(sizeof(NativeConfirmResult) == 0x70 && offsetof(NativeConfirmResult, userID) == 0x38 &&
                  offsetof(NativeConfirmResult, platformFields) == 0x58);
    dispatchWithData("ShowMigrationConfirmPopupEvent::eventName", &native);
  }];
}
}

BOOL SAORecoverDeviceTransfer(SAOKeychainVault *vault, NSString *namespaceName) {
  NSDictionary *pending = readPending();
  if (!pending[@"receipt"]) return YES;
  auto ledger = [[SAOStartupLedger alloc] initWithURL:SAOProfileStateURL(@"startup-ledger-v1.json") error:nil];
  return ledger && adopt(pending,ledger,vault,pendingVault(namespaceName));
}

void SAOConfigureDeviceTransfer(SAOBackendClient *client, SAOStartupLedger *ledger, SAOKeychainVault *vault,
  NSString *namespaceName, uintptr_t image, void *interceptor) {
  backend = client;
  startupLedger = ledger;
  ownerVault = vault;
  claimVault = pendingVault(namespaceName);
  nativeImage = image;
  const struct { uintptr_t offset; void *handler; } hooks[] = {
    {0x6bd48, reinterpret_cast<void *>(enterPassword)},
    {0x6b8c4, reinterpret_cast<void *>(submitPassword)},
    {0x10ad18, reinterpret_cast<void *>(submitInput)},
    {0x6f7784, reinterpret_cast<void *>(enterConfirmation)},
    {0x6f780c, reinterpret_cast<void *>(submitConfirmation)},
  };
  auto gum = static_cast<GumInterceptor *>(interceptor);
  GumReplaceOptions options{};
  size_t installed = 0;
  for (const auto &hook : hooks) {
    if (gum_interceptor_replace(gum, reinterpret_cast<void *>(image + hook.offset), hook.handler, nullptr, &options)
        != GUM_REPLACE_OK) break;
    ++installed;
  }
  nativeHooksReady = installed == sizeof(hooks) / sizeof(hooks[0]);
  if (!nativeHooksReady)
    for (size_t i = 0; i < installed; ++i) gum_interceptor_revert(gum, reinterpret_cast<void *>(image + hooks[i].offset));
}

BOOL SAOHandleDeviceTransferEvent(const char *channel) {
  if (!backend || !nativeImage || !NSThread.isMainThread || !channel) return NO;
  bool issue = std::strcmp(channel,"ShowMigrationSettingPasswordPopupEvent::eventName")==0 ||
    std::strcmp(channel,"ShowMigrationSettingInfoPopupEvent::eventName")==0;
  bool input = std::strcmp(channel,"ShowMigrationInputPopupEvent::eventName")==0;
  if (!issue && !input) return NO;
  if (!nativeHooksReady) {
    dispatch_async(dispatch_get_main_queue(), ^{ message(@"Data Transfer could not open. Please restart the game."); });
    return YES;
  }
  if (!input) return NO;
  if (requesting) return YES;
  confirmation = nil;
  confirmationScreen = nullptr;
  confirmationInput.reset();
  if (!readPending()) return NO;
  dispatch_async(dispatch_get_main_queue(), ^{ resumePending(); });
  return YES;
}

BOOL SAODeviceTransferAwaitingCompletion(void) {
  return backend && [NSFileManager.defaultManager fileExistsAtPath:SAOProfileStateURL(pendingName).path];
}
