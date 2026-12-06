#import <Foundation/Foundation.h>
#import "../backend/SAOBackendClient.h"

@interface MemoryVault : NSObject <SAOAccountVault>
@property(nonatomic, strong) NSDictionary *record;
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
    NSString *resetFingerprint=@"0f007385b6f9d4b7eeb2748605afe1a984a0a3bfa3f014d09e2a784ce9e5cd1a";
    require(SAOAccountResetMatches(owner(),owner()[@"player_id"],resetFingerprint),@"explicit reset matches exact synthetic credential and owner");
    require(!SAOAccountResetMatches(owner(),@"22222222-2222-4222-8222-222222222222",resetFingerprint),@"stale reset cannot clear another owner");
    require(!SAOAccountResetMatches(owner(),owner()[@"player_id"],[@"0" stringByPaddingToLength:64 withString:@"0" startingAtIndex:0]),@"reset requires matching credential fingerprint");
    require(!SAOAccountResetMatches(nil,owner()[@"player_id"],resetFingerprint),@"empty vault cannot match reset");
    require(!SAOAccountResetMatches(@{@"player_id":owner()[@"player_id"]},owner()[@"player_id"],resetFingerprint),@"incomplete credential cannot be reset");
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

    NSArray *guildReads = @[
      @{@"action":@"guild-management", @"input":@{}},
      @{@"action":@"guild-directory-by-id", @"input":@{@"id":@"42,43"}},
      @{@"action":@"guild-invitations", @"input":@{}}
    ];
    for (NSDictionary *guildRead in guildReads) {
      NSString *action = guildRead[@"action"];
      NSUInteger priorSends = sent;
      reply = @{@"player_id":owner()[@"player_id"], @"action":action, @"native":@{@"data":@[]}};
      finished=NO;
      [client requestSocialAction:action input:guildRead[@"input"] completion:complete];
      waitFor(^BOOL{ return finished; });
      require(!failure && [result isEqual:reply[@"native"]] && sent == priorSends+1,
        [action stringByAppendingString:@" reaches the native social endpoint"]);
      require([last.URL.path hasSuffix:@"/saomd-api/v1/social/native"] && [last.HTTPMethod isEqual:@"POST"],
        @"guild reads use the native social POST route");
      require([[NSJSONSerialization JSONObjectWithData:last.HTTPBody options:0 error:nil] isEqual:guildRead],
        @"guild action and input reach the transport intact");
    }
    before = sent;

    NSString *guildRecovery = @"/saomd-api/v1/owned-profile?recover_social=1&recover_guild_wallet=1";
    require([SAOGuildWalletRecoveryProfilePath isEqual:guildRecovery], @"resume uses the exact Guild wallet recovery route");
    reply = @{@"player":@{@"id":owner()[@"player_id"]}, @"profile_recovery":@{@"gold":@50000}};
    finished=NO; [client readPath:SAOGuildWalletRecoveryProfilePath completion:complete];
    waitFor(^BOOL{ return finished; });
    require(!failure && [result isEqual:reply] && sent == before+1, @"Guild wallet recovery reaches the profile endpoint");
    require([last.URL.query isEqual:@"recover_social=1&recover_guild_wallet=1"], @"Guild recovery sends both query flags");
    for (NSDictionary *invalidOwner in @[@{}, @{@"id":@"22222222-2222-4222-8222-222222222222"}]) {
      reply = @{@"player":invalidOwner}; finished=NO;
      [client readPath:SAOGuildWalletRecoveryProfilePath completion:complete];
      waitFor(^BOOL{ return finished; });
      require(failure && !result, @"Guild recovery requires the saved owner");
    }

    reply = @{@"player_id":@"22222222-2222-4222-8222-222222222222"};
    finished=NO; failure=nil; [client readPath:@"/saomd-api/v1/player-state" completion:complete]; waitFor(^BOOL{ return finished; });
    require(failure && !result, @"mismatched response owner rejected");

    reply = @{@"id":owner()[@"player_id"], @"diamonds":@14}; status=302; finished=NO; failure=nil;
    [client readPath:@"/saomd-api/v1/me" completion:complete]; waitFor(^BOOL{ return finished; });
    require(failure && !result, @"redirect response rejected"); status=200;
    status=201;finished=NO;failure=nil;[client readPath:@"/saomd-api/v1/me" completion:complete];waitFor(^BOOL{return finished;});
    require(failure&&!result,@"HTTP201 is accepted only for fresh registration");status=200;

    before=sent; finished=NO; failure=nil;
    [client mutatePath:@"/saomd-api/v1/party" body:@{@"formation_id":@1} expectedScope:nil completion:complete]; waitFor(^BOOL{ return finished; });
    require(failure && sent == before, @"formation mutation remains blocked");

    MemoryVault *corrupt = [MemoryVault new]; corrupt.broken=YES;
    SAOBackendClient *broken = [[SAOBackendClient alloc] initWithVault:corrupt sender:sender];
    before=sent; finished=NO; failure=nil;
    [broken registerFreshPlayerWithCompletion:complete]; waitFor(^BOOL{ return finished; });
    require(failure && sent == before && !corrupt.record, @"vault failure never replaces identity");

    MemoryVault *fresh=[MemoryVault new];__block NSUInteger registrations=0;
    SAOSend registerSender=^(NSURLRequest *request,void(^done)(NSInteger,NSData *,NSError *)){
      ++registrations;require([request.URL.path hasSuffix:@"/saomd-bootstrap/register"]&&[request.HTTPMethod isEqual:@"POST"],@"fresh registration uses exact route");
      require(![request valueForHTTPHeaderField:@"Authorization"],@"registration does not forward another account credential");
      NSDictionary *body=[NSJSONSerialization JSONObjectWithData:request.HTTPBody options:0 error:nil];
      require(body.count==3&&[fresh.record[@"credential"] isEqual:body[@"credential"]],@"credential is persisted before the registration request");
      done(201,[NSJSONSerialization dataWithJSONObject:@{@"protocol":@1,@"client_build":@555,@"created":@YES,@"player_id":owner()[@"player_id"],@"player_code":owner()[@"player_code"]} options:0 error:nil],nil);
    };
    SAOBackendClient *enroll=[[SAOBackendClient alloc]initWithVault:fresh sender:registerSender];
    finished=NO;[enroll registerFreshPlayerWithCompletion:complete];waitFor(^BOOL{return finished;});
    require(!failure&&[result[@"created"] isEqual:@YES]&&registrations==1,@"HTTP201 retains original new-player evidence");
    NSDictionary *boundFresh=[fresh.record copy];finished=NO;
    [enroll registerFreshPlayerWithCompletion:complete];waitFor(^BOOL{return finished;});
    require(!failure&&[result[@"created"] isEqual:@NO]&&registrations==1&&[fresh.record isEqual:boundFresh],@"existing account cannot re-enter enrollment or register again");
    [enroll close];

    NSURL *journalRoot = [[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES] URLByAppendingPathComponent:[@"saomd-native-tests-" stringByAppendingString:NSUUID.UUID.UUIDString] isDirectory:YES];
    MemoryVault *claimVault = [MemoryVault new]; claimVault.record=owner();
    __block NSUInteger credits=0, claimRequests=0; __block NSInteger balance=14;
    __block NSString *firstKey;
    NSMutableSet *seen = [NSMutableSet set];
    SAOSend claimSender = ^(NSURLRequest *request, void (^done)(NSInteger, NSData *, NSError *)) {
      NSDictionary *value;
      if ([request.HTTPMethod isEqual:@"GET"]) value=@{@"id":owner()[@"player_id"], @"diamonds":@(balance)};
      else {
        ++claimRequests;
        NSDictionary *b=[NSJSONSerialization JSONObjectWithData:request.HTTPBody options:0 error:nil];
        require([request.URL.path hasSuffix:@"/saomd-shop/claim"], @"claim uses the verified Shop route");
        require(b.count==4 && [b[@"protocol"] integerValue]==1 && [b[@"client_build"] integerValue]==555 && [b[@"product_id"] isEqual:@"md-5"], @"original Shop request shape retained");
        NSString *key=b[@"request_key"];
        if (!firstKey) firstKey=key;
        if (![seen containsObject:key]) { [seen addObject:key]; ++credits; balance+=5; }
        value=@{@"version":@1, @"scope":@"registered-free-diamond-claim", @"player_id":owner()[@"player_id"],
                @"request_key":key, @"credited":@5, @"diamonds":@19};
      }
      done(200,[NSJSONSerialization dataWithJSONObject:value options:0 error:nil],nil);
    };
    NSDictionary *pack=@{@"protocol":@1,@"client_build":@555,@"product_id":@"md-5"};
    SAOBackendClient *claims=[[SAOBackendClient alloc] initWithVault:claimVault sender:claimSender journalDirectory:journalRoot];
    finished=NO; failure=nil;
    [claims mutatePath:@"/saomd-shop/claim" body:pack expectedScope:@"registered-free-diamond-claim" completion:complete]; waitFor(^BOOL{ return finished; });
    require(!failure && credits==1 && balance==19, @"claim granted once in synthetic ledger");
    require([result[@"ios_request_key"] isEqual:firstKey], @"native acknowledgement key returned");
    NSArray<NSURL *> *files=[NSFileManager.defaultManager contentsOfDirectoryAtURL:journalRoot includingPropertiesForKeys:nil options:0 error:nil];
    require(files.count==1, @"one persistent pending acknowledgement");
    NSString *journal=[NSString stringWithContentsOfURL:files.firstObject encoding:NSUTF8StringEncoding error:nil];
    require([journal rangeOfString:owner()[@"credential"]].location==NSNotFound, @"bearer credential never enters the journal");

    balance+=10; // Independent wallet change; saved receipt still says19.
    SAOBackendClient *reopened=[[SAOBackendClient alloc] initWithVault:claimVault sender:claimSender journalDirectory:journalRoot];
    finished=NO; failure=nil;
    [reopened mutatePath:@"/saomd-shop/claim" body:pack expectedScope:@"registered-free-diamond-claim" completion:complete]; waitFor(^BOOL{ return finished; });
    require(!failure && credits==1 && claimRequests==2, @"restart replays the same claim without another credit");
    require([result[@"request_key"] isEqual:firstKey], @"request key survives restart");
    require([result[@"diamonds"] integerValue]==19 && [result[@"ios_authoritative_diamonds"] integerValue]==29, @"stale receipt cannot replace current wallet total");

    NSUInteger oldRequests=claimRequests;
    finished=NO; failure=nil;
    [reopened mutatePath:@"/saomd-shop/claim" body:@{@"protocol":@1,@"client_build":@555,@"product_id":@"md-25"} expectedScope:@"registered-free-diamond-claim" completion:complete]; waitFor(^BOOL{ return finished; });
    require(failure && claimRequests==oldRequests, @"different selection blocked while acknowledgement is pending");
    finished=NO; failure=nil;
    [reopened acknowledgePath:@"/saomd-shop/claim" requestKey:@"wrong-key" completion:complete]; waitFor(^BOOL{ return finished; });
    require(failure && [NSFileManager.defaultManager fileExistsAtPath:files.firstObject.path], @"wrong acknowledgement cannot clear pending request");
    finished=NO; failure=nil;
    [reopened acknowledgePath:@"/saomd-shop/claim" requestKey:firstKey completion:complete]; waitFor(^BOOL{ return finished; });
    require(!failure && ![NSFileManager.defaultManager fileExistsAtPath:files.firstObject.path], @"matching native acknowledgement clears only its journal");
    finished=NO; failure=nil;
    [reopened acknowledgePath:@"/saomd-shop/claim" requestKey:firstKey completion:complete]; waitFor(^BOOL{ return finished; });
    require(failure != nil, @"missing acknowledgement journal returns an error without a crash");
    require([claimVault.record isEqual:owner()], @"claim/replay did not alter account or formation state");
    __block NSUInteger storyRequests=0, storyCommits=0;
    __block BOOL loseFirstReply=YES;
    __block NSString *storyKey;
    __block NSDictionary *savedStory;
    SAOSend storySender=^(NSURLRequest *request, void (^done)(NSInteger, NSData *, NSError *)) {
      ++storyRequests;
      require([request.URL.path hasSuffix:@"/saomd-api/v1/story/clear"] && [request.HTTPMethod isEqual:@"POST"], @"story clear uses verified route without wallet/formation writes");
      NSDictionary *b=[NSJSONSerialization JSONObjectWithData:request.HTTPBody options:0 error:nil];
      require(b.count==4 && [b[@"quest_id"] isEqual:@1002001] && [b[@"native_stage_id"] isEqual:@100200101] && [b[@"clear_kind"] isEqual:@"battle"], @"story clear uses native identity and server-owned progression");
      if (!storyKey) {
        storyKey=b[@"request_key"]; ++storyCommits;
        savedStory=@{@"version":@1,@"build":@555,@"scope":@"registered-main-story-progress",@"playerId":owner()[@"player_id"],
          @"complete":@YES,@"acknowledged":@YES,@"clearedQuestId":@1002001,@"clearKind":@"battle",
          @"worldIds":@[@1001,@1002,@1003],@"prerequisiteSource":@"quest_appearance.required_cleared_quest",
          @"missionUnlockQuestId":@1002001,@"missionUnlocked":@YES,@"clearedQuestIds":@[@1001001,@1002001],
          @"unlockedQuestIds":@[@1001001,@1002001,@1002002],@"lockedQuestIds":@[@1002003],@"unlockedStageIds":@[@100100101,@100200101,@100200201]};
      }
      require([storyKey isEqual:b[@"request_key"]] && [storyKey hasPrefix:@"story_"], @"story retry retains original server-compatible receipt key");
      if (loseFirstReply) { loseFirstReply=NO; done(0,nil,[NSError errorWithDomain:@"fixture-timeout-after-commit" code:1 userInfo:nil]); }
      else done(200,[NSJSONSerialization dataWithJSONObject:savedStory options:0 error:nil],nil);
    };
    NSDictionary *clear=@{@"quest_id":@1002001,@"native_stage_id":@100200101,@"clear_kind":@"battle"};
    SAOBackendClient *story=[[SAOBackendClient alloc] initWithVault:claimVault sender:storySender journalDirectory:journalRoot];
    finished=NO; failure=nil;
    [story mutatePath:@"/saomd-api/v1/story/clear" body:clear expectedScope:@"registered-main-story-progress" completion:complete]; waitFor(^BOOL{ return finished; });
    require(failure && storyCommits==1, @"lost story reply preserves committed request for retry");
    [story close]; story=nil;
    story=[[SAOBackendClient alloc] initWithVault:claimVault sender:storySender journalDirectory:journalRoot];
    finished=NO; failure=nil;
    [story recoverStoryClearWithCompletion:complete]; waitFor(^BOOL{ return finished; });
    require(!failure && storyCommits==1 && storyRequests==2 && [result[@"missionUnlocked"] boolValue] && [result[@"ios_selection"] isEqual:clear], @"runtime recovery sends the saved clear with its required scope and unlocks Mission without recommit");
    require([result[@"ios_request_key"] isEqual:storyKey] && !result[@"ios_authoritative_diamonds"], @"story saves never manufacture reward totals");
    finished=NO; failure=nil;
    [story acknowledgePath:@"/saomd-api/v1/story/clear" requestKey:storyKey completion:complete]; waitFor(^BOOL{ return finished; });
    require(!failure, @"original story consumer can acknowledge persisted clear");
    require([claimVault.record isEqual:owner()], @"story retries preserve account and formation");
    // Regression fixture from an interrupted Gift Box acknowledgement. Opening
    // another mission kind must neither reuse nor discard this older receipt.
    NSURL *legacyGiftFile=[journalRoot URLByAppendingPathComponent:@"75e8c725c77f04da25bebfbb62a7041a2b5b0803f6c1d8b621e9e2c33f7b85b4.json"];
    NSDictionary *legacyGift=@{@"schema":@1,@"player_id":owner()[@"player_id"],@"path":@"/saomd-missions/action",
      @"request_key":@"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa",
      @"selection":@{@"version":@1,@"build":@555,@"operation":@"claim",@"kind":@"gifts",@"ids":@[@910]}};
    NSData *legacyGiftBytes=[NSJSONSerialization dataWithJSONObject:legacyGift options:0 error:nil];
    require([legacyGiftBytes writeToURL:legacyGiftFile atomically:YES],@"interrupted Gift fixture saved");
    __block NSInteger liveMaterial=17; __block NSUInteger inventoryPages=0;
    __block NSString *missionKey;
    SAOSend materialSender=^(NSURLRequest *request,void (^done)(NSInteger,NSData *,NSError *)){
      id value;
      if([request.HTTPMethod isEqual:@"POST"]){
        NSDictionary *b=[NSJSONSerialization JSONObjectWithData:request.HTTPBody options:0 error:nil];
        require([request.URL.path hasSuffix:@"/saomd-missions/action"] && [b[@"kind"] isEqual:@"normal"],@"material receipt uses original Mission route");
        if(!missionKey)missionKey=b[@"request_key"];
        require([missionKey isEqual:b[@"request_key"]],@"material refresh retries reuse the same claim key");
        value=@{@"scope":@"registered-mission-gift-reply",@"player_id":owner()[@"player_id"],@"request_key":missionKey,
          @"formation_changes":@NO,@"operation":@"claim",@"kind":@"normal",@"ids":@[@1001],@"received_diamonds":@6,
          @"current":@{@"diamond":@19,@"item":@[@{@"id":@501,@"master_item_id":@501,@"amount":@10}],@"title":@[]}};
      }else if([request.URL.path hasSuffix:@"/item-inventory"]){
        ++inventoryPages;
        require([[request valueForHTTPHeaderField:@"Authorization"] isEqual:[@"Bearer " stringByAppendingString:owner()[@"credential"]]],@"item pages remain bound to existing owner credential");
        if([request.URL.query isEqual:@"limit=200&offset=0"]){
          NSMutableArray *rows=[NSMutableArray array];for(int i=1;i<=200;++i)[rows addObject:@{@"item_id":@(i),@"amount":@1}];value=rows;
        }else{
          require([request.URL.query isEqual:@"limit=200&offset=200"],@"only fixed bounded item pagination is generated");
          value=@[@{@"item_id":@501,@"amount":@(liveMaterial)}];
        }
      }else value=@{@"id":owner()[@"player_id"],@"diamonds":@29};
      done(200,[NSJSONSerialization dataWithJSONObject:value options:0 error:nil],nil);
    };
    SAOBackendClient *materials=[[SAOBackendClient alloc] initWithVault:claimVault sender:materialSender journalDirectory:journalRoot];
    NSDictionary *mission=@{@"version":@1,@"build":@555,@"operation":@"claim",@"kind":@"normal",@"ids":@[@1001]};
    finished=NO;failure=nil;
    [materials mutatePath:@"/saomd-missions/action" body:mission expectedScope:@"registered-mission-gift-reply" completion:complete];waitFor(^BOOL{return finished;});
    require(!failure && inventoryPages==2 && [result[@"ios_authoritative_items"][0][@"amount"] isEqual:@17],@"claimed item refresh finds authoritative amount on second page");
    liveMaterial=23;finished=NO;failure=nil;
    [materials mutatePath:@"/saomd-missions/action" body:mission expectedScope:@"registered-mission-gift-reply" completion:complete];waitFor(^BOOL{return finished;});
    require(!failure && inventoryPages==4 && [result[@"ios_authoritative_items"][0][@"amount"] isEqual:@23] &&
      [result[@"current"][@"item"][0][@"amount"] isEqual:@10],@"stale replay item receipt cannot replace newer authoritative material amount");
    finished=NO;failure=nil;
    [materials acknowledgePath:@"/saomd-missions/action" requestKey:missionKey completion:complete];waitFor(^BOOL{return finished;});
    require(!failure && [claimVault.record isEqual:owner()],@"material acknowledgement preserves account and formation");
    require([[NSData dataWithContentsOfURL:legacyGiftFile]isEqual:legacyGiftBytes],
      @"Main claim and acknowledgement preserve the interrupted Gift receipt byte for byte");
    __block NSUInteger coopRequests=0;
    SAOSend coopSender=^(NSURLRequest *request,void (^done)(NSInteger,NSData *,NSError *)){
      ++coopRequests;NSDictionary *b=[NSJSONSerialization JSONObjectWithData:request.HTTPBody options:0 error:nil];
      require([request.HTTPMethod isEqual:@"POST"],@"co-op transport uses verified POST contract");
      NSDictionary *value;
      if([request.URL.path hasSuffix:@"/saomd-multiplayer/identity"]){
        require(b.count==2 && [b[@"protocol"] isEqual:@1] && [b[@"client_build"] isEqual:@555],@"identity request cannot register or change profile");
        value=@{@"version":@1,@"build":@555,@"scope":@"registered-multiplayer-identity",@"complete":@YES,@"player_id":owner()[@"player_id"],@"player_code":owner()[@"player_code"],@"native_user_id":@"100000001"};
      }else{
        require([request.URL.path hasSuffix:@"/saomd-coop/directory"] && [b[@"action"] isEqual:@"search"],@"co-op search reaches only the isolated directory");
        value=@{@"version":@1,@"build":@555,@"scope":@"development-quest-party-directory",@"battle_validated":@NO,@"rewards_enabled":@NO,@"parties":@[],@"reservation":@NO};
      }done(200,[NSJSONSerialization dataWithJSONObject:value options:0 error:nil],nil);
    };
    MemoryVault *empty=[MemoryVault new];SAOBackendClient *coop=[[SAOBackendClient alloc]initWithVault:empty sender:coopSender journalDirectory:journalRoot];
    finished=NO;failure=nil;[coop ensureMultiplayerIdentityWithCompletion:complete];waitFor(^BOOL{return finished;});require(failure && coopRequests==0 && !empty.record,@"unregistered co-op never creates an account");
    [coop close];coop=[[SAOBackendClient alloc]initWithVault:claimVault sender:coopSender journalDirectory:journalRoot];
    finished=NO;failure=nil;[coop ensureMultiplayerIdentityWithCompletion:complete];waitFor(^BOOL{return finished;});require(!failure && [result[@"native_user_id"] isEqual:@"100000001"],@"existing account mapping delivered");
    finished=NO;failure=nil;[coop requestCoopDirectory:@{@"protocol":@1,@"client_build":@555,@"action":@"search",@"session_id":@"11111111-1111-4111-8111-111111111111",@"quest_id":@0} completion:complete];
    waitFor(^BOOL{return finished;});require(!failure && coopRequests==2 && ![result[@"battle_validated"] boolValue],@"directory reply does not falsely confirm a Photon connection");
    require([claimVault.record isEqual:owner()],@"co-op transport preserves account and formation");[coop close];
    [materials close];
    [story close]; [claims close]; [reopened close];
    require([journalRoot.path hasPrefix:NSTemporaryDirectory()] && [journalRoot.lastPathComponent hasPrefix:@"saomd-native-tests-"], @"fixture cleanup stays inside its own temporary directory");
    [NSFileManager.defaultManager removeItemAtURL:journalRoot error:nil];
    [client close]; [broken close];
    printf("PASS: %lu native backend assertions; no real HTTP or account mutation.\n", (unsigned long)assertions);
  }
  return 0;
}
