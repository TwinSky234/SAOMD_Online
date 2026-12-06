#import "SAOBackendClient.h"
#import "SAORequestContract.h"
#import "SAOCoopContract.h"
#import "SAOScoutJournal.h"
#import "SAOWeaponScoutJournal.h"
#import "SAOStartupCallbacks.h"
#import "SAOFreshEnrollment.h"
#import <Security/Security.h>
#import <CommonCrypto/CommonDigest.h>
#import <TargetConditionals.h>

static NSString * const Origin = @"https://dwttylsjxqgpukszxayf.supabase.co/functions/v1";
NSString * const SAOGuildWalletRecoveryProfilePath = @"/saomd-api/v1/owned-profile?recover_social=1&recover_guild_wallet=1";
// This is the existing backend wire-contract version, NOT the native IPA build.
// Native build609 must independently pass the mapped-callback compatibility gate.
static const NSInteger ContractBuild = 555;
static NSUInteger responseLimit(NSURL *url) {
  return [url.path isEqual:@"/functions/v1/saomd-api/v1/device-transfer/preview"] ? 2101248 : 524288;
}
static NSError *failure(NSInteger code) {
  return [NSError errorWithDomain:@"org.saomd.backend" code:code userInfo:@{NSLocalizedDescriptionKey:@"Registered backend operation unavailable"}];
}
static NSDictionary *weaponInput(NSDictionary *value) {
  if(![value isKindOfClass:NSDictionary.class]||![NSJSONSerialization isValidJSONObject:value])return nil;
  NSData *bytes=[NSJSONSerialization dataWithJSONObject:value options:0 error:nil];
  return bytes.length&&bytes.length<=2097152?[NSJSONSerialization JSONObjectWithData:bytes options:0 error:nil]:nil;
}
static BOOL matches(NSString *value, NSString *pattern) {
  if (![value isKindOfClass:NSString.class]) return NO;
  NSRange r = [value rangeOfString:pattern options:NSRegularExpressionSearch];
  return r.location == 0 && r.length == value.length;
}
static BOOL validCredential(id value) { return matches(value, @"[A-Za-z0-9_-]{43}"); }
static BOOL validEpExchangeNumber(id value, int64_t minimum) {
 return [value isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)value)!=CFBooleanGetTypeID() &&
  [value longLongValue]>=minimum && [value longLongValue]<=9007199254740991LL && [value isEqual:@([value longLongValue])];
}
static const NSInteger FirstEventScoutBuild = 61099;
static NSString *scoutBuild(void) {
 id build=NSBundle.mainBundle.infoDictionary[@"CFBundleVersion"];
 return matches(build,@"[1-9][0-9]{0,7}")?build:@"0";
}
static BOOL validScoutEventNumber(id value) {
 return validEpExchangeNumber(value,1)&&[value longLongValue]<=UINT32_MAX;
}
static BOOL scoutEventMatches(id response,NSNumber *expected) {
 return expected?validScoutEventNumber(response)&&[response isEqual:expected]:response==nil;
}
static BOOL validEpExchangeCatalog(NSDictionary *reply) {
 id offers=reply[@"offers"],window=reply[@"window"];
 if(![offers isKindOfClass:NSArray.class]||[offers count]>20)return NO;
 if(window==NSNull.null)return [offers count]==0;
 id available=reply[@"available_ep"],earned=reply[@"earned_ep"],granted=reply[@"granted_ep"]?:@0;
 if(![window isKindOfClass:NSDictionary.class]||!matches(window[@"pack_id"],@"[a-z0-9][a-z0-9-]{0,119}")||
    !validEpExchangeNumber(window[@"revision"],1)||!validEpExchangeNumber(available,0)||
    !validEpExchangeNumber(earned,0)||!validEpExchangeNumber(granted,0)||
    [available longLongValue]>[earned longLongValue]+[granted longLongValue])return NO;
 for(id offer in offers){
  if(![offer isKindOfClass:NSDictionary.class]||!matches(offer[@"offer_id"],@"[a-z0-9][a-z0-9-]{0,119}")||
     ![offer[@"label"]isKindOfClass:NSString.class]||![offer[@"label"]length]||[offer[@"label"]length]>120||
     !validEpExchangeNumber(offer[@"amount"],1)||!validEpExchangeNumber(offer[@"cost_ep"],1)||
     ![offer[@"redeemed"]isKindOfClass:NSNumber.class]||
     CFGetTypeID((__bridge CFTypeRef)offer[@"redeemed"])!=CFBooleanGetTypeID())return NO;
 }
 return YES;
}
static NSString *credentialFingerprint(NSString *credential) {
  NSData *data=[credential dataUsingEncoding:NSUTF8StringEncoding];uint8_t bytes[CC_SHA256_DIGEST_LENGTH];
  CC_SHA256(data.bytes,(CC_LONG)data.length,bytes);NSMutableString *hex=[NSMutableString string];
  for(unsigned i=0;i<sizeof(bytes);++i)[hex appendFormat:@"%02x",bytes[i]];return hex;
}
static BOOL validOwner(NSDictionary *r) {
  return [r isKindOfClass:NSDictionary.class] && validCredential(r[@"credential"]) &&
    matches(r[@"player_id"], @"[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}") &&
    matches(r[@"player_code"], @"SAO-[0-9A-F]{20}");
}

BOOL SAOAccountResetMatches(NSDictionary *record,NSString *owner,NSString *fingerprint){
 return validOwner(record)&&matches(owner,@"[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}")&&
  matches(fingerprint,@"[a-f0-9]{64}")&&[record[@"player_id"]isEqual:owner]&&[credentialFingerprint(record[@"credential"])isEqual:fingerprint];
}
@implementation SAOKeychainVault {
  NSString *_service;
}
- (instancetype)initWithService:(NSString *)service {
  if ((self = [super init])) _service = [service copy];
  return self;
}
- (NSDictionary *)query {
  return @{(__bridge id)kSecClass:(__bridge id)kSecClassGenericPassword,
           (__bridge id)kSecAttrService:_service, (__bridge id)kSecAttrAccount:@"registered-owner-v1"};
}
- (NSDictionary *)load:(NSError **)error {
  NSMutableDictionary *q = [[self query] mutableCopy];
  q[(__bridge id)kSecReturnData] = @YES;
  q[(__bridge id)kSecMatchLimit] = (__bridge id)kSecMatchLimitOne;
  CFTypeRef result = NULL;
  OSStatus code = SecItemCopyMatching((__bridge CFDictionaryRef)q, &result);
  if (code == errSecItemNotFound) return nil;
  if (code != errSecSuccess) { if (error) *error = failure(100); return nil; }
  NSData *data = CFBridgingRelease(result);
  id value = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
  if (![value isKindOfClass:NSDictionary.class] || !validCredential(value[@"credential"])) {
    if (error) *error = failure(101);
    return nil;
  }
  return value;
}
- (BOOL)store:(NSDictionary *)record error:(NSError **)error {
  if (!validCredential(record[@"credential"])) { if (error) *error = failure(102); return NO; }
  NSData *data = [NSJSONSerialization dataWithJSONObject:record options:0 error:nil];
  if (!data || data.length > 4096) { if (error) *error = failure(103); return NO; }
  NSDictionary *update = @{(__bridge id)kSecValueData:data};
  OSStatus code = SecItemUpdate((__bridge CFDictionaryRef)[self query], (__bridge CFDictionaryRef)update);
  if (code == errSecItemNotFound) {
    NSMutableDictionary *q = [[self query] mutableCopy];
    [q addEntriesFromDictionary:update];
    q[(__bridge id)kSecAttrAccessible] = (__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly;
    code = SecItemAdd((__bridge CFDictionaryRef)q, NULL);
  }
  if (code != errSecSuccess && error) *error = failure(104);
  return code == errSecSuccess;
}
- (BOOL)archiveAndForgetOwner:(NSString *)owner fingerprint:(NSString *)fingerprint error:(NSError **)error {
 NSError *problem=nil;NSDictionary *record=[self load:&problem];
 if(problem||!SAOAccountResetMatches(record,owner,fingerprint)){if(error)*error=problem?:failure(105);return NO;}
 SAOKeychainVault *archive=[[SAOKeychainVault alloc]initWithService:[_service stringByAppendingFormat:@".reset-backup.%@",owner]];
 NSDictionary *prior=[archive load:&problem];
 if(problem||(prior&&![prior isEqual:record])||(!prior&&![archive store:record error:&problem])||
   ![[archive load:&problem]isEqual:record]||problem){if(error)*error=problem?:failure(106);return NO;}
 // Re-read immediately before deleting. A different active account is never
 // cleared by an old reset IPA, even after another account has registered.
 if(![[self load:&problem]isEqual:record]||problem){if(error)*error=problem?:failure(107);return NO;}
 OSStatus code=SecItemDelete((__bridge CFDictionaryRef)[self query]);
 if(code!=errSecSuccess||[self load:&problem]||problem){if(error)*error=problem?:failure(108);return NO;}
 return YES;
}
@end

// Per-request bounded buffering prevents an untrusted response from growing
// without bound. No cookie jar, credential storage, redirects or trust overrides.
@interface SAOBoundedSession : NSObject <NSURLSessionDataDelegate>
@property(nonatomic, strong) NSURLSession *session;
@property(nonatomic, strong) NSMutableDictionary<NSNumber *, NSMutableData *> *buffers;
@property(nonatomic, strong) NSMutableDictionary<NSNumber *, id> *callbacks;
@property(nonatomic, strong) NSMutableDictionary<NSNumber *, NSNumber *> *statuses;
- (void)send:(NSURLRequest *)request complete:(void (^)(NSInteger, NSData *, NSError *))complete;
@end
@implementation SAOBoundedSession
- (instancetype)init {
  if ((self = [super init])) {
    _buffers = [NSMutableDictionary dictionary]; _callbacks = [NSMutableDictionary dictionary]; _statuses = [NSMutableDictionary dictionary];
    NSURLSessionConfiguration *c = NSURLSessionConfiguration.ephemeralSessionConfiguration;
    c.HTTPCookieStorage = nil; c.HTTPShouldSetCookies = NO; c.URLCredentialStorage = nil; c.URLCache = nil;
    c.timeoutIntervalForRequest = 15; c.timeoutIntervalForResource = 25;
    NSOperationQueue *q = [NSOperationQueue new]; q.maxConcurrentOperationCount = 1;
    _session = [NSURLSession sessionWithConfiguration:c delegate:self delegateQueue:q];
  }
  return self;
}
- (void)send:(NSURLRequest *)request complete:(void (^)(NSInteger, NSData *, NSError *))complete {
  NSURLSessionDataTask *task = [_session dataTaskWithRequest:request];
  @synchronized(self) { _buffers[@(task.taskIdentifier)] = [NSMutableData data]; _callbacks[@(task.taskIdentifier)] = [complete copy]; }
  [task resume];
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request completionHandler:(void (^)(NSURLRequest *))completionHandler {
  completionHandler(nil);
}
- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)task didReceiveResponse:(NSURLResponse *)response completionHandler:(void (^)(NSURLSessionResponseDisposition))complete {
  @synchronized(self) { _statuses[@(task.taskIdentifier)] = @([(NSHTTPURLResponse *)response statusCode]); }
  complete(response.expectedContentLength > (int64_t)responseLimit(task.originalRequest.URL) ?
    NSURLSessionResponseCancel : NSURLSessionResponseAllow);
}
- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)task didReceiveData:(NSData *)data {
  @synchronized(self) {
    NSMutableData *buffer = _buffers[@(task.taskIdentifier)];
    if (data.length > responseLimit(task.originalRequest.URL) - buffer.length) [task cancel]; else [buffer appendData:data];
  }
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
  void (^complete)(NSInteger, NSData *, NSError *);
  NSData *data; NSInteger status;
  @synchronized(self) {
    NSNumber *key = @(task.taskIdentifier); complete = _callbacks[key]; data = [_buffers[key] copy]; status = [_statuses[key] integerValue];
    [_callbacks removeObjectForKey:key]; [_buffers removeObjectForKey:key]; [_statuses removeObjectForKey:key];
  }
  if (complete) complete(status, data, error);
}
@end

@interface SAOBackendClient ()
- (void)registerWithEnrollment:(SAOStartupLedger * _Nullable)ledger completion:(SAOReply)completion;
- (BOOL)weaponScoutPending:(NSString *)owner;
@end
static NSInteger freeCheckoutPackAmount(NSString *product) {
  if(![product isKindOfClass:NSString.class])return 0;
  return [@{@"md-5":@5,@"md-25":@25,@"md-50":@50,@"md-125":@125,@"md-250":@250,
    @"md-360":@360,@"md-700":@700,@"bundle-9502901":@75,@"bundle-9500901":@175,@"bundle-9502601":@450,
#define SAOMD_DIAMOND_OFFER(sku, checkout, diamonds, name, description, art, banner) @checkout:@(diamonds),
#include "../data/RestoredDiamondShopOffers.inc"
#undef SAOMD_DIAMOND_OFFER
  }[product] integerValue];
}
@implementation SAOBackendClient {
  id<SAOAccountVault> _vault;
  SAOSend _sender;
  SAOBoundedSession *_http;
  dispatch_queue_t _queue;
  BOOL _registering;
  NSURL *_journalDirectory;
  NSMutableSet<NSString *> *_activeMutations;
  SAOScoutJournal *_scoutJournal;
  SAOWeaponScoutJournal *_weaponScoutJournal;
  BOOL _coopClosed;
}
- (instancetype)initWithVault:(id<SAOAccountVault>)vault sender:(SAOSend)sender {
  NSURL *directory = [[[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask] firstObject] URLByAppendingPathComponent:@"SAOMDOnline/registered-requests-v1" isDirectory:YES];
  return [self initWithVault:vault sender:sender journalDirectory:directory];
}
- (instancetype)initWithVault:(id<SAOAccountVault>)vault sender:(SAOSend)sender journalDirectory:(NSURL *)directory {
  if ((self = [super init])) {
    _vault = vault; _queue = dispatch_queue_create("org.saomd.backend.serial", DISPATCH_QUEUE_SERIAL);
    _journalDirectory = [directory copy]; _activeMutations = [NSMutableSet set];
    _scoutJournal=[[SAOScoutJournal alloc]initWithDirectory:directory];
    _weaponScoutJournal=[[SAOWeaponScoutJournal alloc]initWithDirectory:directory];
    if (sender) _sender = [sender copy];
    else { _http = [SAOBoundedSession new]; SAOBoundedSession *http = _http;
      _sender = ^(NSURLRequest *request, void (^complete)(NSInteger, NSData *, NSError *)) { [http send:request complete:complete]; };
    }
  }
  return self;
}
- (void)close { @synchronized(self){_coopClosed=YES;} [_http.session invalidateAndCancel]; }
- (NSDictionary *)existingPublicOwner:(NSError **)error {
  NSDictionary *record = [_vault load:error];
  if (!record) return nil;
  if (!validOwner(record)) { if (error) *error = failure(105); return nil; }
  return @{@"player_id":record[@"player_id"], @"player_code":record[@"player_code"]};
}
- (void)finish:(SAOReply)completion reply:(NSDictionary *)reply error:(NSError *)error {
  dispatch_async(dispatch_get_main_queue(), ^{ completion(reply, error); });
}
- (void)sendPath:(NSString *)path method:(NSString *)method body:(NSDictionary *)body credential:(NSString *)token completion:(SAOReply)completion {
  NSURL *url = [NSURL URLWithString:[Origin stringByAppendingString:path]];
  if (![url.scheme isEqualToString:@"https"] || ![url.host isEqualToString:@"dwttylsjxqgpukszxayf.supabase.co"] || url.user || url.password || url.fragment) {
    completion(nil, failure(106)); return;
  }
  NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
  request.HTTPMethod = method; request.cachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
  [request setValue:@"application/json" forHTTPHeaderField:@"Accept"];
  id build = NSBundle.mainBundle.infoDictionary[@"CFBundleVersion"];
  if (matches(build, @"[1-9][0-9]{0,9}")) [request setValue:build forHTTPHeaderField:@"X-SAOMD-Client-Build"];
  if ([path isEqual:@"/saomd-gameplay/exchange-offers"]) [request setValue:@"3" forHTTPHeaderField:@"X-SAOMD-Exchange-Catalog"];
  if ([path isEqual:@"/saomd-missions/action"]) [request setValue:@"1" forHTTPHeaderField:@"X-SAOMD-Gift-Col"];
  if (token) [request setValue:[@"Bearer " stringByAppendingString:token] forHTTPHeaderField:@"Authorization"];
  if (body) {
    NSData *data = [NSJSONSerialization dataWithJSONObject:body options:NSJSONWritingSortedKeys error:nil];
    NSUInteger limit=([path isEqual:@"/saomd-weapon-scout/draw"]||[path hasPrefix:@"/saomd-gameplay/"])&&[method isEqual:@"POST"]?2097152:4096;
    if ([path isEqual:@"/saomd-api/v1/device-transfer/issue"]) limit=2098176;
    if (!data || data.length > limit) { completion(nil, failure(107)); return; }
    request.HTTPBody = data; [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
  }
  _sender(request, ^(NSInteger status, NSData *data, NSError *error) {
    dispatch_async(self->_queue, ^{
      BOOL createdRegistration=status==201&&[path isEqual:@"/saomd-bootstrap/register"]&&[method isEqual:@"POST"];
      if (error || (status != 200&&!createdRegistration) || data.length < 2 || data.length > responseLimit(url)) {
        if (!error && status>=400 && status<=499 && [path hasPrefix:@"/saomd-api/v1/device-transfer/"]) {
          id problem = data.length<=2048 ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
          id detail = [problem isKindOfClass:NSDictionary.class] ? problem[@"detail"] : nil;
          if ([detail isKindOfClass:NSString.class] && [detail length]<=200) {
            completion(nil,[NSError errorWithDomain:@"org.saomd.transfer" code:status userInfo:@{NSLocalizedDescriptionKey:detail}]);
            return;
          }
        }
        completion(nil, failure(108)); return;
      }
      id reply = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
      // The original item-inventory endpoint returns a bare paginated array.
      // Accept it only for this internally generated fixed route, never as a
      // generic relaxation of the owner-scoped dictionary contracts.
      if ([reply isKindOfClass:NSArray.class] && matches(path,@"/saomd-api/v1/item-inventory\\?limit=200&offset=[0-9]{1,5}"))
        reply=@{@"ios_item_rows":reply};
      if (![reply isKindOfClass:NSDictionary.class]) { completion(nil, failure(109)); return; }
      completion(reply, nil);
    });
  });
}
- (void)registerFreshPlayerWithCompletion:(SAOReply)completion {
  [self registerWithEnrollment:nil completion:completion];
}
- (void)registerFreshPlayerWithLedger:(SAOStartupLedger *)ledger completion:(SAOReply)completion {
  if(!ledger){[self finish:completion reply:nil error:failure(140)];return;}
  [self registerWithEnrollment:ledger completion:completion];
}
- (void)registerWithEnrollment:(SAOStartupLedger *)ledger completion:(SAOReply)completion {
  dispatch_async(_queue, ^{
    if (self->_registering) { [self finish:completion reply:nil error:failure(110)]; return; }
    NSError *error = nil; NSDictionary *saved = [self->_vault load:&error];
    if (error) { [self finish:completion reply:nil error:error]; return; }
    NSDictionary *fresh=[ledger freshRegistrationState];NSString *enrollment=fresh[@"enrollment"];
    if(ledger&&(!enrollment||(saved&&![saved[@"ios_enrollment"] isEqual:enrollment]))){
      [self finish:completion reply:nil error:failure(140)];return;
    }
    if (validOwner(saved)) {
      if(ledger){
        NSString *fingerprint=credentialFingerprint(saved[@"credential"]);
        NSDictionary *bound=[ledger snapshotForOwner:saved[@"player_id"]];
        BOOL complete=[bound[@"phase"] isEqual:@"COMPLETE"]&&[bound[@"fingerprint"] isEqual:fingerprint];
        if(!complete&&![ledger bindOwner:saved[@"player_id"] fingerprint:fingerprint created:NO error:&error]){
          [self finish:completion reply:nil error:error?:failure(140)];return;
        }
      }
      NSMutableDictionary *receipt = [[self existingPublicOwner:&error] mutableCopy];receipt[@"created"]=@NO;
      [self finish:completion reply:receipt error:error]; return;
    }
    if (saved && (!validCredential(saved[@"credential"]) || saved[@"player_id"] || saved[@"player_code"])) {
      [self finish:completion reply:nil error:failure(111)]; return;
    }
    if (!saved) {
      uint8_t bytes[32];
      if (SecRandomCopyBytes(kSecRandomDefault, sizeof(bytes), bytes) != errSecSuccess) { [self finish:completion reply:nil error:failure(112)]; return; }
      NSString *credential = [[[NSData dataWithBytes:bytes length:sizeof(bytes)] base64EncodedStringWithOptions:0] stringByReplacingOccurrencesOfString:@"=" withString:@""];
      credential = [[credential stringByReplacingOccurrencesOfString:@"+" withString:@"-"] stringByReplacingOccurrencesOfString:@"/" withString:@"_"];
      saved = @{@"credential":credential};
      if(ledger)saved=@{@"credential":credential,@"ios_enrollment":enrollment};
      if (![self->_vault store:saved error:&error]) { [self finish:completion reply:nil error:error]; return; }
    }
    if(ledger&&![ledger recordRegistrationRequest:credentialFingerprint(saved[@"credential"]) enrollment:enrollment error:&error]){
      [self finish:completion reply:nil error:error?:failure(140)];return;
    }
    self->_registering = YES;
    NSString *credential = saved[@"credential"];
    [self sendPath:@"/saomd-bootstrap/register" method:@"POST" body:@{@"credential":credential, @"protocol":@1, @"client_build":@(ContractBuild)} credential:nil completion:^(NSDictionary *reply, NSError *requestError) {
      self->_registering = NO;
      NSMutableDictionary *bound = [reply mutableCopy]; bound[@"credential"] = credential;
      if(ledger)bound[@"ios_enrollment"]=enrollment;
      if (requestError || !validOwner(bound) || ![reply[@"protocol"] isKindOfClass:NSNumber.class]||
          CFGetTypeID((__bridge CFTypeRef)reply[@"protocol"])==CFBooleanGetTypeID()||![reply[@"protocol"] isEqual:@1]||
          ![reply[@"client_build"] isKindOfClass:NSNumber.class]||![reply[@"client_build"] isEqual:@(ContractBuild)]||
          ![reply[@"created"] isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)reply[@"created"])!=CFBooleanGetTypeID()) {
        [self finish:completion reply:nil error:requestError ?: failure(113)]; return;
      }
      NSError *saveError = nil;
      NSDictionary *current=[self->_vault load:&saveError];
      if(saveError||![current[@"credential"] isEqual:credential]||
         (ledger&&(![current[@"ios_enrollment"] isEqual:enrollment]||
           ![[ledger freshRegistrationState][@"enrollment"] isEqual:enrollment]))||
         (current[@"player_id"]&&(![current[@"player_id"] isEqual:bound[@"player_id"]]||
           ![current[@"player_code"] isEqual:bound[@"player_code"]]))){
        [self finish:completion reply:nil error:saveError?:failure(140)];return;
      }
      if (![self->_vault store:bound error:&saveError]) { [self finish:completion reply:nil error:saveError]; return; }
      if(ledger&&![ledger bindOwner:bound[@"player_id"] fingerprint:credentialFingerprint(credential) created:[reply[@"created"] boolValue] error:&saveError]){
        [self finish:completion reply:nil error:saveError?:failure(140)];return;
      }
      NSMutableDictionary *receipt = [[self existingPublicOwner:&saveError] mutableCopy];receipt[@"created"]=reply[@"created"];
      [self finish:completion reply:receipt error:saveError];
    }];
  });
}
- (void)readEntryPolicyWithCompletion:(SAOReply)completion {
  dispatch_async(_queue, ^{
    [self sendPath:@"/saomd-bootstrap/entry" method:@"GET" body:nil credential:nil completion:^(NSDictionary *reply, NSError *error) {
      [self finish:completion reply:reply error:error];
    }];
  });
}
- (void)readPath:(NSString *)path completion:(SAOReply)completion {
  BOOL ownedProfileRead = [@[@"/saomd-api/v1/owned-profile", @"/saomd-api/v1/owned-profile?recover_social=1",
    SAOGuildWalletRecoveryProfilePath] containsObject:path];
  NSSet *allowed = [NSSet setWithArray:@[@"/saomd-rank/profile", @"/saomd-rank/extra-progress", @"/saomd-api/v1/me", @"/saomd-api/v1/player-state", @"/saomd-api/v1/story/progress", @"/saomd-api/v1/town/hub", @"/saomd-api/v1/scout/catalog", @"/saomd-api/v1/scout/catalog?capability=step_up_v1", @"/saomd-weapon-scout/catalog", @"/saomd-multiplayer/identity", @"/saomd-shop/catalog", @"/saomd-tutorial-scout/catalog"]];
  BOOL scopedScoutCatalog=matches(path,@"^/saomd-medal-scout/(catalog|item-catalog)[?]build=[1-9][0-9]{0,7}&event_id=[1-9][0-9]{0,9}$");
  BOOL legacyMedalCatalog=matches(path,@"^/saomd-medal-scout/catalog[?]build=[1-9][0-9]{0,7}$");
  NSNumber *event=scopedScoutCatalog?@([path componentsSeparatedByString:@"&event_id="].lastObject.longLongValue):nil;
  BOOL itemCatalog=scopedScoutCatalog&&[path hasPrefix:@"/saomd-medal-scout/item-catalog?"];
  BOOL materialCatalog=matches(path,@"^/saomd-medal-scout/material-catalog[?]build=[1-9][0-9]{0,7}&event_id=[1-9][0-9]{0,9}$");
  NSNumber *materialEvent=materialCatalog?@([path componentsSeparatedByString:@"&event_id="].lastObject.longLongValue):nil;
  if(materialCatalog&&(!validScoutEventNumber(materialEvent)||scoutBuild().integerValue<61105)){
    [self finish:completion reply:nil error:failure(114)];return;
  }
  if((scopedScoutCatalog&&(!validScoutEventNumber(event)||scoutBuild().integerValue<FirstEventScoutBuild))||
     (legacyMedalCatalog&&scoutBuild().integerValue>=FirstEventScoutBuild)){
    [self finish:completion reply:nil error:failure(114)];return;
  }
  BOOL medalCatalog=scopedScoutCatalog||legacyMedalCatalog;
  BOOL crystalCatalog=matches(path,@"^/saomd-gameplay/event-weapon-crystals[?]event_id=[1-9][0-9]{0,9}$");
  BOOL crystalScoutList=[path isEqual:@"/saomd-gameplay/weapon-crystal-scouts"];
  NSString *build=scoutBuild();
  BOOL characterCrystalScoutList=build.integerValue>=61108&&matches(path,@"^/saomd-medal-scout/record-crystal-catalog[?]build=[1-9][0-9]{0,7}$")&&
    [[path componentsSeparatedByString:@"?build="].lastObject isEqual:build];
  NSNumber *crystalEvent=crystalCatalog?@([path componentsSeparatedByString:@"event_id="].lastObject.longLongValue):nil;
  if(crystalCatalog&&!validScoutEventNumber(crystalEvent)){[self finish:completion reply:nil error:failure(114)];return;}
  BOOL treasure=matches(path,@"^/saomd-gameplay/treasure[?]run_id=[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$");
  if (!ownedProfileRead && ![allowed containsObject:path] && !medalCatalog && !materialCatalog && !crystalCatalog && !crystalScoutList && !characterCrystalScoutList && !treasure && !matches(path,@"^/saomd-rank/ranking/catalog[?]build=[1-9][0-9]{0,7}$")) {
    [self finish:completion reply:nil error:failure(114)]; return;
  }
  dispatch_async(_queue, ^{
    NSError *error = nil; NSDictionary *owner = [self->_vault load:&error];
    if (error || !validOwner(owner)) { [self finish:completion reply:nil error:error ?: failure(115)]; return; }
    [self sendPath:path method:@"GET" body:nil credential:owner[@"credential"] completion:^(NSDictionary *reply, NSError *requestError) {
      id responseOwner = reply[@"player_id"] ?: reply[@"playerId"];
      if ([reply[@"player"] isKindOfClass:NSDictionary.class]) responseOwner = reply[@"player"][@"id"];
      if ([path isEqual:@"/saomd-api/v1/me"]) responseOwner = reply[@"id"];
      BOOL ownerRequired = ownedProfileRead || [@[@"/saomd-rank/extra-progress", @"/saomd-api/v1/me", @"/saomd-api/v1/player-state", @"/saomd-api/v1/story/progress", @"/saomd-tutorial-scout/catalog"] containsObject:path];
      if ((responseOwner || ownerRequired || medalCatalog || materialCatalog || crystalCatalog || crystalScoutList || characterCrystalScoutList || treasure) && ![responseOwner isEqual:owner[@"player_id"]]) requestError = requestError?:failure(116);
      if(medalCatalog&&!requestError&&(![self scoutOwnerStillCurrent:owner]||
         ![reply[@"scope"]isEqual:itemCatalog?@"registered-item-scout":@"registered-medal-scout"]||
         !scoutEventMatches(reply[@"event_id"],event)||![reply[@"banners"]isKindOfClass:NSArray.class]))requestError=failure(116);
      if(crystalCatalog&&!requestError&&(![self scoutOwnerStillCurrent:owner]||
         ![reply[@"scope"]isEqual:@"registered-event-weapon-crystals"]||
         !scoutEventMatches(reply[@"event_id"],crystalEvent)||![reply[@"offers"]isKindOfClass:NSArray.class]))requestError=failure(116);
      if(crystalScoutList&&!requestError&&(![self scoutOwnerStillCurrent:owner]||
         ![reply[@"scope"]isEqual:@"registered-weapon-crystal-scouts"]||![reply[@"version"]isEqual:@1]||
         ![reply[@"build"]isEqual:@555]||![reply[@"catalogs"]isKindOfClass:NSArray.class]||
         [reply[@"catalogs"]count]>32))requestError=failure(116);
      if(characterCrystalScoutList&&!requestError&&(![self scoutOwnerStillCurrent:owner]||
         ![reply[@"scope"]isEqual:@"registered-character-record-crystals"]||![reply[@"version"]isEqual:@1]||
         ![reply[@"build"]isEqual:@(build.integerValue)]||![reply[@"catalogs"]isKindOfClass:NSArray.class]||
         [reply[@"catalogs"]count]>32))requestError=failure(116);
      if(materialCatalog&&!requestError&&(![self scoutOwnerStillCurrent:owner]||
         ![reply[@"scope"]isEqual:@"registered-material-ticket-scout"]||
         !scoutEventMatches(reply[@"event_id"],materialEvent)||![reply[@"banners"]isKindOfClass:NSArray.class]))requestError=failure(116);
      if ([path isEqual:@"/saomd-api/v1/story/progress"] && !requestError && !SAOValidStoryProgress(reply,owner[@"player_id"])) requestError = failure(128);
      if ([path isEqual:@"/saomd-rank/profile"]&&!requestError&&!SAOValidQuestRankReply(reply,owner[@"player_id"]))requestError=failure(128);
      [self finish:completion reply:requestError ? nil : reply error:requestError];
    }];
  });
}
- (void)requestSocialAction:(NSString *)action input:(NSDictionary *)input completion:(SAOReply)completion {
 NSSet *allowed=[NSSet setWithArray:@[@"following",@"followers",@"recommended",@"follow",@"unfollow",@"remove-follower",
  @"counts",@"supporters",@"profiles",@"playable-friends",@"coop-history",@"record-coop-history",@"guild-castle-depart",@"login-bonus",
  @"guild-castle-status",@"guild-castle-ready",@"guild-castle-reset",@"guild-castle-invite",
  @"follow-notifications",@"notifications",@"read-notifications",@"guild-directory",@"guild-directory-by-id",@"guild-search",@"friend-guilds",@"guild-home",@"guild-state",
  @"guild-create",@"guild-edit",@"guild-board",@"guild-join",@"guild-leave",@"guild-kick",@"guild-decide",
  @"guild-role",@"guild-chat",@"guild-chat-send",@"guild-requests",@"guild-management",@"guild-own-requests",@"guild-invitations",
  @"guild-invite",@"guild-cancel-invite",@"guild-accept-invite",@"guild-cancel-join",
  @"guild-shop",@"guild-invest",@"guild-backgrounds",@"guild-background-set",@"guild-background-upgrade",
  @"guild-missions",@"guild-mission-claim",@"guild-bingo-rewards",@"guild-mission-contributions"]];
 NSDictionary *body=@{@"action":action?:@"",@"input":input?:@{}};
 NSData *bytes=[NSJSONSerialization isValidJSONObject:body]?[NSJSONSerialization dataWithJSONObject:body options:0 error:nil]:nil;
 if(![allowed containsObject:action]||!bytes||bytes.length>4096){
  [self finish:completion reply:nil error:failure(114)];return;
 }
 dispatch_async(_queue,^{
  NSError *error=nil;NSDictionary *owner=[self->_vault load:&error];
  if(error||!validOwner(owner)){[self finish:completion reply:nil error:error?:failure(115)];return;}
  [self sendPath:@"/saomd-api/v1/social/native" method:@"POST" body:body credential:owner[@"credential"]
   completion:^(NSDictionary *reply,NSError *requestError){
    if(!requestError&&(![reply[@"player_id"] isEqual:owner[@"player_id"]]||![reply[@"action"] isEqual:action]||
      ![reply[@"native"] isKindOfClass:NSDictionary.class]))requestError=failure(116);
    [self finish:completion reply:requestError?nil:reply[@"native"] error:requestError];
   }];
 });
}
- (void)issueDeviceTransfer:(NSDictionary *)packet password:(NSString *)password completion:(SAOReply)completion {
  dispatch_async(_queue,^{
    NSError *error=nil;
    NSDictionary *record=[self->_vault load:&error];
    if(error||!validOwner(record)){[self finish:completion reply:nil error:error?:failure(115)];return;}
    [self sendPath:@"/saomd-api/v1/device-transfer/issue" method:@"POST"
      body:@{@"platform":@"ios",@"password":password,@"packet":packet} credential:record[@"credential"]
      completion:^(NSDictionary *reply,NSError *problem){[self finish:completion reply:reply error:problem];}];
  });
}
- (void)previewDeviceTransfer:(NSDictionary *)input completion:(SAOReply)completion {
  dispatch_async(_queue,^{
    [self sendPath:@"/saomd-api/v1/device-transfer/preview" method:@"POST" body:input credential:nil
      completion:^(NSDictionary *reply,NSError *problem){[self finish:completion reply:reply error:problem];}];
  });
}
- (void)completeDeviceTransfer:(NSDictionary *)input completion:(SAOReply)completion {
  dispatch_async(_queue,^{
    [self sendPath:@"/saomd-api/v1/device-transfer/complete" method:@"POST" body:input credential:nil
      completion:^(NSDictionary *reply,NSError *problem){[self finish:completion reply:reply error:problem];}];
  });
}
- (void)readRankingEvent:(uint32_t)event completion:(SAOReply)completion {
 [self readRankingEvent:event run:nil completion:completion];
}
- (void)readRankingEvent:(uint32_t)event run:(NSString *)run completion:(SAOReply)completion {
 if(!event||(run&&!matches(run,@"^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$"))){[self finish:completion reply:nil error:failure(128)];return;}
 NSString *path=[NSString stringWithFormat:@"/saomd-rank/ranking/%u",event];
 if(run)path=[path stringByAppendingFormat:@"?run_id=%@",run];
 dispatch_async(_queue, ^{
  NSError *error=nil;NSDictionary *owner=[self->_vault load:&error];
  if(error||!validOwner(owner)){[self finish:completion reply:nil error:error?:failure(115)];return;}
  [self sendPath:path method:@"GET" body:nil credential:owner[@"credential"] completion:^(NSDictionary *reply,NSError *requestError){
   if(!requestError&&(![reply[@"scope"]isEqual:@"registered-ranking-event"]||![reply[@"player_id"]isEqual:owner[@"player_id"]]||![reply[@"event_id"]isEqual:@(event)]))requestError=failure(128);
   [self finish:completion reply:requestError?nil:reply error:requestError];
  }];
 });
}
- (void)queueRankingRewards:(uint32_t)event completion:(SAOReply)completion {
 if(!event){[self finish:completion reply:nil error:failure(128)];return;}
 dispatch_async(_queue, ^{
  NSError *error=nil;NSDictionary *owner=[self->_vault load:&error];
  if(error||!validOwner(owner)){[self finish:completion reply:nil error:error?:failure(115)];return;}
  [self sendPath:@"/saomd-rank/ranking-rewards" method:@"POST" body:@{@"event_id":@(event)} credential:owner[@"credential"] completion:^(NSDictionary *reply,NSError *requestError){
   if(!requestError&&(![reply[@"scope"]isEqual:@"registered-ranking-rewards"]||![reply[@"player_id"]isEqual:owner[@"player_id"]]||![reply[@"event_id"]isEqual:@(event)]))requestError=failure(128);
   [self finish:completion reply:requestError?nil:reply error:requestError];
  }];
 });
}
- (void)saveRankingResult:(NSString *)run evidence:(NSDictionary *)evidence completion:(SAOReply)completion {
 if(![[NSUUID alloc]initWithUUIDString:run]||![evidence isKindOfClass:NSDictionary.class]){[self finish:completion reply:nil error:failure(128)];return;}
 NSDictionary *body=@{@"run_id":[run copy],@"evidence":[evidence copy]};
 dispatch_async(_queue, ^{
  NSError *error=nil;NSDictionary *owner=[self->_vault load:&error];
  if(error||!validOwner(owner)){[self finish:completion reply:nil error:error?:failure(115)];return;}
  [self sendPath:@"/saomd-rank/ranking-result" method:@"POST" body:body credential:owner[@"credential"] completion:^(NSDictionary *reply,NSError *requestError){
   if(!requestError&&(![reply[@"scope"]isEqual:@"registered-ranking-event-result"]||![reply[@"player_id"]isEqual:owner[@"player_id"]]||![reply[@"run_id"]isEqual:run]))requestError=failure(128);
   [self finish:completion reply:requestError?nil:reply error:requestError];
  }];
 });
}
- (void)questRank:(NSDictionary *)selection complete:(BOOL)complete completion:(SAOReply)completion{
 if(!(complete?SAOValidQuestRankCompletion(selection):SAOValidQuestRankStart(selection))){[self finish:completion reply:nil error:failure(128)];return;}
 NSDictionary *frozen=weaponInput(selection);
 dispatch_async(_queue,^{NSError *error=nil;NSDictionary *owner=[self->_vault load:&error];
  if(error||!validOwner(owner)){[self finish:completion reply:nil error:error?:failure(115)];return;}
  NSString *path=complete?@"/saomd-rank/complete":@"/saomd-rank/start";
  NSString *build=NSBundle.mainBundle.infoDictionary[@"CFBundleVersion"];
  if(!complete&&matches(build,@"^[1-9][0-9]{0,7}$"))path=[path stringByAppendingFormat:@"?build=%@",build];
  [self sendPath:path method:@"POST" body:frozen credential:owner[@"credential"] completion:^(NSDictionary *reply,NSError *failureError){
   if(!failureError&&[reply[@"scope"]isEqual:@"registered-extra-quest-denial"]&&
      [reply[@"player_id"]isEqual:owner[@"player_id"]]&&[reply[@"run_id"]isEqual:frozen[@"run_id"]]&&
      [@[@"This daily Extra Quest was already cleared",@"This Extra Quest is outside its schedule",
        @"Shadowy Castle is unavailable on this build or outside its schedule",
        @"Clear the preceding Shadowy Castle checkpoint first"] containsObject:reply[@"message"]]){
    [self finish:completion reply:nil error:[NSError errorWithDomain:@"org.saomd.extra-quest-denied" code:1 userInfo:@{NSLocalizedDescriptionKey:reply[@"message"]}]];
    return;
   }
   if(!failureError&&(!SAOValidQuestRankReply(reply,owner[@"player_id"])||![reply[@"run_id"]isEqual:frozen[@"run_id"]]||
    (complete?reply[@"receipt"]==nil:![reply[@"started"]isEqual:@YES])))failureError=failure(128);
   [self finish:completion reply:failureError?nil:reply error:failureError];
  }];
 });
}
- (void)startQuestRank:(NSDictionary *)selection completion:(SAOReply)completion{[self questRank:selection complete:NO completion:completion];}
- (void)completeQuestRank:(NSDictionary *)selection completion:(SAOReply)completion{[self questRank:selection complete:YES completion:completion];}
- (void)gameplayPath:(NSString *)path body:(NSDictionary *)body completion:(SAOReply)completion {
 BOOL ability=[path isEqual:@"/saomd-gameplay/ability-profile"],pending=[path isEqual:@"/saomd-gameplay/pending"],execute=[path isEqual:@"/saomd-gameplay/execute"],ack=[path isEqual:@"/saomd-gameplay/ack"],cancel=[path isEqual:@"/saomd-gameplay/cancel-strengthen"];
 BOOL exchange=[path isEqual:@"/saomd-gameplay/exchange-offers"],read=pending||exchange;
 NSDictionary *frozen=body?weaponInput(body):nil;
 if((!ability&&!read&&!execute&&!ack&&!cancel)||(!read&&!frozen)){[self finish:completion reply:nil error:failure(128)];return;}
 dispatch_async(_queue,^{NSError *error=nil;NSDictionary *owner=[self->_vault load:&error];
  if(error||!validOwner(owner)){[self finish:completion reply:nil error:error?:failure(115)];return;}
  [self sendPath:path method:read?@"GET":@"POST" body:frozen credential:owner[@"credential"] completion:^(NSDictionary *reply,NSError *problem){
   NSString *scope=exchange?@"registered-gameplay-exchange-offers":ability?@"registered-gameplay-ability-profile":pending?@"registered-gameplay-pending":(execute?@"registered-gameplay-reply":(cancel?@"registered-gameplay-cancelled":@"registered-gameplay-ack"));
   if(!problem&&(![reply[@"version"]isEqual:@1]||![reply[@"build"]isEqual:@555]||![reply[@"scope"]isEqual:scope]||![reply[@"player_id"]isEqual:owner[@"player_id"]]||
    (!read&&!ability&&![reply[@"request_key"]isEqual:frozen[@"request_key"]])||(ack&&![reply[@"acknowledged"]isEqual:@YES])||
    (pending&&(![reply[@"pending"]isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)reply[@"pending"])!=CFBooleanGetTypeID()))||
    (cancel&&(![reply[@"cancelled"]isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)reply[@"cancelled"])!=CFBooleanGetTypeID()))))problem=failure(128);
   [self finish:completion reply:problem?nil:reply error:problem];
  }];
 });
}
- (void)abilityProfile:(NSNumber *)master completion:(SAOReply)completion{[self gameplayPath:@"/saomd-gameplay/ability-profile" body:@{@"master_character_id":master}completion:completion];}
- (void)executeGameplay:(NSDictionary *)request completion:(SAOReply)completion{[self gameplayPath:@"/saomd-gameplay/execute" body:request completion:completion];}
- (void)exchangeOffersWithCompletion:(SAOReply)completion{[self gameplayPath:@"/saomd-gameplay/exchange-offers" body:nil completion:completion];}
- (void)rankingEpExchangePath:(NSString *)path event:(NSNumber *)event selection:(NSDictionary *)selection
                   completion:(SAOReply)completion {
 BOOL redeem=selection!=nil;
 dispatch_async(_queue,^{
  NSError *error=nil; NSDictionary *owner=[self->_vault load:&error];
  if(error||!validOwner(owner)){[self finish:completion reply:nil error:error?:failure(115)];return;}
  [self sendPath:path method:redeem?@"POST":@"GET" body:selection credential:owner[@"credential"]
      completion:^(NSDictionary *reply,NSError *problem){
   NSString *scope=redeem?@"ranking-ep-exchange-claim":@"ranking-ep-exchange";
   if(!problem&&(![[self->_vault load:nil]isEqual:owner]||![reply[@"scope"]isEqual:scope]||
     ![reply[@"player_id"]isEqual:owner[@"player_id"]]||![reply[@"event_id"]isEqual:event]||
     (!redeem&&!validEpExchangeCatalog(reply))||
     (redeem&&(![reply[@"pack_id"]isEqual:selection[@"pack_id"]]||
               ![reply[@"revision"]isEqual:selection[@"revision"]]||
               ![reply[@"offer_id"]isEqual:selection[@"offer_id"]]))))problem=failure(128);
   [self finish:completion reply:problem?nil:reply error:problem];
  }];
 });
}
- (void)readRankingEpExchange:(uint32_t)event completion:(SAOReply)completion {
 if(!event||event>INT32_MAX){[self finish:completion reply:nil error:failure(128)];return;}
 [self rankingEpExchangePath:[NSString stringWithFormat:@"/saomd-gameplay/ranking-ep-exchange?event_id=%u",event]
   event:@(event) selection:nil completion:completion];
}
- (void)redeemRankingEpExchange:(NSDictionary *)selection completion:(SAOReply)completion {
 NSDictionary *frozen=weaponInput(selection);
 if(!frozen||!validEpExchangeNumber(frozen[@"event_id"],1)||[frozen[@"event_id"]longLongValue]>INT32_MAX||
    !validEpExchangeNumber(frozen[@"revision"],1)||[frozen[@"revision"]longLongValue]>INT32_MAX||
    !matches(frozen[@"pack_id"],@"^[a-z0-9][a-z0-9-]{0,119}$")||!matches(frozen[@"offer_id"],@"^[a-z0-9][a-z0-9-]{0,119}$")||
    frozen.count!=4){[self finish:completion reply:nil error:failure(128)];return;}
 [self rankingEpExchangePath:@"/saomd-gameplay/ranking-ep-exchange/redeem"
   event:frozen[@"event_id"] selection:frozen completion:completion];
}
- (void)cancelUncommittedStrengthen:(NSDictionary *)request completion:(SAOReply)completion{[self gameplayPath:@"/saomd-gameplay/cancel-strengthen" body:request completion:completion];}
- (void)pendingGameplayWithCompletion:(SAOReply)completion{[self gameplayPath:@"/saomd-gameplay/pending" body:nil completion:completion];}
- (void)acknowledgeGameplay:(NSString *)key witness:(NSDictionary *)witness completion:(SAOReply)completion{
 if(!key||!witness){[self finish:completion reply:nil error:failure(128)];return;}[self gameplayPath:@"/saomd-gameplay/ack" body:@{@"request_key":key,@"witness":witness}completion:completion];
}
- (void)saveEstablishedName:(NSString *)name expectedName:(NSString *)previous
                     comment:(NSString *)comment expectedComment:(NSString *)previousComment
                       owner:(NSString *)player completion:(SAOReply)completion {
  dispatch_async(_queue, ^{
    NSDictionary *owner=[self->_vault load:nil];
    if(!validOwner(owner)||![owner[@"player_id"]isEqual:player]||!name.length||!previous.length||!comment||!previousComment||
       [self->_activeMutations containsObject:@"startup-name"]){
      [self finish:completion reply:nil error:failure(160)];return;
    }
    [self->_activeMutations addObject:@"startup-name"];
    NSDictionary *body=@{@"protocol":@1,@"build":@(ContractBuild),@"display_name":name,@"expected_name":previous,
      @"profile_comment":comment,@"expected_comment":previousComment};
    __block BOOL received=NO;
    [self sendPath:@"/saomd-api/v1/profile/name" method:@"POST" body:body credential:owner[@"credential"] completion:^(NSDictionary *receipt,NSError *error){
      if(received)return;received=YES;
      [self->_activeMutations removeObject:@"startup-name"];
      BOOL saved=!error&&[[self->_vault load:nil]isEqual:owner]&&
        [receipt[@"scope"]isEqual:@"registered-profile-name"]&&[receipt[@"version"]isEqual:@1]&&
        [receipt[@"build"]isEqual:@(ContractBuild)]&&[receipt[@"confirmed"]isEqual:@YES]&&
        [receipt[@"player_id"]isEqual:player]&&[receipt[@"display_name"]isEqual:name]&&[receipt[@"profile_comment"]isEqual:comment];
      [self finishCoop:completion owner:owner reply:saved?receipt:nil error:saved?nil:(error?:failure(164))];
    }];
  });
}
- (void)saveDisplayTitle:(uint32_t)title owner:(NSString *)player completion:(SAOReply)completion {
 dispatch_async(_queue, ^{
  NSDictionary *owner=[self->_vault load:nil];
  if(!validOwner(owner)||![owner[@"player_id"]isEqual:player]){
   [self finish:completion reply:nil error:failure(160)];return;
  }
  NSDictionary *request=@{@"protocol":@1,@"build":@(ContractBuild),@"title_id":@(title)};
  [self sendPath:@"/saomd-api/v1/profile/title" method:@"POST" body:request credential:owner[@"credential"]
      completion:^(NSDictionary *receipt,NSError *error){
   BOOL saved=!error&&[receipt[@"version"]isEqual:@1]&&[receipt[@"build"]isEqual:@(ContractBuild)]&&
    [receipt[@"scope"]isEqual:@"registered-display-title"]&&[receipt[@"player_id"]isEqual:player]&&
    [receipt[@"title_id"]isEqual:@(title)];
   [self finishCoop:completion owner:owner reply:saved?receipt:nil error:saved?nil:(error?:failure(164))];
  }];
 });
}
- (void)saveFreshStartupName:(NSString *)name owner:(NSString *)player ledger:(SAOStartupLedger *)ledger completion:(SAOReply)completion {
  dispatch_async(_queue, ^{
    NSDictionary *owner=[self->_vault load:nil];
    BOOL (^current)(void)=^BOOL{
      NSDictionary *fresh=[ledger snapshotForOwner:player];
      return validOwner(owner)&&[owner[@"player_id"] isEqual:player]&&[[self->_vault load:nil] isEqual:owner]&&
        [fresh[@"phase"] isEqual:@"ACCOUNT_BOUND"]&&[fresh[@"original_registration"][@"player_id"] isEqual:player];
    };
    if(!ledger||!current()||[self->_activeMutations containsObject:@"startup-name"]){[self finish:completion reply:nil error:failure(160)];return;}
    [self->_activeMutations addObject:@"startup-name"];
    void (^finish)(NSDictionary *,NSError *)=^(NSDictionary *reply,NSError *error){
      [self->_activeMutations removeObject:@"startup-name"];[self finish:completion reply:reply error:error];
    };
    __block BOOL receivedBefore=NO;
    [self sendPath:@"/saomd-api/v1/owned-profile" method:@"GET" body:nil credential:owner[@"credential"] completion:^(NSDictionary *before,NSError *error){
      if(receivedBefore)return;receivedBefore=YES;
      if(error||!current()||![before[@"scope"] isEqual:@"registered-owned-profile"]||![before[@"complete"] isEqual:@YES]||
        ![before[@"player"][@"id"] isEqual:player]){finish(nil,error?:failure(161));return;}
      NSDictionary *intent=[ledger snapshotForOwner:player][@"name_intent"];
      NSError *saveError=nil;
      if(!intent){
        if(![ledger recordNameIntent:name expectedName:before[@"player"][@"display_name"] owner:player error:&saveError]){finish(nil,saveError?:failure(162));return;}
        intent=[ledger snapshotForOwner:player][@"name_intent"];
      }
      if(![intent[@"display_name"] isEqual:name]){finish(nil,failure(163));return;}
      NSDictionary *body=@{@"protocol":@1,@"build":@(ContractBuild),@"display_name":name,@"expected_name":intent[@"expected_name"]};
      __block BOOL receivedPost=NO;
      [self sendPath:@"/saomd-api/v1/profile/name" method:@"POST" body:body credential:owner[@"credential"] completion:^(NSDictionary *receipt,NSError *postError){
        if(receivedPost)return;receivedPost=YES;
        if(postError||!current()||![receipt[@"scope"] isEqual:@"registered-profile-name"]||![receipt[@"player_id"] isEqual:player]||
          ![receipt[@"display_name"] isEqual:name]||![receipt[@"confirmed"] isEqual:@YES]||![receipt[@"version"] isEqual:@1]||![receipt[@"build"] isEqual:@(ContractBuild)]){
          finish(nil,postError?:failure(164));return;}
        __block BOOL receivedAfter=NO;
        [self sendPath:@"/saomd-api/v1/owned-profile" method:@"GET" body:nil credential:owner[@"credential"] completion:^(NSDictionary *after,NSError *afterError){
          if(receivedAfter)return;receivedAfter=YES;
          NSMutableDictionary *expected=[before mutableCopy],*p=[before[@"player"] mutableCopy];p[@"display_name"]=name;expected[@"player"]=p;
          if(afterError||!current()||![after isEqual:expected]){finish(nil,afterError?:failure(165));return;}
          NSError *verifyError=nil;
          if(![ledger recordVerifiedName:name owner:player error:&verifyError]){finish(nil,verifyError?:failure(166));return;}
          finish(after,nil);
        }];
      }];
    }];
  });
}
- (void)mutatePath:(NSString *)path body:(NSDictionary *)body expectedScope:(NSString *)scope completion:(SAOReply)completion {
  NSDictionary *scopes = @{@"/saomd-missions/action":@"registered-mission-gift-reply",
                           @"/saomd-shop/claim":@"registered-free-diamond-claim",
                           @"/saomd-tutorial-scout/claim":@"reconstructed-free-tutorial-scout",
                           @"/saomd-api/v1/story/clear":@"registered-main-story-progress"};
  // Only the verified idempotent routes are enabled here. Formation writes,
  // arbitrary action endpoints and unverified quest reward routes stay blocked.
  if (!scope || ![scope isEqual:scopes[path]] || ![body isKindOfClass:NSDictionary.class] ||
      body[@"credential"] || body[@"player_id"] || body[@"playerId"] || body[@"request_key"]) {
    [self finish:completion reply:nil error:failure(117)]; return;
  }
  if (!SAOValidMutation(path, body) || ![NSJSONSerialization isValidJSONObject:body]) { [self finish:completion reply:nil error:failure(107)]; return; }
  NSData *selection = [NSJSONSerialization dataWithJSONObject:body options:NSJSONWritingSortedKeys error:nil];
  if (selection.length > 4000) { [self finish:completion reply:nil error:failure(107)]; return; }
  body = [NSJSONSerialization JSONObjectWithData:selection options:0 error:nil];
  if ([path isEqual:@"/saomd-missions/action"] && ![body[@"operation"] isEqual:@"claim"]) {
    [self finish:completion reply:nil error:failure(118)]; return;
  }
  dispatch_async(_queue, ^{
    NSError *error = nil; NSDictionary *owner = [self->_vault load:&error];
    if (error || !validOwner(owner)) { [self finish:completion reply:nil error:error ?: failure(115)]; return; }
    if ([self->_activeMutations containsObject:path]) { [self finish:completion reply:nil error:failure(119)]; return; }
    NSURL *file = [self journalForPath:path];
    if ([path isEqual:@"/saomd-missions/action"]) {
      // Continue an existing receipt only for its own account and claim kind.
      // A pending Gift Box delivery cannot occupy Main or Daily's request slot.
      NSData *legacyBytes = [NSData dataWithContentsOfURL:file];
      NSDictionary *legacy = legacyBytes.length >= 2 && legacyBytes.length <= 8192 ?
        [NSJSONSerialization JSONObjectWithData:legacyBytes options:0 error:nil] : nil;
      BOOL matchingLegacy = [legacy isKindOfClass:NSDictionary.class] &&
        [legacy[@"player_id"] isEqual:owner[@"player_id"]] &&
        [legacy[@"path"] isEqual:path] && [legacy[@"selection"] isKindOfClass:NSDictionary.class] &&
        [legacy[@"selection"][@"kind"] isEqual:body[@"kind"]];
      if (!matchingLegacy)
        file = [self journalForPath:[NSString stringWithFormat:@"%@/%@/%@",path,owner[@"player_id"],body[@"kind"]]];
    }
    NSDictionary *pending = nil;
    if ([NSFileManager.defaultManager fileExistsAtPath:file.path]) {
      NSData *saved = [NSData dataWithContentsOfURL:file options:0 error:&error];
      if (!error && saved.length >= 2 && saved.length <= 8192) pending = [NSJSONSerialization JSONObjectWithData:saved options:0 error:&error];
      id savedSelection=[pending isKindOfClass:NSDictionary.class]?pending[@"selection"]:nil;
      BOOL sameSelection=[savedSelection isEqual:body];
      if (!sameSelection && [path isEqual:@"/saomd-missions/action"] && [body[@"kind"] isEqual:@"gifts"] &&
          [savedSelection isKindOfClass:NSDictionary.class] && SAOValidMutation(path,savedSelection)) {
        NSMutableDictionary *old=[savedSelection mutableCopy],*current=[body mutableCopy];
        [old removeObjectForKey:@"equipment"];[current removeObjectForKey:@"equipment"];
        sameSelection=[old isEqual:current];
      }
      if (error || ![pending isKindOfClass:NSDictionary.class] ||
          ![pending[@"player_id"] isEqual:owner[@"player_id"]] || ![pending[@"path"] isEqual:path] ||
          !sameSelection || !SAOValidRequestKey(path, pending[@"request_key"]) || ![pending[@"schema"] isEqual:@1]) {
        [self finish:completion reply:nil error:failure(120)]; return;
      }
    } else {
      NSString *key = NSUUID.UUID.UUIDString.lowercaseString;
      if ([path isEqual:@"/saomd-api/v1/story/clear"]) key = [@"story_" stringByAppendingString:key];
      pending = @{@"schema":@1, @"player_id":owner[@"player_id"], @"path":path,
                  @"selection":body, @"request_key":key};
      if (![self persistJournal:pending at:file error:&error]) { [self finish:completion reply:nil error:error ?: failure(121)]; return; }
    }
    NSMutableDictionary *request = [pending[@"selection"] mutableCopy];
    if (![path isEqual:@"/saomd-tutorial-scout/claim"]) request[@"request_key"] = pending[@"request_key"];
    [self->_activeMutations addObject:path];
    [self sendPath:path method:@"POST" body:request credential:owner[@"credential"] completion:^(NSDictionary *reply, NSError *requestError) {
      if ([path isEqual:@"/saomd-api/v1/story/clear"]) {
        [self->_activeMutations removeObject:path];
        if (requestError || !SAOValidStoryReply(reply, body, owner[@"player_id"])) {
          [self finish:completion reply:nil error:requestError ?: failure(128)]; return;
        }
        NSMutableDictionary *delivery = [reply mutableCopy];
        delivery[@"ios_request_key"] = pending[@"request_key"];
        [self finish:completion reply:delivery error:nil]; return;
      }
      if (requestError || ![reply[@"scope"] isEqual:scope] || ![reply[@"player_id"] isEqual:owner[@"player_id"]] ||
          (reply[@"request_key"] && ![reply[@"request_key"] isEqual:pending[@"request_key"]]) ||
          (reply[@"formation_changes"] && (![reply[@"formation_changes"] isKindOfClass:NSNumber.class] || [reply[@"formation_changes"] boolValue]))) {
        [self->_activeMutations removeObject:path];
        [self finish:completion reply:nil error:requestError ?: failure(122)]; return;
      }
      // Replays may carry an old receipt balance. The native adapter must use
      // this separate authoritative wallet read for totals; credited amounts in
      // the original receipt are retained solely for its popup presentation.
      [self sendPath:@"/saomd-api/v1/me" method:@"GET" body:nil credential:owner[@"credential"] completion:^(NSDictionary *wallet, NSError *walletError) {
        NSNumber *diamonds = wallet[@"diamonds"];
        if (walletError || ![wallet[@"id"] isEqual:owner[@"player_id"]] || ![diamonds isKindOfClass:NSNumber.class] ||
            CFGetTypeID((__bridge CFTypeRef)diamonds) == CFBooleanGetTypeID() ||
            diamonds.longLongValue < 0 || diamonds.longLongValue > INT32_MAX || diamonds.doubleValue != diamonds.longLongValue) {
          [self->_activeMutations removeObject:path];
          [self finish:completion reply:nil error:walletError ?: failure(123)]; return;
        }
        NSMutableDictionary *delivery = [reply mutableCopy];
        delivery[@"ios_request_key"] = pending[@"request_key"];
        delivery[@"ios_authoritative_diamonds"] = diamonds;
        if ([path isEqual:@"/saomd-missions/action"]) {
          [self refreshClaimItems:reply owner:owner offset:0 quantities:[NSMutableDictionary dictionary] lastID:0
            completion:^(NSDictionary *items,NSError *itemError){
              [self->_activeMutations removeObject:path];
              if(itemError){[self finish:completion reply:nil error:itemError];return;}
              delivery[@"ios_authoritative_items"]=items[@"items"];
              [self finish:completion reply:delivery error:nil];
            }];
        } else {
          [self->_activeMutations removeObject:path];
          [self finish:completion reply:delivery error:nil];
        }
      }];
    }];
  });
}
- (void)refreshClaimItems:(NSDictionary *)receipt owner:(NSDictionary *)owner offset:(NSInteger)offset
              quantities:(NSMutableDictionary *)quantities lastID:(long long)lastID completion:(SAOReply)completion {
  id current=receipt[@"current"];
  id items=[current isKindOfClass:NSDictionary.class]?current[@"item"]:nil;
  if(![items isKindOfClass:NSArray.class] || [items count]>512){completion(nil,failure(129));return;}
  NSMutableSet *wanted=[NSMutableSet set];
  for(id row in items){
    id item=[row isKindOfClass:NSDictionary.class]?row[@"master_item_id"]:nil;
    if(![item isKindOfClass:NSNumber.class] || CFGetTypeID((__bridge CFTypeRef)item)==CFBooleanGetTypeID() ||
       [item doubleValue]<1 || [item doubleValue]>INT32_MAX || [item doubleValue]!=[item longLongValue] ||
       [wanted containsObject:item]){completion(nil,failure(129));return;}
    [wanted addObject:item];
  }
  if(!wanted.count){completion(@{@"items":@[]},nil);return;}
  if(offset>=10000){completion(nil,failure(130));return;}
  NSString *path=[NSString stringWithFormat:@"/saomd-api/v1/item-inventory?limit=200&offset=%ld",(long)offset];
  [self sendPath:path method:@"GET" body:nil credential:owner[@"credential"] completion:^(NSDictionary *reply,NSError *error){
    id rows=reply[@"ios_item_rows"];
    if(error || ![rows isKindOfClass:NSArray.class] || [rows count]>200){completion(nil,error?:failure(130));return;}
    long long previous=lastID;
    for(id row in rows){
      id item=[row isKindOfClass:NSDictionary.class]?row[@"item_id"]:nil;
      id amount=[row isKindOfClass:NSDictionary.class]?row[@"amount"]:nil;
      for(id n in @[item?:NSNull.null,amount?:NSNull.null]){
        if(![n isKindOfClass:NSNumber.class] || CFGetTypeID((__bridge CFTypeRef)n)==CFBooleanGetTypeID() ||
           [n doubleValue]<0 || [n doubleValue]>INT32_MAX || [n doubleValue]!=[n longLongValue]){completion(nil,failure(130));return;}
      }
      if([item longLongValue]<=previous){completion(nil,failure(130));return;}previous=[item longLongValue];
      if([wanted containsObject:item])quantities[item]=amount;
    }
    if(quantities.count==wanted.count){
      NSMutableArray *fresh=[NSMutableArray array];
      for(id item in [[wanted allObjects] sortedArrayUsingSelector:@selector(compare:)])
        [fresh addObject:@{@"id":item,@"master_item_id":item,@"amount":quantities[item]}];
      completion(@{@"items":fresh},nil);return;
    }
    if([rows count]<200){completion(nil,failure(130));return;}
    [self refreshClaimItems:receipt owner:owner offset:offset+200 quantities:quantities lastID:previous completion:completion];
  }];
}
- (void)readMissionListWithCompletion:(SAOReply)completion {
  [self readMissionOperation:@"list" page:0 completion:completion];
}
// A directory reservation is not a native room admission. In particular its
// response must never reach a replacement account or a retired client. Check
// again on the delivery thread: the vault may change after HTTP has finished.
- (void)finishCoop:(SAOReply)completion owner:(NSDictionary *)owner reply:(NSDictionary *)reply error:(NSError *)error {
  dispatch_async(dispatch_get_main_queue(),^{
    BOOL closed;@synchronized(self){closed=self->_coopClosed;}
    NSError *vaultError=nil;NSDictionary *current=[self->_vault load:&vaultError];
    BOOL same=!closed&&!vaultError&&validOwner(current)&&[current isEqual:owner];
    completion(same?reply:nil,same?error:failure(131));
  });
}
- (void)ensureMultiplayerIdentityWithCompletion:(SAOReply)completion {
  dispatch_async(_queue,^{
    NSError *error=nil;NSDictionary *owner=[self->_vault load:&error];
    BOOL closed;@synchronized(self){closed=self->_coopClosed;}
    if(error || !validOwner(owner)||closed){[self finish:completion reply:nil error:error?:failure(115)];return;}
    owner=[owner copy];__block BOOL completed=NO;
    [self sendPath:@"/saomd-multiplayer/identity" method:@"POST" body:@{@"protocol":@1,@"client_build":@(ContractBuild)} credential:owner[@"credential"]
      completion:^(NSDictionary *reply,NSError *requestError){
        if(completed)return;completed=YES; // sendPath serializes transport replies.
        BOOL ok=!requestError && SAOValidMultiplayerIdentity(reply,owner);
        [self finishCoop:completion owner:owner reply:ok?reply:nil error:ok?nil:(requestError?:failure(131))];
      }];
  });
}
- (void)requestCoopDirectory:(NSDictionary *)request completion:(SAOReply)completion {
  if(!SAOValidCoopRequest(request)){[self finish:completion reply:nil error:failure(132)];return;}
  NSData *data=[NSJSONSerialization dataWithJSONObject:request options:0 error:nil];
  if(!data || data.length>1024){[self finish:completion reply:nil error:failure(132)];return;}
  request=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
  dispatch_async(_queue,^{
    NSError *error=nil;NSDictionary *owner=[self->_vault load:&error];
    BOOL closed;@synchronized(self){closed=self->_coopClosed;}
    if(error || !validOwner(owner)||closed){[self finish:completion reply:nil error:error?:failure(115)];return;}
    owner=[owner copy];__block BOOL completed=NO;
    [self sendPath:@"/saomd-coop/directory" method:@"POST" body:request credential:owner[@"credential"] completion:^(NSDictionary *reply,NSError *requestError){
      if(completed)return;completed=YES;
      BOOL ok=!requestError && SAOValidCoopReply(reply,request);
      [self finishCoop:completion owner:owner reply:ok?reply:nil error:ok?nil:(requestError?:failure(133))];
    }];
  });
}
- (void)requestFourthBoB:(NSString *)action session:(NSUUID *)session completion:(SAOReply)completion {
  [self sendFourthBoB:@{} action:action session:session completion:completion];
}
- (void)submitFourthBoBResult:(NSDictionary *)evidence session:(NSUUID *)session completion:(SAOReply)completion {
  [self sendFourthBoB:evidence action:@"result" session:session completion:completion];
}
- (void)sendFourthBoB:(NSDictionary *)evidence action:(NSString *)action session:(NSUUID *)session completion:(SAOReply)completion {
  NSMutableDictionary *request=[evidence mutableCopy];
  [request addEntriesFromDictionary:@{@"protocol":@1,@"event_id":@460401,@"action":[action copy],
    @"session_id":session.UUIDString.lowercaseString}];
  dispatch_async(_queue,^{
    NSError *error=nil;NSDictionary *owner=[self->_vault load:&error];
    if(error||!validOwner(owner)){[self finish:completion reply:nil error:error?:failure(115)];return;}
    owner=[owner copy];__block BOOL completed=NO;
    [self sendPath:@"/saomd-pvp/battle" method:@"POST" body:request credential:owner[@"credential"]
      completion:^(NSDictionary *reply,NSError *requestError){
        if(completed)return;
        completed=YES;
        [self finishCoop:completion owner:owner reply:reply error:requestError];
      }];
  });
}
- (BOOL)scoutOwnerStillCurrent:(NSDictionary *)owner {
  NSError *error=nil;NSDictionary *current=[_vault load:&error];
  return !error&&validOwner(current)&&[current isEqual:owner];
}
- (void)prepareScoutSelection:(NSDictionary *)selection before:(NSDictionary *)profile nativeRoster:(NSArray *)native formationDigest:(NSString *)formation completion:(SAOReply)completion {
  // Snapshot the input before dispatch so a mutable caller cannot replace a
  // pending selection/profile while it is being committed.
  id frozen=nil;
  if(selection&&profile&&native&&formation&&[NSJSONSerialization isValidJSONObject:@[selection,profile,native,formation]]){
    NSData *bytes=[NSJSONSerialization dataWithJSONObject:@[selection,profile,native,formation] options:0 error:nil];
    if(bytes.length<=4194304)frozen=[NSJSONSerialization JSONObjectWithData:bytes options:0 error:nil];
  }
  if(![frozen isKindOfClass:NSArray.class]||[frozen count]!=4||![frozen[0] isKindOfClass:NSDictionary.class]||
    ![frozen[1] isKindOfClass:NSDictionary.class]||![frozen[2] isKindOfClass:NSArray.class]||![frozen[3] isKindOfClass:NSString.class]){[self finish:completion reply:nil error:failure(134)];return;}
  dispatch_async(_queue,^{
    NSError *error=nil;NSDictionary *owner=[self->_vault load:&error];
    if(error||!validOwner(owner)||!self->_scoutJournal||![frozen[0][@"owner"] isEqual:owner[@"player_id"]]||([self->_activeMutations containsObject:@"scout-transaction"]||[self weaponScoutPending:owner[@"player_id"]])){[self finish:completion reply:nil error:error?:failure(134)];return;}
    id payment=frozen[0][@"medal"];
    if(payment&&scoutBuild().integerValue>=FirstEventScoutBuild&&
       (![payment isKindOfClass:NSDictionary.class]||!validScoutEventNumber(payment[@"event_id"]))){
      [self finish:completion reply:nil error:failure(134)];return;
    }
    NSDictionary *record=[self->_scoutJournal prepareSelection:frozen[0] before:frozen[1] nativeRoster:frozen[2] formationDigest:frozen[3] error:&error];
    [self finish:completion reply:record error:error];
  });
}
- (void)refreshScoutRecord:(NSDictionary *)record owner:(NSDictionary *)owner completion:(SAOReply)completion {
  [self sendPath:@"/saomd-api/v1/owned-profile" method:@"GET" body:nil credential:owner[@"credential"] completion:^(NSDictionary *profile,NSError *error){
    [self->_activeMutations removeObject:@"scout-transaction"];
    if(error||![self scoutOwnerStillCurrent:owner]||![profile[@"player"] isKindOfClass:NSDictionary.class]||
      ![profile[@"player"][@"id"] isEqual:owner[@"player_id"]]||![profile[@"scope"] isEqual:@"registered-owned-profile"]||
      ![profile[@"complete"] isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)profile[@"complete"])!=CFBooleanGetTypeID()||![profile[@"complete"] boolValue]||
      ![profile[@"version"] isEqual:@1]||![profile[@"build"] isEqual:@555]){
      [self finish:completion reply:nil error:error?:failure(135)];return;
    }
    // The native hydration layer must compare this fresh profile with the
    // journal's original snapshot before editing any owned-character objects.
    [self finish:completion reply:@{@"transaction":record,@"current_profile":profile} error:nil];
  }];
}
- (void)pendingScoutWithCompletion:(SAOReply)completion {
  dispatch_async(_queue,^{
    NSError *error=nil;NSDictionary *owner=[self->_vault load:&error];
    if(error||!validOwner(owner)||!self->_scoutJournal){[self finish:completion reply:nil error:error?:failure(136)];return;}
    NSDictionary *record=[self->_scoutJournal snapshotForOwner:owner[@"player_id"] error:&error];
    if(error){[self finish:completion reply:nil error:error];return;}
    [self finish:completion reply:(record&&![record[@"phase"]isEqual:@"DELIVERED"])?@{@"pending":@YES,@"transaction":record}:@{@"pending":@NO} error:nil];
  });
}
- (void)recoverScoutWithCompletion:(SAOReply)completion {
  dispatch_async(_queue,^{
    NSError *error=nil;NSDictionary *owner=[self->_vault load:&error];
    if(error||!validOwner(owner)||!self->_scoutJournal||([self->_activeMutations containsObject:@"scout-transaction"]||[self weaponScoutPending:owner[@"player_id"]])){[self finish:completion reply:nil error:error?:failure(136)];return;}
    NSDictionary *record=[self->_scoutJournal snapshotForOwner:owner[@"player_id"] error:&error];
    if(error){[self finish:completion reply:nil error:error];return;}
    if(!record){[self finish:completion reply:@{@"pending":@NO} error:nil];return;}
    if([record[@"phase"] isEqual:@"DELIVERED"]){[self finish:completion reply:@{@"pending":@NO,@"delivered":@YES,@"draw_id":record[@"receipt"][@"draw_id"]} error:nil];return;}
    [self->_activeMutations addObject:@"scout-transaction"];
    if(![record[@"phase"] isEqual:@"REQUESTED"]){[self refreshScoutRecord:record owner:owner completion:completion];return;}
    NSDictionary *s=record[@"selection"],*body=nil;
    NSString *key=record[@"request_key"],*method=@"POST",*path=@"/saomd-api/v1/gacha/draw";
    NSNumber *event=s[@"medal"][@"event_id"];
    BOOL item=[key hasPrefix:@"item_scout_"];
    if(s[@"medal"]){
      NSString *build=scoutBuild();
      if(!event&&build.integerValue>=FirstEventScoutBuild){
        // A legacy journal has no event. Retrieve its existing receipt by
        // request key without spending currency against a different event.
        method=@"GET";
        path=[NSString stringWithFormat:@"/saomd-medal-scout/legacy-draw?build=%@&request_key=%@",build,key];
      }else{
        NSDictionary *medal=s[@"medal"];
        NSString *balanceKey=item?@"expected_items":@"expected_medals";
        body=@{@"banner_id":s[@"client_id"],@"request_key":key,@"revision":medal[@"revision"],balanceKey:medal[@"before"]};
        path=[NSString stringWithFormat:@"/saomd-medal-scout/%@?build=%@",item?@"item-draw":@"draw",build];
        if(event)path=[path stringByAppendingFormat:@"&event_id=%@",event];
      }
    }else body=@{@"banner_id":@"personal-client555",@"count":s[@"count"],@"request_key":key,@"expected_catalog_digest":s[@"catalog_digest"]};
    BOOL lookup=[method isEqual:@"GET"];
    [self sendPath:path method:method body:body credential:owner[@"credential"] completion:^(NSDictionary *receipt,NSError *requestError){
      NSError *saveError=nil;
      if(s[@"medal"]&&!lookup&&!requestError&&[receipt[@"scope"]isEqual:item?@"registered-item-scout":@"registered-medal-scout"]&&
         scoutEventMatches(receipt[@"event_id"],event)&&[receipt[@"declined"]isEqual:@YES]&&
         CFGetTypeID((__bridge CFTypeRef)receipt[@"declined"])==CFBooleanGetTypeID()&&
         [receipt[@"player_id"]isEqual:owner[@"player_id"]]&&[receipt[@"request_key"]isEqual:key]&&[self scoutOwnerStillCurrent:owner]){
        [self->_scoutJournal discardDeclinedMedalSelectionForOwner:owner[@"player_id"] requestKey:record[@"request_key"] error:&saveError];
        [self->_activeMutations removeObject:@"scout-transaction"];[self finish:completion reply:nil error:saveError?:failure(137)];return;
      }
      if(requestError||![self scoutOwnerStillCurrent:owner]||![self->_scoutJournal recordReceipt:receipt owner:owner[@"player_id"] requestKey:record[@"request_key"] error:&saveError]){
        [self->_activeMutations removeObject:@"scout-transaction"];[self finish:completion reply:nil error:requestError?:saveError?:failure(137)];return;
      }
      NSDictionary *saved=[self->_scoutJournal snapshotForOwner:owner[@"player_id"] error:&saveError];
      if(saveError||!saved){[self->_activeMutations removeObject:@"scout-transaction"];[self finish:completion reply:nil error:saveError?:failure(137)];return;}
      [self refreshScoutRecord:saved owner:owner completion:completion];
    }];
  });
}
- (void)recordScoutNativeProfile:(NSDictionary *)profile nativeRoster:(NSArray *)native formationDigest:(NSString *)formation requestKey:(NSString *)key completion:(SAOReply)completion {
  if(![profile isKindOfClass:NSDictionary.class]||![native isKindOfClass:NSArray.class]||![formation isKindOfClass:NSString.class]||![key isKindOfClass:NSString.class]||
    ![NSJSONSerialization isValidJSONObject:@[profile,native]]){[self finish:completion reply:nil error:failure(138)];return;}
  NSData *bytes=[NSJSONSerialization dataWithJSONObject:@[profile,native] options:0 error:nil];
  if(!bytes||bytes.length>4194304){[self finish:completion reply:nil error:failure(138)];return;}
  NSArray *frozen=[NSJSONSerialization JSONObjectWithData:bytes options:0 error:nil];formation=[formation copy];key=[key copy];
  dispatch_async(_queue,^{
    NSError *error=nil;NSDictionary *owner=[self->_vault load:&error];
    if(error||!validOwner(owner)||[self->_activeMutations containsObject:@"scout-transaction"]){[self finish:completion reply:nil error:error?:failure(138)];return;}
    BOOL ok=[self->_scoutJournal recordHydratedProfile:frozen[0] nativeRoster:frozen[1] formationDigest:formation owner:owner[@"player_id"] requestKey:key error:&error];
    [self finish:completion reply:ok?@{@"native_readback_saved":@YES}:nil error:ok?nil:(error?:failure(138))];
  });
}
- (void)acknowledgeScoutDraw:(NSString *)drawID nativeRoster:(NSArray *)native formationDigest:(NSString *)formation requestKey:(NSString *)key completion:(SAOReply)completion {
  if(![drawID isKindOfClass:NSString.class]||![native isKindOfClass:NSArray.class]||![formation isKindOfClass:NSString.class]||![key isKindOfClass:NSString.class]||
    ![NSJSONSerialization isValidJSONObject:native]){[self finish:completion reply:nil error:failure(139)];return;}
  NSData *bytes=[NSJSONSerialization dataWithJSONObject:native options:0 error:nil];
  if(!bytes||bytes.length>4194304){[self finish:completion reply:nil error:failure(139)];return;}
  native=[NSJSONSerialization JSONObjectWithData:bytes options:0 error:nil];drawID=[drawID copy];formation=[formation copy];key=[key copy];
  dispatch_async(_queue,^{
    NSError *error=nil;NSDictionary *owner=[self->_vault load:&error];
    if(error||!validOwner(owner)||[self->_activeMutations containsObject:@"scout-transaction"]){[self finish:completion reply:nil error:error?:failure(139)];return;}
    BOOL ok=[self->_scoutJournal acknowledgeNativeReceipt:drawID nativeRoster:native formationDigest:formation owner:owner[@"player_id"] requestKey:key error:&error];
    [self finish:completion reply:ok?@{@"acknowledged":@YES}:nil error:ok?nil:(error?:failure(139))];
  });
}
// Queue-only weapon helpers. A persisted pending receipt also blocks a new
// character draw, so a second transaction cannot hide an unfinished wallet.
- (BOOL)weaponScoutPending:(NSString *)owner {
  if([_activeMutations containsObject:@"weapon-scout-transaction"]||!_weaponScoutJournal)return YES;
  NSError *error=nil;NSDictionary *s=[_weaponScoutJournal snapshotForOwner:owner error:&error];
  return error||(s&&![s[@"phase"]isEqual:@"DELIVERED"]);
}
- (BOOL)characterScoutPending:(NSString *)owner {
  if([_activeMutations containsObject:@"scout-transaction"]||!_scoutJournal)return YES;
  NSError *error=nil;NSDictionary *s=[_scoutJournal snapshotForOwner:owner error:&error];
  return error||(s&&![s[@"phase"]isEqual:@"DELIVERED"]);
}
- (NSDictionary *)weaponOwnerWithError:(NSError **)error {
  NSDictionary *owner=[_vault load:error];BOOL closed;@synchronized(self){closed=_coopClosed;}
  if((error&&*error)||!validOwner(owner)||!_weaponScoutJournal||closed){if(error&&!*error)*error=failure(280);return nil;}
  return [owner copy];
}
- (BOOL)weaponOwnerStillCurrent:(NSDictionary *)owner {
  NSError *error=nil;NSDictionary *current=[self weaponOwnerWithError:&error];return !error&&[current isEqual:owner];
}
- (void)prepareWeaponScout:(NSDictionary *)request completion:(SAOReply)completion {
  request=weaponInput(request);if(!request){[self finish:completion reply:nil error:failure(281)];return;}
  dispatch_async(_queue,^{
    NSError *error=nil;NSDictionary *owner=[self weaponOwnerWithError:&error];
    if(!owner||[self characterScoutPending:owner[@"player_id"]]||[self->_activeMutations containsObject:@"weapon-scout-transaction"]){[self finish:completion reply:nil error:error?:failure(281)];return;}
    NSDictionary *s=[self->_weaponScoutJournal prepareRequest:request owner:owner[@"player_id"] error:&error];
    [self finish:completion reply:s error:error];
  });
}
- (void)pendingWeaponScoutWithCompletion:(SAOReply)completion {
  dispatch_async(_queue,^{
    NSError *error=nil;NSDictionary *owner=[self weaponOwnerWithError:&error];
    if(!owner){[self finish:completion reply:nil error:error];return;}
    NSDictionary *s=[self->_weaponScoutJournal snapshotForOwner:owner[@"player_id"] error:&error];
    [self finish:completion reply:error?nil:(s?@{@"pending":@(![s[@"phase"]isEqual:@"DELIVERED"]),@"transaction":s}:@{@"pending":@NO})error:error];
  });
}
- (void)refreshWeaponScoutRecord:(NSDictionary *)record owner:(NSDictionary *)owner completion:(SAOReply)completion {
  __block BOOL responded=NO;
  [self sendPath:@"/saomd-api/v1/owned-profile" method:@"GET" body:nil credential:owner[@"credential"] completion:^(NSDictionary *profile,NSError *error){
    if(responded)return;responded=YES;
    [self->_activeMutations removeObject:@"weapon-scout-transaction"];
    id player=profile[@"player"],complete=profile[@"complete"],wallet=[player isKindOfClass:NSDictionary.class]?player[@"diamonds"]:nil;
    if(error||![self weaponOwnerStillCurrent:owner]||![profile[@"scope"]isEqual:@"registered-owned-profile"]||
       ![profile[@"version"]isEqual:@1]||![profile[@"build"]isEqual:@555]||![player isKindOfClass:NSDictionary.class]||![player[@"id"]isEqual:owner[@"player_id"]]||
       ![complete isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)complete)!=CFBooleanGetTypeID()||![complete boolValue]||
       ![wallet isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)wallet)==CFBooleanGetTypeID()||
       ![wallet isEqual:record[@"receipt"][@"balance"]]){[self finish:completion reply:nil error:error?:failure(283)];return;}
    [self finish:completion reply:@{@"transaction":record,@"current_profile":profile}error:nil];
  }];
}
- (void)recoverWeaponScoutWithCompletion:(SAOReply)completion {
  dispatch_async(_queue,^{
    NSError *error=nil;NSDictionary *owner=[self weaponOwnerWithError:&error];
    if(!owner||[self characterScoutPending:owner[@"player_id"]]||[self->_activeMutations containsObject:@"weapon-scout-transaction"]){[self finish:completion reply:nil error:error?:failure(282)];return;}
    NSDictionary *s=[self->_weaponScoutJournal snapshotForOwner:owner[@"player_id"]error:&error];
    if(error){[self finish:completion reply:nil error:error];return;}
    if(!s||[s[@"phase"]isEqual:@"DELIVERED"]){[self finish:completion reply:@{@"pending":@NO}error:nil];return;}
    [self->_activeMutations addObject:@"weapon-scout-transaction"];
    if(![s[@"phase"]isEqual:@"REQUESTED"]){[self refreshWeaponScoutRecord:s owner:owner completion:completion];return;}
    __block BOOL responded=NO;
    [self sendPath:@"/saomd-weapon-scout/draw" method:@"POST" body:s[@"request"]credential:owner[@"credential"]completion:^(NSDictionary *receipt,NSError *requestError){
      if(responded)return;responded=YES;
      NSError *saveError=nil;
      if(!requestError&&[receipt[@"scope"]isEqual:@"registered-weapon-rotation-ended"]&&[self weaponOwnerStillCurrent:owner]){
        BOOL cleared=[self->_weaponScoutJournal discardEndedRotation:receipt owner:owner[@"player_id"]error:&saveError];
        [self->_activeMutations removeObject:@"weapon-scout-transaction"];
        [self finish:completion reply:cleared?@{@"pending":@NO,@"rotation_ended":@YES}:nil error:cleared?nil:(saveError?:failure(284))];return;
      }
      if(requestError||![self weaponOwnerStillCurrent:owner]||![self->_weaponScoutJournal recordReceipt:receipt owner:owner[@"player_id"]requestKey:s[@"request"][@"request_key"]error:&saveError]){
        [self->_activeMutations removeObject:@"weapon-scout-transaction"];[self finish:completion reply:nil error:requestError?:saveError?:failure(284)];return;
      }
      NSDictionary *saved=[self->_weaponScoutJournal snapshotForOwner:owner[@"player_id"]error:&saveError];
      if(!saved||saveError){[self->_activeMutations removeObject:@"weapon-scout-transaction"];[self finish:completion reply:nil error:saveError?:failure(284)];return;}
      [self refreshWeaponScoutRecord:saved owner:owner completion:completion];
    }];
  });
}
- (void)weaponScoutLocalStep:(NSString *)key witness:(NSDictionary *)w checkpoint:(BOOL)checkpoint completion:(SAOReply)completion {
  key=[key copy];w=weaponInput(w);if(!w||!key.length){[self finish:completion reply:nil error:failure(285)];return;}
  dispatch_async(_queue,^{
    NSError *error=nil;NSDictionary *owner=[self weaponOwnerWithError:&error];
    if(!owner||[self characterScoutPending:owner[@"player_id"]]||[self->_activeMutations containsObject:@"weapon-scout-transaction"]){[self finish:completion reply:nil error:error?:failure(285)];return;}
    BOOL ok=checkpoint?[self->_weaponScoutJournal markCheckpointedOwner:owner[@"player_id"]requestKey:key witness:w error:&error]:
      [self->_weaponScoutJournal beginApplyingOwner:owner[@"player_id"]requestKey:key witness:w error:&error];
    [self finish:completion reply:ok?@{@"saved":@YES}:nil error:ok?nil:(error?:failure(285))];
  });
}
- (void)beginWeaponScoutApplication:(NSString *)key witness:(NSDictionary *)w completion:(SAOReply)completion {
  [self weaponScoutLocalStep:key witness:w checkpoint:NO completion:completion];
}
- (void)checkpointWeaponScout:(NSString *)key witness:(NSDictionary *)w completion:(SAOReply)completion {
  [self weaponScoutLocalStep:key witness:w checkpoint:YES completion:completion];
}
- (void)acknowledgeWeaponScout:(NSString *)key witness:(NSDictionary *)w completion:(SAOReply)completion {
  key=[key copy];w=weaponInput(w);if(!w||!key.length){[self finish:completion reply:nil error:failure(286)];return;}
  dispatch_async(_queue,^{
    NSError *error=nil;NSDictionary *owner=[self weaponOwnerWithError:&error];
    if(!owner||[self characterScoutPending:owner[@"player_id"]]||[self->_activeMutations containsObject:@"weapon-scout-transaction"]){[self finish:completion reply:nil error:error?:failure(286)];return;}
    NSString *decision=[self->_weaponScoutJournal decisionForOwner:owner[@"player_id"]requestKey:key witness:w error:&error];
    if([decision isEqual:@"done"]){[self finish:completion reply:@{@"acknowledged":@YES}error:nil];return;}
    if(![decision isEqual:@"ack"]){[self finish:completion reply:nil error:error?:failure(286)];return;}
    NSDictionary *s=[self->_weaponScoutJournal snapshotForOwner:owner[@"player_id"]error:&error],*receipt=s[@"receipt"];
    if(!receipt||error){[self finish:completion reply:nil error:error?:failure(286)];return;}
    [self->_activeMutations addObject:@"weapon-scout-transaction"];
    NSDictionary *body=@{@"request_key":key,@"draw_id":receipt[@"draw_id"],@"native_after_digest":receipt[@"expected_native_digest"]};
    __block BOOL responded=NO;
    [self sendPath:@"/saomd-weapon-scout/ack"method:@"POST"body:body credential:owner[@"credential"]completion:^(NSDictionary *ack,NSError *requestError){
      if(responded)return;responded=YES;
      [self->_activeMutations removeObject:@"weapon-scout-transaction"];NSError *saveError=nil;
      BOOL ok=!requestError&&[self weaponOwnerStillCurrent:owner]&&[self->_weaponScoutJournal recordAcknowledgement:ack owner:owner[@"player_id"]requestKey:key witness:w error:&saveError];
      [self finish:completion reply:ok?ack:nil error:ok?nil:(requestError?:saveError?:failure(287))];
    }];
  });
}
- (void)recordTownChatMissionForPlayer:(NSString *)player completion:(SAOReply)completion {
  NSDictionary *request = @{@"version":@1, @"build":@(ContractBuild), @"operation":@"event",
    @"kind":@"chat", @"quest_id":@0, @"stage_id":@0, @"has_supporter":@NO,
    @"witness_at":@((long long)(NSDate.date.timeIntervalSince1970 * 1000)),
    @"request_key":NSUUID.UUID.UUIDString.lowercaseString};
  player = [player copy];
  dispatch_async(_queue, ^{
    NSError *error = nil; NSDictionary *owner = [self->_vault load:&error];
    if (error || !validOwner(owner) || ![owner[@"player_id"] isEqual:player]) {
      [self finish:completion reply:nil error:error ?: failure(115)]; return;
    }
    [self sendPath:@"/saomd-missions/action" method:@"POST" body:request credential:owner[@"credential"]
      completion:^(NSDictionary *reply, NSError *problem) {
        BOOL accepted = !problem && [reply[@"scope"] isEqual:@"registered-mission-gift-reply"] &&
          [reply[@"version"] isEqual:@1] && [reply[@"build"] isEqual:@(ContractBuild)] &&
          [reply[@"operation"] isEqual:@"event"] && [reply[@"accepted"] isEqual:@YES] &&
          [reply[@"player_id"] isEqual:player] && [reply[@"request_key"] isEqual:request[@"request_key"]] &&
          [reply[@"formation_changes"] isEqual:@NO];
        [self finish:completion reply:accepted ? reply : nil error:accepted ? nil : (problem ?: failure(127))];
      }];
  });
}
- (void)readGiftPage:(NSInteger)page completion:(SAOReply)completion {
  if (page < 0 || page > 100000) { [self finish:completion reply:nil error:failure(126)]; return; }
  [self readMissionOperation:@"gifts" page:page completion:completion];
}
- (void)readMissionOperation:(NSString *)operation page:(NSInteger)page completion:(SAOReply)completion {
  dispatch_async(_queue, ^{
    NSError *error = nil; NSDictionary *owner = [self->_vault load:&error];
    if (error || !validOwner(owner)) { [self finish:completion reply:nil error:error ?: failure(115)]; return; }
    NSMutableDictionary *request = [@{@"version":@1, @"build":@(ContractBuild), @"operation":operation} mutableCopy];
    if ([operation isEqual:@"gifts"]) request[@"page"] = @(page);
    [self sendPath:@"/saomd-missions/action" method:@"POST" body:request credential:owner[@"credential"] completion:^(NSDictionary *reply, NSError *requestError) {
      if (requestError || ![reply[@"scope"] isEqual:@"registered-mission-gift-reply"] || ![reply[@"operation"] isEqual:operation] ||
          [reply[@"version"] integerValue] != 1 || [reply[@"build"] integerValue] != ContractBuild ||
          ![reply[@"player_id"] isEqual:owner[@"player_id"]] || ![reply[@"formation_changes"] isEqual:@NO]) {
        [self finish:completion reply:nil error:requestError ?: failure(127)]; return;
      }
      [self finish:completion reply:reply error:nil];
    }];
  });
}
- (NSURL *)journalForPath:(NSString *)path {
  NSData *data = [path dataUsingEncoding:NSUTF8StringEncoding]; uint8_t digest[CC_SHA256_DIGEST_LENGTH];
  CC_SHA256(data.bytes, (CC_LONG)data.length, digest);
  NSMutableString *name = [NSMutableString string];
  for (NSUInteger i = 0; i < sizeof(digest); ++i) [name appendFormat:@"%02x", digest[i]];
  return [_journalDirectory URLByAppendingPathComponent:[name stringByAppendingString:@".json"]];
}
- (BOOL)persistJournal:(NSDictionary *)record at:(NSURL *)file error:(NSError **)error {
  NSData *data = [NSJSONSerialization dataWithJSONObject:record options:NSJSONWritingSortedKeys error:error];
  if (!data || data.length > 8192) return NO;
  if (![NSFileManager.defaultManager createDirectoryAtURL:_journalDirectory withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:error]) return NO;
  NSDataWritingOptions options = NSDataWritingAtomic;
#if TARGET_OS_IOS
  options |= NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication;
#endif
  if (![data writeToURL:file options:options error:error]) return NO;
  if (![NSFileManager.defaultManager setAttributes:@{NSFilePosixPermissions:@0600} ofItemAtPath:file.path error:error]) return NO;
  [file setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
  return YES;
}
- (void)acknowledgePath:(NSString *)path requestKey:(NSString *)key completion:(SAOReply)completion {
  if (![@[@"/saomd-missions/action", @"/saomd-shop/claim", @"/saomd-tutorial-scout/claim", @"/saomd-api/v1/story/clear"] containsObject:path]) {
    [self finish:completion reply:nil error:failure(124)]; return;
  }
  dispatch_async(_queue, ^{
    NSError *error = nil; NSDictionary *owner = [self->_vault load:&error];
    NSURL *file = [self journalForPath:path];
    if ([path isEqual:@"/saomd-missions/action"] && validOwner(owner)) {
      NSMutableArray *candidates = [NSMutableArray arrayWithObject:file];
      for (NSString *kind in @[@"normal",@"daily",@"gifts"])
        [candidates addObject:[self journalForPath:[NSString stringWithFormat:@"%@/%@/%@",path,owner[@"player_id"],kind]]];
      NSMutableArray *matches = [NSMutableArray array];
      for (NSURL *candidate in candidates) {
        NSData *bytes = [NSData dataWithContentsOfURL:candidate];
        NSDictionary *record = bytes.length >= 2 && bytes.length <= 8192 ?
          [NSJSONSerialization JSONObjectWithData:bytes options:0 error:nil] : nil;
        if ([record isKindOfClass:NSDictionary.class] &&
            [record[@"request_key"] isEqual:key] && [record[@"player_id"] isEqual:owner[@"player_id"]] &&
            [record[@"path"] isEqual:path]) [matches addObject:candidate];
      }
      if (matches.count != 1) { [self finish:completion reply:nil error:failure(125)]; return; }
      file = matches.firstObject;
    }
    NSData *data = [NSData dataWithContentsOfURL:file options:0 error:&error];
    NSDictionary *pending = data.length >= 2 && data.length <= 8192 ? [NSJSONSerialization JSONObjectWithData:data options:0 error:&error] : nil;
    if (error || !validOwner(owner) || ![pending isKindOfClass:NSDictionary.class] ||
        ![pending[@"player_id"] isEqual:owner[@"player_id"]] || ![pending[@"request_key"] isEqual:key] ||
        ![pending[@"path"] isEqual:path] || !SAOValidRequestKey(path, key) || ![pending[@"schema"] isEqual:@1] ||
        [self->_activeMutations containsObject:path]) { [self finish:completion reply:nil error:failure(125)]; return; }
    if (![NSFileManager.defaultManager removeItemAtURL:file error:&error]) { [self finish:completion reply:nil error:error]; return; }
    [self finish:completion reply:@{@"acknowledged":@YES} error:nil];
  });
}
#include "SAOFreeCheckout.inc"
#include "SAOStoryClearRecovery.inc"
#include "SAOMaterialTicketScout.inc"
@end
