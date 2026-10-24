#import "SAOBackendClient.h"
#import <Security/Security.h>

static NSString * const Origin = @"https://dwttylsjxqgpukszxayf.supabase.co/functions/v1";
// This is the existing backend wire-contract version, NOT the native IPA build.
// Native build609 must independently pass the mapped-callback compatibility gate.
static const NSInteger ContractBuild = 555;
static NSError *failure(NSInteger code) {
  return [NSError errorWithDomain:@"org.saomd.backend" code:code userInfo:@{NSLocalizedDescriptionKey:@"Registered backend operation unavailable"}];
}
static BOOL matches(NSString *value, NSString *pattern) {
  if (![value isKindOfClass:NSString.class]) return NO;
  NSRange r = [value rangeOfString:pattern options:NSRegularExpressionSearch];
  return r.location == 0 && r.length == value.length;
}
static BOOL validCredential(id value) { return matches(value, @"[A-Za-z0-9_-]{43}"); }
static BOOL validOwner(NSDictionary *r) {
  return [r isKindOfClass:NSDictionary.class] && validCredential(r[@"credential"]) &&
    matches(r[@"player_id"], @"[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}") &&
    matches(r[@"player_code"], @"SAO-[0-9A-F]{20}");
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
@end

// Per-request bounded buffering prevents an untrusted response from growing
// without bound. No cookie jar, credential storage, redirects or trust overrides.
@interface SAOBoundedSession : NSObject <NSURLSessionDataDelegate>
@property NSURLSession *session;
@property NSMutableDictionary<NSNumber *, NSMutableData *> *buffers;
@property NSMutableDictionary<NSNumber *, id> *callbacks;
@property NSMutableDictionary<NSNumber *, NSNumber *> *statuses;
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
  complete(response.expectedContentLength > 524288 ? NSURLSessionResponseCancel : NSURLSessionResponseAllow);
}
- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)task didReceiveData:(NSData *)data {
  @synchronized(self) {
    NSMutableData *buffer = _buffers[@(task.taskIdentifier)];
    if (data.length > 524288 - buffer.length) [task cancel]; else [buffer appendData:data];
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

@implementation SAOBackendClient {
  id<SAOAccountVault> _vault;
  SAOSend _sender;
  SAOBoundedSession *_http;
  dispatch_queue_t _queue;
  BOOL _registering;
}
- (instancetype)initWithVault:(id<SAOAccountVault>)vault sender:(SAOSend)sender {
  if ((self = [super init])) {
    _vault = vault; _queue = dispatch_queue_create("org.saomd.backend.serial", DISPATCH_QUEUE_SERIAL);
    if (sender) _sender = [sender copy];
    else { _http = [SAOBoundedSession new]; SAOBoundedSession *http = _http;
      _sender = ^(NSURLRequest *request, void (^complete)(NSInteger, NSData *, NSError *)) { [http send:request complete:complete]; };
    }
  }
  return self;
}
- (void)close { [_http.session invalidateAndCancel]; }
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
  if (token) [request setValue:[@"Bearer " stringByAppendingString:token] forHTTPHeaderField:@"Authorization"];
  if (body) {
    NSData *data = [NSJSONSerialization dataWithJSONObject:body options:NSJSONWritingSortedKeys error:nil];
    if (!data || data.length > 4096) { completion(nil, failure(107)); return; }
    request.HTTPBody = data; [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
  }
  _sender(request, ^(NSInteger status, NSData *data, NSError *error) {
    dispatch_async(self->_queue, ^{
      if (error || status != 200 || data.length < 2 || data.length > 524288) { completion(nil, failure(108)); return; }
      id reply = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
      if (![reply isKindOfClass:NSDictionary.class]) { completion(nil, failure(109)); return; }
      completion(reply, nil);
    });
  });
}
- (void)registerFreshPlayerWithCompletion:(SAOReply)completion {
  dispatch_async(_queue, ^{
    if (self->_registering) { [self finish:completion reply:nil error:failure(110)]; return; }
    NSError *error = nil; NSDictionary *saved = [self->_vault load:&error];
    if (error) { [self finish:completion reply:nil error:error]; return; }
    if (validOwner(saved)) { [self finish:completion reply:[self existingPublicOwner:&error] error:error]; return; }
    if (saved && (!validCredential(saved[@"credential"]) || saved[@"player_id"] || saved[@"player_code"])) {
      [self finish:completion reply:nil error:failure(111)]; return;
    }
    if (!saved) {
      uint8_t bytes[32];
      if (SecRandomCopyBytes(kSecRandomDefault, sizeof(bytes), bytes) != errSecSuccess) { [self finish:completion reply:nil error:failure(112)]; return; }
      NSString *credential = [[[NSData dataWithBytes:bytes length:sizeof(bytes)] base64EncodedStringWithOptions:0] stringByReplacingOccurrencesOfString:@"=" withString:@""];
      credential = [[credential stringByReplacingOccurrencesOfString:@"+" withString:@"-"] stringByReplacingOccurrencesOfString:@"/" withString:@"_"];
      saved = @{@"credential":credential};
      if (![self->_vault store:saved error:&error]) { [self finish:completion reply:nil error:error]; return; }
    }
    self->_registering = YES;
    NSString *credential = saved[@"credential"];
    [self sendPath:@"/saomd-bootstrap/register" method:@"POST" body:@{@"credential":credential, @"protocol":@1, @"client_build":@(ContractBuild)} credential:nil completion:^(NSDictionary *reply, NSError *requestError) {
      self->_registering = NO;
      NSMutableDictionary *bound = [reply mutableCopy]; bound[@"credential"] = credential;
      if (requestError || !validOwner(bound) || [reply[@"protocol"] integerValue] != 1 || [reply[@"client_build"] integerValue] != ContractBuild) {
        [self finish:completion reply:nil error:requestError ?: failure(113)]; return;
      }
      NSError *saveError = nil;
      if (![self->_vault store:bound error:&saveError]) { [self finish:completion reply:nil error:saveError]; return; }
      [self finish:completion reply:[self existingPublicOwner:&saveError] error:saveError];
    }];
  });
}
- (void)readPath:(NSString *)path completion:(SAOReply)completion {
  NSSet *allowed = [NSSet setWithArray:@[@"/saomd-api/v1/me", @"/saomd-api/v1/player-state", @"/saomd-api/v1/owned-profile", @"/saomd-api/v1/story/progress", @"/saomd-api/v1/town/hub", @"/saomd-api/v1/scout/catalog", @"/saomd-multiplayer/identity", @"/saomd-shop/catalog", @"/saomd-tutorial-scout/catalog"]];
  if (![allowed containsObject:path]) { [self finish:completion reply:nil error:failure(114)]; return; }
  dispatch_async(_queue, ^{
    NSError *error = nil; NSDictionary *owner = [self->_vault load:&error];
    if (error || !validOwner(owner)) { [self finish:completion reply:nil error:error ?: failure(115)]; return; }
    [self sendPath:path method:@"GET" body:nil credential:owner[@"credential"] completion:^(NSDictionary *reply, NSError *requestError) {
      id responseOwner = reply[@"player_id"] ?: reply[@"playerId"];
      if ([reply[@"player"] isKindOfClass:NSDictionary.class]) responseOwner = reply[@"player"][@"id"];
      if ([path isEqual:@"/saomd-api/v1/me"]) responseOwner = reply[@"id"];
      BOOL ownerRequired = [@[@"/saomd-api/v1/me", @"/saomd-api/v1/player-state", @"/saomd-api/v1/owned-profile", @"/saomd-api/v1/story/progress", @"/saomd-tutorial-scout/catalog"] containsObject:path];
      if ((responseOwner || ownerRequired) && ![responseOwner isEqual:owner[@"player_id"]]) requestError = failure(116);
      [self finish:completion reply:requestError ? nil : reply error:requestError];
    }];
  });
}
- (void)mutatePath:(NSString *)path body:(NSDictionary *)body expectedScope:(NSString *)scope completion:(SAOReply)completion {
  // Durable request-key journals and native acknowledgement wiring are required
  // before this transport may commit mutations. Fail closed until integrated.
  (void)path; (void)body; (void)scope;
  [self finish:completion reply:nil error:failure(117)];
}
@end
