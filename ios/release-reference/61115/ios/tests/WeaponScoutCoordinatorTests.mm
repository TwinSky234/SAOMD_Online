#import "../native/WeaponScoutCoordinator.h"
#include <cassert>
#include <cstdio>
@interface WeaponClient : SAOBackendClient
@property(strong) NSDictionary *owner;
@property(strong) NSMutableDictionary *transaction;
@property(strong) NSDictionary *profile;
@property(copy) void(^beforeIntent)(void);
@property BOOL loseAck;
@property unsigned intents,checkpoints,acks;
@end
@implementation WeaponClient
- (NSDictionary *)existingPublicOwner:(NSError **)error{return self.owner;}
- (void)recoverWeaponScoutWithCompletion:(SAOReply)done{dispatch_async(dispatch_get_main_queue(),^{done(@{@"transaction":[self.transaction copy],@"current_profile":self.profile},nil);});}
- (void)beginWeaponScoutApplication:(NSString *)key witness:(NSDictionary *)w completion:(SAOReply)done{
 assert([self.transaction[@"request"][@"request_key"] isEqual:key]);++self.intents;
 self.transaction[@"phase"]=@"APPLYING";
 dispatch_async(dispatch_get_main_queue(),^{if(self.beforeIntent)self.beforeIntent();done(@{@"saved":@YES},nil);});
}
- (void)checkpointWeaponScout:(NSString *)key witness:(NSDictionary *)w completion:(SAOReply)done{
 assert([self.transaction[@"phase"] isEqual:@"APPLYING"]||[self.transaction[@"phase"] isEqual:@"CHECKPOINTED"]);
 ++self.checkpoints;self.transaction[@"phase"]=@"CHECKPOINTED";
 dispatch_async(dispatch_get_main_queue(),^{done(@{@"saved":@YES},nil);});
}
- (void)acknowledgeWeaponScout:(NSString *)key witness:(NSDictionary *)w completion:(SAOReply)done{
 assert([self.transaction[@"phase"] isEqual:@"CHECKPOINTED"]);++self.acks;
 dispatch_async(dispatch_get_main_queue(),^{
   if(self.loseAck){done(nil,[NSError errorWithDomain:@"synthetic-lost-ack" code:1 userInfo:nil]);return;}
   self.transaction[@"phase"]=@"DELIVERED";done(@{@"acknowledged":@YES},nil);
 });
}
@end
static NSDictionary *run(SAOWeaponScoutCoordinator *c,WeaponClient *client,SAOReadWeaponWitness read,SAOApplyWeaponReceipt apply,SAOCommitWeaponProfile commit,BOOL success){
 __block BOOL done=NO;__block unsigned callbacks=0;__block NSDictionary *result=nil;
 [c finishWithClient:client readWitness:read apply:apply commit:commit completion:^(NSDictionary *r,NSError *e){assert(NSThread.isMainThread);++callbacks;result=r;assert(success?!e:(e!=nil));done=YES;}];
 NSDate *until=[NSDate dateWithTimeIntervalSinceNow:2];while(!done&&until.timeIntervalSinceNow>0)[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.001]];
 assert(done&&callbacks==1);return result;
}
int main(){@autoreleasepool{
 NSDictionary *f=[NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:@"ios/tests/fixtures/weapon-scout-recovery.json"] options:0 error:nil];assert(f);
 WeaponClient *client=[WeaponClient new];client.owner=@{@"player_id":f[@"owner"]};client.profile=@{@"synthetic":@YES};
 void(^reset)(void)=^{client.transaction=[@{@"owner":f[@"owner"],@"phase":@"RECEIPT",@"request":f[@"request"],@"receipt":f[@"receipt"]} mutableCopy];client.beforeIntent=nil;client.loseAck=NO;client.intents=client.checkpoints=client.acks=0;};
 reset();SAOWeaponScoutCoordinator *c=[SAOWeaponScoutCoordinator new];
 __block NSDictionary *w=f[@"before"];__block unsigned applies=0,commits=0;
 SAOReadWeaponWitness read=^NSDictionary *{return w;};
 SAOApplyWeaponReceipt apply=^BOOL(NSDictionary *tx){assert([client.transaction[@"phase"] isEqual:@"APPLYING"]);assert([w isEqual:f[@"before"]]);++applies;w=f[@"after"];return YES;};
 SAOCommitWeaponProfile commit=^BOOL(NSDictionary *p){assert([w isEqual:f[@"after"]]);++commits;return YES;};
 NSDictionary *ok=run(c,client,read,apply,commit,YES);
 assert([ok[@"native_callback_invoked"] boolValue]&&applies==1&&commits==1&&client.intents==1&&client.checkpoints==1&&client.acks==1);
 // Crash after native callback, before checkpoint: resume saves the full
 // state, without invoking a second constructor/result callback.
 reset();client.transaction[@"phase"]=@"APPLYING";w=f[@"after"];
 ok=run(c,client,read,apply,commit,YES);assert([ok[@"ui_resume_required"] boolValue]&&applies==1&&client.intents==0);
 // A failed full checkpoint never ACKs. The same application recovers later.
 reset();w=f[@"before"];run(c,client,read,apply,^BOOL(NSDictionary *p){return NO;},NO);
 assert(applies==2&&client.checkpoints==0&&client.acks==0&&[client.transaction[@"phase"] isEqual:@"APPLYING"]);
 client.loseAck=YES;run(c,client,read,apply,commit,NO);assert(client.checkpoints==1&&client.acks==1&&applies==2);
 client.loseAck=NO;run(c,client,read,apply,commit,YES);assert(client.acks==2&&applies==2);
 // Intent write yields to UI: any intervening change blocks application.
 reset();w=f[@"before"];client.beforeIntent=^{NSMutableDictionary *changed=[w mutableCopy];changed[@"wallet"]=@499;w=changed;};
 run(c,client,read,apply,commit,NO);assert(applies==2&&client.checkpoints==0&&client.acks==0);
 reset();w=f[@"after"];run(c,client,read,apply,commit,NO);assert(client.intents==0&&client.checkpoints==0); // no intent -> no inferred grant
 reset();w=f[@"before"];client.beforeIntent=^{client.owner=@{@"player_id":@"87654321-4321-4321-4321-cba987654321"};};
 run(c,client,read,apply,commit,NO);assert(applies==2&&client.acks==0);client.beforeIntent=nil;
 puts("PASS: weapon native coordinator requires intent, exact readback and full checkpoint before ACK; callback/checkpoint/ACK interruption recovery never re-applies gear.");
}return 0;}
