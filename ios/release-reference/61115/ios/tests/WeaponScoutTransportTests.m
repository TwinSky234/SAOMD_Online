#import "../backend/SAOBackendClient.h"
#import "../backend/SAOWeaponScoutJournal.h"
#include <assert.h>
#include <stdio.h>
@interface WeaponVault : NSObject<SAOAccountVault>
@property NSDictionary *record;
@property unsigned writes;
@end
@implementation WeaponVault
- (NSDictionary *)load:(NSError **)error{return _record;}
- (BOOL)store:(NSDictionary *)record error:(NSError **)error{++_writes;_record=record;return YES;}
@end
static NSDictionary *run(void(^operation)(SAOReply),BOOL expectError){
 __block BOOL done=NO;__block NSDictionary *value;__block NSError *error;
 operation(^(NSDictionary *reply,NSError *e){assert(NSThread.isMainThread&&!done);done=YES;value=reply;error=e;});
 NSDate *end=[NSDate dateWithTimeIntervalSinceNow:4];
 while(!done&&end.timeIntervalSinceNow>0)[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.005]];
 assert(done&&((error!=nil)==expectError));return value;
}
int main(void){@autoreleasepool{
 NSDictionary *f=[NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:@"ios/tests/fixtures/weapon-scout-recovery.json"]options:0 error:nil];assert(f);
 NSString *owner=f[@"owner"],*key=f[@"request"][@"request_key"];
 WeaponVault *vault=[WeaponVault new];NSDictionary *identity=@{@"player_id":owner,@"player_code":@"SAO-AAAAAAAAAAAAAAAAAAAA",@"credential":@"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"};vault.record=identity;
 NSURL *root=[[NSURL fileURLWithPath:NSTemporaryDirectory()isDirectory:YES]URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
 __block unsigned posts=0,gets=0,charges=0,acks=0;__block BOOL loseDraw=YES,loseAck=YES,badWallet=YES,badPlayer=NO;NSMutableSet *saved=[NSMutableSet set];
 SAOSend sender=^(NSURLRequest *request,void(^done)(NSInteger,NSData *,NSError *)){
  assert([request.URL.host isEqual:@"dwttylsjxqgpukszxayf.supabase.co"]&&[request.URL.scheme isEqual:@"https"]);
  assert([[request valueForHTTPHeaderField:@"Authorization"]isEqual:[@"Bearer " stringByAppendingString:identity[@"credential"]]]);
  NSDictionary *body=request.HTTPBody?[NSJSONSerialization JSONObjectWithData:request.HTTPBody options:0 error:nil]:nil;
  if([request.URL.path hasSuffix:@"/saomd-weapon-scout/draw"]){
   ++posts;assert([request.HTTPMethod isEqual:@"POST"]&&[body isEqual:f[@"request"]]);
   if(![saved containsObject:body[@"request_key"]]){[saved addObject:body[@"request_key"]];++charges;}
   if(loseDraw){loseDraw=NO;NSError *e=[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorTimedOut userInfo:nil];done(0,nil,e);done(0,nil,e);return;}
   NSData *data=[NSJSONSerialization dataWithJSONObject:f[@"receipt"]options:0 error:nil];done(200,data,nil);done(200,data,nil);
  }else if([request.URL.path hasSuffix:@"/saomd-api/v1/owned-profile"]){
   ++gets;assert([request.HTTPMethod isEqual:@"GET"]);
   NSDictionary *profile=@{@"version":@1,@"build":@555,@"scope":@"registered-owned-profile",@"complete":@YES,
    @"player":badPlayer?(id)NSNull.null:@{@"id":owner,@"diamonds":badWallet?@486:@485}};
   NSData *data=[NSJSONSerialization dataWithJSONObject:profile options:0 error:nil];done(200,data,nil);done(200,data,nil);
  }else if([request.URL.path hasSuffix:@"/saomd-weapon-scout/ack"]){
   ++acks;assert([request.HTTPMethod isEqual:@"POST"]&&body.count==3&&[body[@"request_key"]isEqual:key]&&
    [body[@"draw_id"]isEqual:f[@"receipt"][@"draw_id"]]&&[body[@"native_after_digest"]isEqual:f[@"receipt"][@"expected_native_digest"]]);
   if(loseAck){loseAck=NO;done(0,nil,[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorTimedOut userInfo:nil]);return;}
   NSData *data=[NSJSONSerialization dataWithJSONObject:f[@"ack"]options:0 error:nil];done(200,data,nil);done(200,data,nil);
  }else assert(!"Unexpected network route: no character draw or formation request is permitted");
 };
 SAOBackendClient *client=[[SAOBackendClient alloc]initWithVault:vault sender:sender journalDirectory:root];
 assert(![NSFileManager.defaultManager fileExistsAtPath:root.path]);
 assert(![run(^(SAOReply done){[client pendingWeaponScoutWithCompletion:done];},NO)[@"pending"]boolValue]);assert(posts==0&&gets==0);
 run(^(SAOReply done){[client prepareWeaponScout:f[@"request"]completion:done];},NO);assert(posts==0);
 NSString *contents=[NSString stringWithContentsOfURL:[root URLByAppendingPathComponent:@"weapon-scout-transaction-v1.json"]encoding:NSUTF8StringEncoding error:nil];
 assert(contents&&[contents rangeOfString:identity[@"credential"]].location==NSNotFound);
 run(^(SAOReply done){[client recoverWeaponScoutWithCompletion:done];},YES);assert(posts==1&&charges==1&&gets==0);
 client=[[SAOBackendClient alloc]initWithVault:vault sender:sender journalDirectory:root];
 run(^(SAOReply done){[client recoverWeaponScoutWithCompletion:done];},YES);assert(posts==2&&charges==1&&gets==1);
 badWallet=NO;badPlayer=YES;run(^(SAOReply done){[client recoverWeaponScoutWithCompletion:done];},YES);assert(posts==2&&gets==2);
 badPlayer=NO;client=[[SAOBackendClient alloc]initWithVault:vault sender:sender journalDirectory:root];
 NSDictionary *reply=run(^(SAOReply done){[client recoverWeaponScoutWithCompletion:done];},NO);assert([reply[@"transaction"][@"phase"]isEqual:@"RECEIPT"]&&posts==2&&charges==1&&gets==3);
 run(^(SAOReply done){[client prepareWeaponScout:f[@"request"]completion:done];},YES);
 run(^(SAOReply done){[client prepareScoutSelection:@{@"owner":owner}before:@{}nativeRoster:@[]formationDigest:f[@"request"][@"formation_digest"]completion:done];},YES);
 run(^(SAOReply done){[client acknowledgeWeaponScout:key witness:f[@"after"]completion:done];},YES);assert(acks==0);
 run(^(SAOReply done){[client beginWeaponScoutApplication:key witness:f[@"before"]completion:done];},NO);
 run(^(SAOReply done){[client beginWeaponScoutApplication:key witness:f[@"after"]completion:done];},YES);
 run(^(SAOReply done){[client checkpointWeaponScout:key witness:f[@"after"]completion:done];},NO);
 run(^(SAOReply done){[client acknowledgeWeaponScout:key witness:f[@"after"]completion:done];},YES);assert(acks==1);
 client=[[SAOBackendClient alloc]initWithVault:vault sender:sender journalDirectory:root];
 run(^(SAOReply done){[client acknowledgeWeaponScout:key witness:f[@"after"]completion:done];},NO);assert(acks==2&&charges==1);
 run(^(SAOReply done){[client acknowledgeWeaponScout:key witness:f[@"after"]completion:done];},NO);assert(acks==2);
 assert(![run(^(SAOReply done){[client recoverWeaponScoutWithCompletion:done];},NO)[@"pending"]boolValue]);assert(posts==2&&gets==3);
 vault.record=@{@"player_id":@"87654321-4321-4321-4321-cba987654321",@"player_code":identity[@"player_code"],@"credential":identity[@"credential"]};
 run(^(SAOReply done){[client pendingWeaponScoutWithCompletion:done];},YES);assert(posts==2&&charges==1);vault.record=identity;
 [client close];run(^(SAOReply done){[client prepareWeaponScout:f[@"request"]completion:done];},YES);
 assert(vault.writes==0&&[vault.record isEqual:identity]);assert([NSFileManager.defaultManager removeItemAtURL:root error:nil]);
 puts("PASS: weapon transport reuses durable request after restart, refuses stale profiles/owners, ignores duplicate callbacks and retries ACK without another charge.");
}return 0;}
