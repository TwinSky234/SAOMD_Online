#import "../native/WeaponScoutStartupCoordinator.h"
#import "../native/WeaponScoutWitness.hpp"
#include <cassert>
#include <cstdio>
@interface StartupWeaponClient : SAOBackendClient
@property(strong) NSDictionary *owner;
@property(strong) NSMutableDictionary *transaction;
@property(strong) NSDictionary *profile;
@property(copy) void(^beforeIntent)(void);
@property BOOL loseAck;
@property unsigned intents,checkpoints,acks;
@end
@implementation StartupWeaponClient
- (NSDictionary *)existingPublicOwner:(NSError **)error{return self.owner;}
- (void)recoverWeaponScoutWithCompletion:(SAOReply)done{
 dispatch_async(dispatch_get_main_queue(),^{done(@{@"transaction":[self.transaction copy],@"current_profile":self.profile},nil);});
}
- (void)beginWeaponScoutApplication:(NSString *)key witness:(NSDictionary *)w completion:(SAOReply)done{
 assert([key isEqual:self.transaction[@"request"][@"request_key"]]);++self.intents;self.transaction[@"phase"]=@"APPLYING";
 dispatch_async(dispatch_get_main_queue(),^{if(self.beforeIntent)self.beforeIntent();done(@{@"saved":@YES},nil);});
}
- (void)checkpointWeaponScout:(NSString *)key witness:(NSDictionary *)w completion:(SAOReply)done{
 assert(([@[@"APPLYING",@"CHECKPOINTED"]containsObject:self.transaction[@"phase"]]));
 ++self.checkpoints;self.transaction[@"phase"]=@"CHECKPOINTED";
 dispatch_async(dispatch_get_main_queue(),^{done(@{@"saved":@YES},nil);});
}
- (void)acknowledgeWeaponScout:(NSString *)key witness:(NSDictionary *)w completion:(SAOReply)done{
 assert([self.transaction[@"phase"]isEqual:@"CHECKPOINTED"]);++self.acks;
 dispatch_async(dispatch_get_main_queue(),^{
  if(self.loseAck){done(nil,[NSError errorWithDomain:@"synthetic-lost-ack" code:1 userInfo:nil]);return;}
  self.transaction[@"phase"]=@"DELIVERED";done(@{@"acknowledged":@YES},nil);
 });
}
@end
static void run(StartupWeaponClient *client,SAOReadWeaponCheckpoint read,SAOLoadWeaponCheckpoint load,SAOReadWeaponWitness live,SAOVerifyWeaponCheckpoint verify,BOOL success){
 __block BOOL done=NO;__block unsigned callbacks=0;
 auto coordinator=[SAOWeaponScoutStartupCoordinator new];
 [coordinator resumeWithClient:client readCheckpoint:read load:load readWitness:live verifyCheckpoint:verify completion:^(NSDictionary *r,NSError *e){
  ++callbacks;assert(NSThread.isMainThread);assert(success?(r&&!e):(!r&&e));done=YES;
 }];
 NSDate *until=[NSDate dateWithTimeIntervalSinceNow:2];while(!done&&until.timeIntervalSinceNow>0)[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.001]];
 assert(done&&callbacks==1);
}
int main(){@autoreleasepool{
 NSArray *fixtures=[NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:@"ios/tests/fixtures/weapon-scout-snapshot.json"]options:0 error:nil];assert(fixtures.count==2);
 for(NSDictionary *f in fixtures){
  auto client=[StartupWeaponClient new];client.owner=@{@"player_id":f[@"transaction"][@"owner"]};client.profile=@{@"synthetic":@YES};
  void(^reset)(NSString *)=^(NSString *phase){client.transaction=[f[@"transaction"]mutableCopy];client.transaction[@"phase"]=phase;client.intents=client.checkpoints=client.acks=0;client.loseAck=NO;client.beforeIntent=nil;};
  __block NSDictionary *saved=f[@"snapshot"],*native=nil;__block unsigned loads=0;__block BOOL durable=YES;
  SAOReadWeaponCheckpoint read=^NSDictionary *{return saved;};
  SAOReadWeaponWitness live=^NSDictionary *{return native;};
  SAOLoadWeaponCheckpoint load=^NSDictionary *(NSDictionary *projected,NSDictionary *tx,NSDictionary *profile){
   assert(([@[@"APPLYING",@"CHECKPOINTED"]containsObject:client.transaction[@"phase"]]));
   assert([SAOWeaponScoutWitness(projected)isEqual:f[@"expected"]]);
   assert([projected[@"payload"][@"party"]isEqual:f[@"snapshot"][@"payload"][@"party"]]);
   assert([projected[@"payload"][@"character"]isEqual:f[@"snapshot"][@"payload"][@"character"]]);
   ++loads;native=SAOWeaponScoutWitness(projected);if(durable)saved=projected;return @{@"owned_binding":@YES};
  };
  SAOVerifyWeaponCheckpoint verify=^BOOL(NSDictionary *expected,NSDictionary *profile){return durable&&[SAOWeaponScoutWitness(saved)isEqual:expected];};
  reset(@"RECEIPT");run(client,read,load,live,verify,YES);
  assert(loads==1&&client.intents==1&&client.checkpoints==1&&client.acks==1);
  assert([saved[@"payload"][@"equipment"]count]==1+[f[@"transaction"][@"request"][@"count"]unsignedIntegerValue]);
  // Crash after intent, before profile adoption: restore from the old full save.
  reset(@"APPLYING");saved=f[@"snapshot"];native=nil;run(client,read,load,live,verify,YES);assert(loads==2&&client.intents==1);
  // Crash after the full checkpoint but before journal checkpoint/ACK. The
  // profile is parsed once on cold start, without appending the gear again.
  reset(@"APPLYING");native=nil;run(client,read,load,live,verify,YES);assert(loads==3&&client.intents==0);
  reset(@"CHECKPOINTED");native=nil;client.loseAck=YES;run(client,read,load,live,verify,NO);assert(loads==4&&client.acks==1);
  client.loseAck=NO;native=nil;run(client,read,load,live,verify,YES);assert(loads==5&&client.acks==2);
  assert([saved[@"payload"][@"equipment"]count]==1+[f[@"transaction"][@"request"][@"count"]unsignedIntegerValue]);
  // An after state without the durable intent is not evidence of this grant.
  reset(@"RECEIPT");run(client,read,load,live,verify,NO);assert(loads==5&&client.acks==0);
  reset(@"CHECKPOINTED");saved=f[@"snapshot"];run(client,read,load,live,verify,NO);assert(loads==5&&client.acks==0);
  // No full saved snapshot, or a snapshot change during the async intent,
  // never invokes the profile loader and never acknowledges a draw.
  reset(@"RECEIPT");saved=nil;run(client,read,load,live,verify,NO);assert(loads==5&&client.acks==0);
  saved=f[@"snapshot"];client.beforeIntent=^{NSMutableDictionary *changed=[saved mutableCopy];changed[@"wallet"]=@1;saved=changed;};
  run(client,read,load,live,verify,NO);assert(loads==5&&client.acks==0);
  // Native adoption alone is insufficient: a failed complete checkpoint leaves
  // the receipt recoverable and does not ACK.
  reset(@"RECEIPT");saved=f[@"snapshot"];durable=NO;run(client,read,load,live,verify,NO);
  assert(loads==6&&client.checkpoints==0&&client.acks==0);
  __weak StartupWeaponClient *weakClient=client;
  reset(@"RECEIPT");durable=YES;native=nil;client.beforeIntent=^{weakClient.owner=@{@"player_id":@"87654321-4321-4321-4321-cba987654321"};};
  run(client,read,load,live,verify,NO);assert(loads==6&&client.acks==0);client.beforeIntent=nil;
 }
 puts("PASS: single/11 weapon cold-start receipt recovery precedes profile merge, preserves formations, parses one complete checkpoint and ACKs only durable exact readback; interruptions do not duplicate gear.");
}return 0;}
