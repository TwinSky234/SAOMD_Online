#import <Foundation/Foundation.h>
#import "../backend/SAOBackendClient.h"

@interface MemoryVault : NSObject <SAOAccountVault>
@property NSDictionary *record;
@property BOOL broken;
@end
@implementation MemoryVault
- (NSDictionary *)load:(NSError **)error {
  if (_broken) { if (error) *error = [NSError errorWithDomain:@"fixture" code:1 userInfo:nil]; return nil; }
  return _record;
}
- (BOOL)store:(NSDictionary *)record error:(NSError **)error { _record = [record copy]; return YES; }
@end

static NSUInteger assertions;
static void require(BOOL value, NSString *name) {
  if (!value) { fprintf(stderr, "FAIL: %s\n", name.UTF8String); exit(1); }
  ++assertions;
}
static void waitFor(BOOL (^done)(void)) {
  NSDate *end = [NSDate dateWithTimeIntervalSinceNow:3];
  while (!done() && [end timeIntervalSinceNow] > 0) [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
  require(done(), @"asynchronous operation completed");
}
static NSDictionary *owner(void) {
  return @{@"credential":@"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA", @"player_id":@"11111111-1111-4111-8111-111111111111", @"player_code":@"SAO-AAAAAAAAAAAAAAAAAAAA"};
}

int main(void) {
  @autoreleasepool {
    __block NSUInteger sent = 0;
    __block NSURLRequest *last;
    __block NSDictionary *reply = @{@"id":owner()[@"player_id"], @"diamonds":@14};
    __block NSInteger status = 200;
    SAOSend sender = ^(NSURLRequest *request, void (^complete)(NSInteger, NSData *, NSError *)) {
      ++sent; last = request;
      complete(status, [NSJSONSerialization dataWithJSONObject:reply options:0 error:nil], nil);
    };
    MemoryVault *vault = [MemoryVault new];
    SAOBackendClient *client = [[SAOBackendClient alloc] initWithVault:vault sender:sender];
    require(sent == 0 && !vault.record, @"construction neither registers nor creates a credential");
    __block BOOL finished = NO; __block NSError *failure; __block NSDictionary *result;
    SAOReply complete = ^(NSDictionary *value, NSError *error) { result=value; failure=error; finished=YES; };
    [client readPath:@"/saomd-api/v1/me" completion:complete];
    waitFor(^BOOL{ return finished; });
    require(failure && sent == 0, @"unbound account cannot access the backend");

    vault.record = owner(); finished=NO; failure=nil;
    [client readPath:@"/saomd-api/v1/me" completion:complete]; waitFor(^BOOL{ return finished; });
    require(!failure && [result[@"diamonds"] integerValue] == 14, @"existing account response delivered");
    require([last.HTTPMethod isEqual:@"GET"], @"read stays GET");
    require([[last valueForHTTPHeaderField:@"Authorization"] isEqual:[@"Bearer " stringByAppendingString:owner()[@"credential"]]], @"authorization is scoped to the existing credential");
    require([last.URL.host isEqual:@"dwttylsjxqgpukszxayf.supabase.co"] && [last.URL.scheme isEqual:@"https"], @"fixed HTTPS origin");
    require([vault.record isEqual:owner()], @"read did not change saved identity");

    NSUInteger before = sent;
    for (NSString *path in @[@"https://attacker.invalid/", @"/saomd-api/v1/party", @"/saomd-api/v1/player-state/merge-local", @"/saomd-api/v1/me?redirect=https://attacker.invalid", @"/../saomd-api/v1/me"]) {
      finished=NO; failure=nil; [client readPath:path completion:complete]; waitFor(^BOOL{ return finished; });
      require(failure != nil, @"unallowlisted path rejected");
    }
    require(sent == before, @"rejected paths made no HTTP call");

    reply = @{@"player_id":@"22222222-2222-4222-8222-222222222222"};
    finished=NO; failure=nil; [client readPath:@"/saomd-api/v1/player-state" completion:complete]; waitFor(^BOOL{ return finished; });
    require(failure && !result, @"mismatched response owner rejected");

    reply = @{@"id":owner()[@"player_id"], @"diamonds":@14}; status=302; finished=NO; failure=nil;
    [client readPath:@"/saomd-api/v1/me" completion:complete]; waitFor(^BOOL{ return finished; });
    require(failure && !result, @"redirect response rejected"); status=200;

    before=sent; finished=NO; failure=nil;
    [client mutatePath:@"/saomd-api/v1/party" body:@{@"formation_id":@1} expectedScope:nil completion:complete]; waitFor(^BOOL{ return finished; });
    require(failure && sent == before, @"formation mutation remains blocked");

    MemoryVault *corrupt = [MemoryVault new]; corrupt.broken=YES;
    SAOBackendClient *broken = [[SAOBackendClient alloc] initWithVault:corrupt sender:sender];
    before=sent; finished=NO; failure=nil;
    [broken registerFreshPlayerWithCompletion:complete]; waitFor(^BOOL{ return finished; });
    require(failure && sent == before && !corrupt.record, @"vault failure never replaces identity");
    [client close]; [broken close];
    printf("PASS: %lu native backend assertions; no real HTTP or account mutation.\n", (unsigned long)assertions);
  }
  return 0;
}
