#import "../backend/SAOBackendClient.h"
#import "../backend/SAOStartupCallbacks.h"
#include <stdio.h>
@interface NameVault:NSObject<SAOAccountVault>
@property NSDictionary *record;
@end
@implementation NameVault
- (NSDictionary *)load:(NSError **)error{return _record;}
- (BOOL)store:(NSDictionary *)record error:(NSError **)error{_record=[record copy];return YES;}
@end
static unsigned checks;static void require(BOOL v){if(!v)abort();++checks;}
static NSDictionary *owner(void){return @{@"credential":@"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",@"player_id":@"11111111-1111-4111-8111-111111111111",@"player_code":@"SAO-AAAAAAAAAAAAAAAAAAAA"};}
static void waitFor(BOOL (^done)(void)){NSDate *end=[NSDate dateWithTimeIntervalSinceNow:4];while(!done()&&end.timeIntervalSinceNow>0)[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.005]];require(done());}
int main(){@autoreleasepool{
 NSURL *root=[[NSURL fileURLWithPath:NSTemporaryDirectory()]URLByAppendingPathComponent:[@"saomd-name-" stringByAppendingString:NSUUID.UUID.UUIDString]];
 for(NSString *scenario in @[@"success",@"lost",@"conflict",@"owner-switch",@"formation-drift",@"empty",@"existing"]){
  NameVault *vault=[NameVault new];vault.record=owner();NSError *error=nil;
  NSURL *file=[root URLByAppendingPathComponent:[scenario stringByAppendingString:@"/ledger.json"]];
  SAOStartupLedger *ledger=[[SAOStartupLedger alloc]initWithURL:file error:&error];require(ledger&&!error);
  if(![scenario isEqual:@"existing"]){
   require([ledger observeBeforeStartup:YES credentialExists:NO gameDataExists:NO formationExists:NO error:&error]);
   NSString *hash=[@"a" stringByPaddingToLength:64 withString:@"a" startingAtIndex:0];
   require([ledger credentialWritten:hash error:&error]);require([ledger bindOwner:owner()[@"player_id"] fingerprint:hash created:YES error:&error]);
   require([ledger recordOriginalRegistration:@{@"player_id":owner()[@"player_id"],@"player_code":owner()[@"player_code"],@"created":@YES} owner:owner()[@"player_id"] error:&error]);
  }
  __block NSDictionary *server=@{@"scope":@"registered-owned-profile",@"complete":@YES,@"player":@{@"id":owner()[@"player_id"],@"display_name":@"Adventurer",@"diamonds":@77},
     @"formation_revision":@2,@"party":@[@{@"slot":@2,@"character_id":@35001}],@"inventory":@[@{@"character_id":@35001,@"level":@80}]};
  NSDictionary *original=server;__block unsigned gets=0,posts=0;__block BOOL lose=[scenario isEqual:@"lost"];
  NSMutableArray *bodies=[NSMutableArray array];
  if([scenario isEqual:@"conflict"]){require([ledger recordNameIntent:@"Asuna" expectedName:@"Adventurer" owner:owner()[@"player_id"] error:&error]);NSMutableDictionary *p=[server[@"player"] mutableCopy],*s=[server mutableCopy];p[@"display_name"]=@"Sinon";s[@"player"]=p;server=s;}
  SAOSend sender=^(NSURLRequest *request,void (^complete)(NSInteger,NSData *,NSError *)){
   require([request valueForHTTPHeaderField:@"Authorization"]!=nil);
   NSDictionary *reply=server;NSInteger status=200;
   if([request.HTTPMethod isEqual:@"POST"]){
    ++posts;require([request.URL.path hasSuffix:@"/v1/profile/name"]);
    NSDictionary *body=[NSJSONSerialization JSONObjectWithData:request.HTTPBody options:0 error:nil];[bodies addObject:body];require(body.count==4);
    NSString *current=server[@"player"][@"display_name"];
    if(![current isEqual:body[@"display_name"]]&&![current isEqual:body[@"expected_name"]]){status=409;reply=@{@"error":@"conflict"};}
    else {NSMutableDictionary *p=[server[@"player"] mutableCopy],*s=[server mutableCopy];p[@"display_name"]=body[@"display_name"];s[@"player"]=p;server=s;
      reply=@{@"version":@1,@"build":@555,@"scope":@"registered-profile-name",@"player_id":owner()[@"player_id"],@"display_name":body[@"display_name"],@"confirmed":@YES};
      if(lose){lose=NO;status=500;reply=@{@"error":@"lost after save"};}
      if([scenario isEqual:@"formation-drift"]){s=[server mutableCopy];s[@"formation_revision"]=@3;server=s;}
    }
   }else{
    ++gets;require([request.URL.path hasSuffix:@"/v1/owned-profile"]);
    if([scenario isEqual:@"owner-switch"]){NSMutableDictionary *other=[owner() mutableCopy];other[@"player_id"]=@"22222222-2222-4222-8222-222222222222";vault.record=other;}
   }
   NSData *data=[NSJSONSerialization dataWithJSONObject:reply options:0 error:nil];complete(status,data,nil);complete(status,data,nil); // duplicate transport completion
  };
  SAOBackendClient *client=[[SAOBackendClient alloc]initWithVault:vault sender:sender journalDirectory:[root URLByAppendingPathComponent:scenario]];
  __block BOOL done=NO;__block NSError *failure=nil;__block NSDictionary *result=nil;__block unsigned callbacks=0;
  SAOReply complete=^(NSDictionary *r,NSError *e){result=r;failure=e;++callbacks;done=YES;};
  NSString *name=[scenario isEqual:@"empty"]?@"":@"Asuna";
  [client saveFreshStartupName:name owner:owner()[@"player_id"] ledger:ledger completion:complete];waitFor(^BOOL{return done;});require(callbacks==1);
  if([scenario isEqual:@"lost"]){
    require(failure&&!result&&posts==1&&![[ledger snapshotForOwner:owner()[@"player_id"]] objectForKey:@"verified_name"]);
    ledger=[[SAOStartupLedger alloc]initWithURL:file error:nil];require(ledger!=nil);done=NO;
    [client saveFreshStartupName:name owner:owner()[@"player_id"] ledger:ledger completion:complete];waitFor(^BOOL{return done;});
    require(callbacks==2&&[bodies[0] isEqual:bodies[1]]&&posts==2);
  }
  if([scenario isEqual:@"success"]||[scenario isEqual:@"lost"]){
    require(!failure&&result&&[result[@"player"][@"display_name"] isEqual:@"Asuna"]);
    require([result[@"party"] isEqual:original[@"party"]]&&[result[@"inventory"] isEqual:original[@"inventory"]]&&[result[@"formation_revision"] isEqual:@2]&&[result[@"player"][@"diamonds"] isEqual:@77]);
    require([[ledger snapshotForOwner:owner()[@"player_id"]][@"verified_name"] isEqual:@"Asuna"]&&[vault.record isEqual:owner()]);
    require(![ledger recordNameIntent:@"Yuuki" expectedName:@"Asuna" owner:owner()[@"player_id"] error:nil]);
  }else {require(failure&&!result);require(![ledger snapshotForOwner:owner()[@"player_id"]][@"verified_name"]);}
  if([scenario isEqual:@"existing"])require(gets==0&&posts==0);
  if([scenario isEqual:@"owner-switch"]||[scenario isEqual:@"empty"])require(posts==0);
  [client close];
 }
 require([root.path hasPrefix:NSTemporaryDirectory()]&&[root.lastPathComponent hasPrefix:@"saomd-name-"]);[NSFileManager.defaultManager removeItemAtURL:root error:nil];
 printf("PASS: %u fresh startup name, durable retry, owner drift and formation preservation checks; synthetic HTTP only.\n",checks);
}return 0;}
