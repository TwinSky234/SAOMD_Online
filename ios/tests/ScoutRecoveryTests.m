#import "../backend/SAOBackendClient.h"
#import "../backend/SAOScoutJournal.h"
#include <stdlib.h>
#include <stdio.h>
@interface ScoutVault : NSObject<SAOAccountVault>
@property NSDictionary *record;
@end
@implementation ScoutVault
- (NSDictionary *)load:(NSError **)error{return _record;}
- (BOOL)store:(NSDictionary *)record error:(NSError **)error{_record=[record copy];return YES;}
@end
static unsigned checks;
static void assertion(BOOL b,int line){if(!b){fprintf(stderr,"FAIL: ScoutRecoveryTests.m:%d\n",line);abort();}++checks;}
#define require(b) assertion((b),__LINE__)
static void waitFor(BOOL(^ready)(void)){NSDate *end=[NSDate dateWithTimeIntervalSinceNow:4];while(!ready()&&end.timeIntervalSinceNow>0)[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.01]];require(ready());}
static NSDictionary *unit(int master,int backend,int level,int copies){return @{@"character_id":@(master),@"backend_owned_id":@(backend),@"level":@(level),@"copies":@(copies),@"rarity":@5};}
static NSDictionary *native(int master,int backend,int local){return @{@"character_id":@(master),@"backend_owned_id":@(backend),@"native_user_id":@(local)};}
int main(){@autoreleasepool{
  NSString *owner=@"11111111-1111-4111-8111-111111111111",*formation=[@"f" stringByPaddingToLength:64 withString:@"f" startingAtIndex:0],*catalog=[@"a" stringByPaddingToLength:64 withString:@"a" startingAtIndex:0];
  ScoutVault *vault=[ScoutVault new];vault.record=@{@"player_id":owner,@"player_code":@"SAO-AAAAAAAAAAAAAAAAAAAA",@"credential":@"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"};
  NSDictionary *before=@{@"version":@1,@"build":@555,@"scope":@"registered-owned-profile",@"complete":@YES,@"formation_revision":@2,
    @"player":@{@"id":owner,@"diamonds":@100,@"profile_comment":@"Ready for battle",@"display_title_id":@15},@"favorite_character_id":NSNull.null,@"inventory":@[unit(1001,700,80,1)],@"party":@[@{@"slot":@1,@"character_id":@1001,@"backend_owned_id":@700}]};
  NSMutableDictionary *after=[before mutableCopy];after[@"player"]=@{@"id":owner,@"diamonds":@92,@"profile_comment":@"Ready for battle",@"display_title_id":@15};after[@"inventory"]=@[unit(1001,700,80,1),unit(35001,900,1,1)];
  NSArray *oldNative=@[native(1001,700,41)],*newNative=@[native(1001,700,41),native(35001,900,96)];
  NSDictionary *selection=@{@"owner":owner,@"catalog_digest":catalog,@"client_id":@555001,@"cost":@25,@"count":@1,@"pool":@[@{@"characterId":@35001,@"rarity":@5}]};
  NSDictionary *receipt=@{@"draw_id":@"22222222-2222-4222-8222-222222222222",@"banner_id":@"personal-client555",@"expected_catalog_digest":catalog,@"cost":@25,@"balance":@75,
    @"results":@[@{@"character_id":@35001,@"rarity":@5,@"copies":@1,@"is_new":@YES,@"replace_item_id":@0,@"replace_item_amount":@0}]};
  NSURL *root=[[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES] URLByAppendingPathComponent:[@"saomd-scout-recovery-" stringByAppendingString:NSUUID.UUID.UUIDString] isDirectory:YES];
  __block unsigned posts=0,gets=0,charges=0;__block BOOL drop=YES,wrongProfile=YES;__block NSString *savedKey=nil;NSMutableSet *keys=[NSMutableSet set];
  SAOSend send=^(NSURLRequest *request,void(^done)(NSInteger,NSData *,NSError *)){
    require([request.URL.host isEqual:@"dwttylsjxqgpukszxayf.supabase.co"]&&[request.URL.scheme isEqual:@"https"]);
    require([[request valueForHTTPHeaderField:@"Authorization"] isEqual:[@"Bearer " stringByAppendingString:vault.record[@"credential"]]]);
    if([request.HTTPMethod isEqual:@"POST"]){++posts;require([request.URL.path hasSuffix:@"/saomd-api/v1/gacha/draw"]);
      NSDictionary *body=[NSJSONSerialization JSONObjectWithData:request.HTTPBody options:0 error:nil];
      require(body.count==4&&[body[@"banner_id"] isEqual:@"personal-client555"]&&[body[@"count"] isEqual:@1]&&[body[@"expected_catalog_digest"] isEqual:catalog]);
      if(!savedKey)savedKey=body[@"request_key"];require([savedKey isEqual:body[@"request_key"]]);
      if(![keys containsObject:savedKey]){[keys addObject:savedKey];++charges;}
      if(drop){drop=NO;done(0,nil,[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorTimedOut userInfo:nil]);return;}
      done(200,[NSJSONSerialization dataWithJSONObject:receipt options:0 error:nil],nil);
    }else{++gets;require([request.HTTPMethod isEqual:@"GET"]&&[request.URL.path hasSuffix:@"/saomd-api/v1/owned-profile"]);
      NSMutableDictionary *profile=[after mutableCopy];if(wrongProfile)profile[@"player"]=@{@"id":@"33333333-3333-4333-8333-333333333333",@"diamonds":@92};
      done(200,[NSJSONSerialization dataWithJSONObject:profile options:0 error:nil],nil);}
  };
  __block BOOL finished=NO;__block NSDictionary *reply=nil;__block NSError *error=nil;
  SAOReply complete=^(NSDictionary *r,NSError *e){require(NSThread.isMainThread);reply=r;error=e;finished=YES;};
  SAOBackendClient *client=[[SAOBackendClient alloc]initWithVault:vault sender:send journalDirectory:root];
  [client recoverScoutWithCompletion:complete];waitFor(^BOOL{return finished;});require(!error&&[reply[@"pending"] isEqual:@NO]&&posts==0&&gets==0);
  finished=NO;[client prepareScoutSelection:selection before:before nativeRoster:oldNative formationDigest:formation completion:complete];waitFor(^BOOL{return finished;});
  require(!error&&[reply[@"phase"] isEqual:@"REQUESTED"]&&posts==0);NSString *key=reply[@"request_key"];require([key hasPrefix:@"scout_"]);
  NSURL *file=[root URLByAppendingPathComponent:@"scout-transaction-v1.json"];
  NSString *contents=[NSString stringWithContentsOfURL:file encoding:NSUTF8StringEncoding error:nil];require([contents rangeOfString:vault.record[@"credential"]].location==NSNotFound);
  finished=NO;[client recoverScoutWithCompletion:complete];waitFor(^BOOL{return finished;});require(error&&posts==1&&charges==1&&gets==0);
  // Simulate process death after server commit but before receipt delivery.
  client=[[SAOBackendClient alloc]initWithVault:vault sender:send journalDirectory:root];finished=NO;
  [client recoverScoutWithCompletion:complete];waitFor(^BOOL{return finished;});require(error&&posts==2&&charges==1&&gets==1);
  // Even a failed/mismatched profile refresh must retain the committed receipt.
  wrongProfile=NO;client=[[SAOBackendClient alloc]initWithVault:vault sender:send journalDirectory:root];finished=NO;
  [client recoverScoutWithCompletion:complete];waitFor(^BOOL{return finished;});require(!error&&posts==2&&charges==1&&gets==2);
  require([reply[@"transaction"][@"phase"] isEqual:@"RECEIPT"]&&[reply[@"transaction"][@"receipt"][@"balance"] isEqual:@75]&&[reply[@"current_profile"][@"player"][@"diamonds"] isEqual:@92]);
  client=[[SAOBackendClient alloc]initWithVault:vault sender:send journalDirectory:root];finished=NO;
  [client recoverScoutWithCompletion:complete];waitFor(^BOOL{return finished;});require(!error&&posts==2&&charges==1&&gets==3);
  finished=NO;[client acknowledgeScoutDraw:receipt[@"draw_id"] nativeRoster:newNative formationDigest:formation requestKey:key completion:complete];waitFor(^BOOL{return finished;});require(error!=nil);
  finished=NO;[client recordScoutNativeProfile:after nativeRoster:newNative formationDigest:catalog requestKey:key completion:complete];waitFor(^BOOL{return finished;});require(error!=nil);
  finished=NO;[client recordScoutNativeProfile:after nativeRoster:@[native(1001,700,1),native(35001,900,96)] formationDigest:formation requestKey:key completion:complete];waitFor(^BOOL{return finished;});require(error!=nil);
  finished=NO;[client recordScoutNativeProfile:after nativeRoster:newNative formationDigest:formation requestKey:key completion:complete];waitFor(^BOOL{return finished;});require(!error);
  finished=NO;[client acknowledgeScoutDraw:receipt[@"draw_id"] nativeRoster:newNative formationDigest:formation requestKey:key completion:complete];waitFor(^BOOL{return finished;});require(!error&&[reply[@"acknowledged"] boolValue]);
  client=[[SAOBackendClient alloc]initWithVault:vault sender:send journalDirectory:root];finished=NO;
  [client recoverScoutWithCompletion:complete];waitFor(^BOOL{return finished;});require(!error&&[reply[@"delivered"] boolValue]&&posts==2&&gets==3&&charges==1);
  // A new draw is possible only via a new explicit prepare after delivery.
  finished=NO;[client prepareScoutSelection:selection before:after nativeRoster:newNative formationDigest:formation completion:complete];waitFor(^BOOL{return finished;});require(!error&&![reply[@"request_key"] isEqual:key]&&posts==2);
  finished=NO;[client acknowledgeScoutDraw:receipt[@"draw_id"] nativeRoster:newNative formationDigest:formation requestKey:key completion:complete];waitFor(^BOOL{return finished;});require(error!=nil);
  SAOScoutJournal *journal=[[SAOScoutJournal alloc]initWithDirectory:root];NSError *wrong=nil;require(![journal snapshotForOwner:@"33333333-3333-4333-8333-333333333333" error:&wrong]&&wrong);
  NSDictionary *originalOwner=[vault.record copy];vault.record=@{@"player_id":@"33333333-3333-4333-8333-333333333333",@"player_code":@"SAO-BBBBBBBBBBBBBBBBBBBB",@"credential":originalOwner[@"credential"]};
  finished=NO;[client recoverScoutWithCompletion:complete];waitFor(^BOOL{return finished;});require(error&&posts==2&&gets==3);vault.record=originalOwner;
  [@"corrupted" writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:nil];finished=NO;
  [client recoverScoutWithCompletion:complete];waitFor(^BOOL{return finished;});require(error&&posts==2&&charges==1);
  require([before[@"formation_revision"] isEqual:@2]&&[after[@"formation_revision"] isEqual:@2]&&[before[@"party"] isEqual:after[@"party"]]);
  SAOScoutJournal *itemJournal=[[SAOScoutJournal alloc]initWithDirectory:[root URLByAppendingPathComponent:@"item-request"]];
  NSMutableDictionary *itemSelection=[@{@"owner":owner,@"client_id":@1700060051,@"cost":@1,@"count":@1,
    @"medal":@{@"id":@60051,@"revision":@1,@"before":@1},@"pool":@[@{@"characterId":@35001,@"rarity":@5}]} mutableCopy];
  error=nil;
  require(![itemJournal prepareSelection:itemSelection before:before nativeRoster:oldNative formationDigest:formation error:&error]&&error);
  itemSelection[@"medal"]=@{@"id":@60051,@"revision":@1,@"before":@1,@"event_id":@402702};
  error=nil;
  NSDictionary *itemRequest=[itemJournal prepareSelection:itemSelection before:before nativeRoster:oldNative formationDigest:formation error:&error];
  NSString *itemKey=itemRequest[@"request_key"];
  require(itemRequest&&!error&&[itemKey hasPrefix:@"item_scout_"]);
  NSMutableDictionary *itemReceipt=[@{@"scope":@"registered-item-scout",@"player_id":owner,@"draw_id":receipt[@"draw_id"],
    @"banner_id":@1700060051,@"event_id":@402703,@"cost":@1,@"item_id":@60051,@"revision":@1,@"items_before":@1,@"items_after":@0,
    @"diamonds":@100,@"result":receipt[@"results"][0]} mutableCopy];
  require(![itemJournal recordReceipt:itemReceipt owner:owner requestKey:itemKey error:&error]&&error);
  itemReceipt[@"event_id"]=@402702;
  error=nil;
  require([itemJournal recordReceipt:itemReceipt owner:owner requestKey:itemKey error:&error]&&!error);
  require([[itemJournal snapshotForOwner:owner error:&error][@"phase"]isEqual:@"RECEIPT"]&&!error);
  require([root.path hasPrefix:NSTemporaryDirectory()]&&[root.lastPathComponent hasPrefix:@"saomd-scout-recovery-"]);[NSFileManager.defaultManager removeItemAtURL:root error:nil];
  printf("PASS: %u Scout crash recovery, durable receipt, fresh wallet and formation preservation assertions; synthetic HTTP only.\n",checks);
}return 0;}
