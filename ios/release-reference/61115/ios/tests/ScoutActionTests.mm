#import "../backend/SAOBackendClient.h"
#import "../native/ScoutNativeCoordinator.h"
#include "../native/ScoutDrawData.hpp"
#include <cstdio>
#include <cstdlib>
@interface ActionVault : NSObject<SAOAccountVault>
@property NSDictionary *record;
@end
@implementation ActionVault
- (NSDictionary *)load:(NSError **)error{return _record;}
- (BOOL)store:(NSDictionary *)record error:(NSError **)error{_record=[record copy];return YES;}
@end
static unsigned checks;
static void check(BOOL b,int line){if(!b){fprintf(stderr,"FAIL ScoutActionTests:%d\n",line);abort();}++checks;}
#define require(x) check((x),__LINE__)
static void waitFor(BOOL(^done)(void)){NSDate *end=[NSDate dateWithTimeIntervalSinceNow:4];
  while(!done()&&end.timeIntervalSinceNow>0)[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.01]];require(done());}
static NSDictionary *unit(int master,int backend,int level){return @{@"character_id":@(master),@"backend_owned_id":@(backend),@"level":@(level),@"copies":@1,@"rarity":@5};}
static NSDictionary *mapID(int master,int backend,int local){return @{@"character_id":@(master),@"backend_owned_id":@(backend),@"native_user_id":@(local)};}
int main(){@autoreleasepool{
  NSString *owner=@"11111111-1111-4111-8111-111111111111",*digest=[@"a" stringByPaddingToLength:64 withString:@"a" startingAtIndex:0];
  for(NSNumber *scenario in @[@0,@1,@2]){
    NSNumber *crashAfterApply=@(scenario.intValue==1);BOOL rejectCheckpoint=scenario.intValue==2;
    NSURL *root=[[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES] URLByAppendingPathComponent:[@"saomd-action-" stringByAppendingString:NSUUID.UUID.UUIDString]];
    ActionVault *vault=[ActionVault new];vault.record=@{@"player_id":owner,@"player_code":@"SAO-AAAAAAAAAAAAAAAAAAAA",@"credential":@"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"};
    NSDictionary *before=@{@"version":@1,@"build":@555,@"scope":@"registered-owned-profile",@"complete":@YES,@"formation_revision":@2,
      @"player":@{@"id":owner,@"diamonds":@100},@"favorite_character_id":NSNull.null,@"inventory":@[unit(1001,700,80)],
      @"party":@[@{@"slot":@1,@"character_id":@1001,@"backend_owned_id":@700}]};
    NSMutableDictionary *after=[before mutableCopy];after[@"player"]=@{@"id":owner,@"diamonds":@75};after[@"inventory"]=@[unit(35001,900,1),unit(1001,700,80)];
    NSArray *beforeIDs=@[mapID(1001,700,41)],*afterIDs=@[mapID(1001,700,41),mapID(35001,900,1)];
    NSDictionary *selection=@{@"owner":owner,@"client_id":@555001,@"catalog_digest":digest,@"cost":@25,@"count":@1,
      @"pool":@[@{@"characterId":@35001,@"rarity":@5}]};
    NSDictionary *receipt=@{@"draw_id":@"22222222-2222-4222-8222-222222222222",@"banner_id":@"personal-client555",@"expected_catalog_digest":digest,
      @"cost":@25,@"balance":@75,@"results":@[@{@"character_id":@35001,@"rarity":@5,@"copies":@1,@"is_new":@YES,@"replace_item_id":@0,@"replace_item_amount":@0}]};
    NSDictionary *nativeBefore=@{@"native_owner":@"12345",@"formation_digest":digest,@"wallet":@100,
      @"roster":@[@{@"native_user_id":@41,@"character_id":@1001,@"level":@80}],@"items":@[]};
    NSMutableDictionary *nativeAfter=[nativeBefore mutableCopy];nativeAfter[@"wallet"]=@75;
    nativeAfter[@"roster"]=@[@{@"native_user_id":@41,@"character_id":@1001,@"level":@80},@{@"native_user_id":@1,@"character_id":@35001,@"level":@1}];
    __block NSString *key=nil;__block unsigned posts=0,charges=0,applications=0,mappings=0,commits=0;
    SAOSend sender=^(NSURLRequest *request,void(^done)(NSInteger,NSData *,NSError *)){
      require([[request valueForHTTPHeaderField:@"Authorization"] isEqual:[@"Bearer " stringByAppendingString:vault.record[@"credential"]]]);
      if([request.HTTPMethod isEqual:@"POST"]){
        require([request.URL.path hasSuffix:@"/saomd-api/v1/gacha/draw"]);++posts;
        NSDictionary *body=[NSJSONSerialization JSONObjectWithData:request.HTTPBody options:0 error:nil];
        if(!key){key=body[@"request_key"];++charges;}require([key isEqual:body[@"request_key"]]);
        if(posts==1&&scenario.intValue==0){done(0,nil,[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorTimedOut userInfo:nil]);return;}
        done(200,[NSJSONSerialization dataWithJSONObject:receipt options:0 error:nil],nil);
      }else{require([request.HTTPMethod isEqual:@"GET"]&&[request.URL.path hasSuffix:@"/saomd-api/v1/owned-profile"]);
        done(200,[NSJSONSerialization dataWithJSONObject:after options:0 error:nil],nil);}
    };
    SAOBackendClient *client=[[SAOBackendClient alloc]initWithVault:vault sender:sender journalDirectory:[root URLByAppendingPathComponent:@"requests"]];
    __block BOOL done=NO;__block NSDictionary *result=nil;__block NSError *failure=nil;
    SAOReply completed=^(NSDictionary *r,NSError *e){result=r;failure=e;done=YES;};
    [client pendingScoutWithCompletion:completed];waitFor(^BOOL{return done;});require(!failure&&[result[@"pending"]isEqual:@NO]&&posts==0);done=NO;
    [client prepareScoutSelection:selection before:before nativeRoster:beforeIDs formationDigest:digest completion:completed];
    waitFor(^BOOL{return done;});require(!failure&&posts==0);NSString *preparedKey=result[@"request_key"];
    done=NO;[client pendingScoutWithCompletion:completed];waitFor(^BOOL{return done;});require(!failure&&[result[@"pending"]isEqual:@YES]&&posts==0&&[result[@"transaction"][@"request_key"]isEqual:preparedKey]);
    NSURL *nativeRoot=[root URLByAppendingPathComponent:@"native"];
    SAOScoutNativeCoordinator *(^coordinator)(void)=^SAOScoutNativeCoordinator *{
      SAOScoutNativeCoordinator *c=[[SAOScoutNativeCoordinator alloc]initWithJournal:[[SAOScoutNativeJournal alloc]initWithDirectory:nativeRoot]];
      c.profileReady=^BOOL(NSDictionary *profile){++commits;require([profile isEqual:after]);return !(rejectCheckpoint&&commits==1);};return c;
    };
    __block NSDictionary *live=nativeBefore;
    SAOScoutMapping allocate=^NSArray *(NSDictionary *transaction,NSDictionary *profile){
      ++mappings;require([transaction[@"request_key"] isEqual:preparedKey]);
      NSArray *ids=SAOScoutNativeMapping(transaction[@"native_before"],profile);require([ids isEqual:afterIDs]);return ids;
    };
    SAOReadScoutWitness read=^NSDictionary *{return live;};
    SAOApplyScoutReceipt apply=^BOOL(NSDictionary *transaction,NSDictionary *profile,NSArray *ids){
      ++applications;require([ids isEqual:afterIDs]&&[transaction[@"before"] isEqual:before]);
      NSDictionary *payload=SAOScoutDrawData(transaction[@"receipt"],selection,before,profile,beforeIDs,ids);
      require([payload[@"data"][@"items"][0][@"user_data_id"] isEqual:@1]);live=nativeAfter;
      return !crashAfterApply.boolValue;
    };
    done=NO;[coordinator() finishWithClient:client mappingForTransaction:allocate readWitness:read apply:apply completion:completed];
    waitFor(^BOOL{return done;});require(failure&&charges==1&&[key isEqual:preparedKey]);
    require(applications==(scenario.intValue?1u:0u));
    // New coordinator and backend instance simulate process restart. Same key,
    // saved mapping and native readback must prevent a second charge/grant.
    client=[[SAOBackendClient alloc]initWithVault:vault sender:sender journalDirectory:[root URLByAppendingPathComponent:@"requests"]];
    done=NO;failure=nil;[coordinator() finishWithClient:client mappingForTransaction:allocate readWitness:read apply:apply completion:completed];
    waitFor(^BOOL{return done;});require(!failure&&[result[@"acknowledged"] isEqual:@YES]&&charges==1&&applications==1);
    require([result[@"ui_resume_required"] isEqual:@(scenario.intValue!=0)]&&commits==(rejectCheckpoint?2u:1u));
    unsigned previousPosts=posts,previousMappings=mappings;
    done=NO;[coordinator() finishWithClient:client mappingForTransaction:allocate readWitness:read apply:apply completion:completed];
    waitFor(^BOOL{return done;});require(!failure&&[result[@"delivered"] isEqual:@YES]&&posts==previousPosts&&mappings==previousMappings&&applications==1);
    require([before[@"party"] isEqual:after[@"party"]]&&[before[@"formation_revision"] isEqual:@2]);
    require([root.path hasPrefix:NSTemporaryDirectory()]&&[root.lastPathComponent hasPrefix:@"saomd-action-"]);
    [NSFileManager.defaultManager removeItemAtURL:root error:nil];
  }
  printf("PASS: %u synthetic Scout prepare/request/dynamic-mapping/delivery/restart checks.\n",checks);
}return 0;}
