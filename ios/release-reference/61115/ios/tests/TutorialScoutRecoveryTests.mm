#import "../native/TutorialScoutCoordinator.h"
#include "../native/ScoutDrawData.hpp"
#include "../native/TutorialScoutContract.hpp"
#include <cstdio>
#include <cstdlib>
@interface SAOStartupLedger(TestRegistration)
- (BOOL)recordOriginalRegistration:(NSDictionary *)receipt owner:(NSString *)owner error:(NSError **)error;
@end
static unsigned checks;
static void require(bool ok){if(!ok){std::fprintf(stderr,"FAIL tutorial Scout check %u\n",checks+1);std::abort();}++checks;}
static NSError *lost(){return [NSError errorWithDomain:@"synthetic-loss" code:1 userInfo:nil];}
@interface TutorialClient : SAOBackendClient
@property(strong) NSDictionary *owner,*profile,*receipt;
@property(strong) NSURL *root;
@property BOOL granted,losePost,loseProfile,loseAck,duplicateReply;
@property unsigned posts,grants,reads,acks;
@property BOOL completionBeforeAck,deferAck;
@end
@implementation TutorialClient
- (NSDictionary *)existingPublicOwner:(NSError **)error{return self.owner;}
- (void)mutatePath:(NSString *)path body:(NSDictionary *)body expectedScope:(NSString *)scope completion:(SAOReply)done {
  require([path isEqual:@"/saomd-tutorial-scout/claim"]&&[scope isEqual:@"reconstructed-free-tutorial-scout"]);
  require([body isEqual:@{@"protocol":@1,@"build":@555,@"revision":@"approximate-seven-v1"}]);
  NSDictionary *state=[[[SAOScoutJournal alloc]initForTutorialWithDirectory:self.root]snapshotForOwner:self.owner[@"player_id"] error:nil];
  require([state[@"phase"]isEqual:@"REQUESTED"]&&state[@"native_witness"]);
  ++self.posts;if(!self.granted){self.granted=YES;++self.grants;}
  if(self.losePost){self.losePost=NO;done(nil,lost());return;}
  NSMutableDictionary *r=[self.receipt mutableCopy];r[@"replayed"]=@(self.posts>1);r[@"ios_request_key"]=@"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa";r[@"ios_authoritative_diamonds"]=@107;
  done(r,nil);if(self.duplicateReply)done(r,nil);
}
- (void)readPath:(NSString *)path completion:(SAOReply)done {
  require([path isEqual:@"/saomd-api/v1/owned-profile"]);++self.reads;
  if(self.loseProfile){self.loseProfile=NO;done(nil,lost());return;}
  done(self.profile,nil);if(self.duplicateReply)done(self.profile,nil);
}
- (void)acknowledgePath:(NSString *)path requestKey:(NSString *)key completion:(SAOReply)done {
  require([path isEqual:@"/saomd-tutorial-scout/claim"]&&[key isEqual:@"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"]);++self.acks;
  NSDictionary *state=[[[SAOScoutJournal alloc]initForTutorialWithDirectory:self.root]snapshotForOwner:self.owner[@"player_id"] error:nil];require([state[@"phase"]isEqual:@"DELIVERED"]);
  require(self.completionBeforeAck);
  if(self.deferAck)return; // Simulate cleanup that never replies; UI must already be ready.
  if(self.loseAck){self.loseAck=NO;done(nil,lost());return;}done(@{@"acknowledged":@YES},nil);
}
@end
static NSDictionary *character(int master,int backend,int level,int rarity){return @{@"character_id":@(master),@"backend_owned_id":@(backend),@"level":@(level),@"rarity":@(rarity),@"copies":@1};}
int main(){@autoreleasepool{
 NSString *owner=@"11111111-1111-4111-8111-111111111111",*formation=[@"b" stringByPaddingToLength:64 withString:@"b" startingAtIndex:0];
 for(NSString *scenario in @[@"normal",@"post-loss",@"profile-loss",@"callback-loss",@"checkpoint-loss",@"ack-loss",@"deferred-ack",@"partial",@"duplicate-reply",@"old-account",@"bad-cost"]){
  NSURL *root=[[[NSURL fileURLWithPath:NSTemporaryDirectory()]URLByAppendingPathComponent:[@"saomd-tutorial-recovery-" stringByAppendingString:NSUUID.UUID.UUIDString]]URLByResolvingSymlinksInPath];
  SAOStartupLedger *ledger=[[SAOStartupLedger alloc]initWithURL:[root URLByAppendingPathComponent:@"startup.json"]error:nil];
  BOOL old=[scenario isEqual:@"old-account"];
  require([ledger observeBeforeStartup:YES credentialExists:old gameDataExists:old formationExists:old error:nil]==!old);
  if(!old){require([ledger credentialWritten:formation error:nil]);require([ledger bindOwner:owner fingerprint:formation created:YES error:nil]);
   require([ledger recordOriginalRegistration:@{@"player_id":owner,@"player_code":@"SAO-ABCDEF0123456789ABCD",@"created":@YES}owner:owner error:nil]);}
  NSDictionary *before=@{@"version":@1,@"build":@555,@"scope":@"registered-owned-profile",@"complete":@YES,
    @"player":@{@"id":owner,@"diamonds":@100},@"formation_revision":@2,@"favorite_character_id":@11001,
    @"party":@[@{@"slot":@1,@"character_id":@11001,@"backend_owned_id":@700}],@"inventory":@[character(11001,700,3,1)]};
  NSArray *mapping=@[@{@"character_id":@11001,@"backend_owned_id":@700,@"native_user_id":@41}];
  NSMutableDictionary *after=[before mutableCopy];after[@"player"]=@{@"id":owner,@"diamonds":@107};after[@"inventory"]=@[character(11001,700,3,1),character(35001,900,1,5)];
  NSArray *afterMap=SAOScoutNativeMapping(mapping,after);NSMutableArray *rows=[NSMutableArray array];for(NSDictionary *r in afterMap)[rows addObject:@{@"native_user_id":r[@"native_user_id"],@"character_id":r[@"character_id"],@"level":[r[@"character_id"]isEqual:@11001]?@3:@1}];
  NSDictionary *beforeWitness=@{@"native_owner":@"12345",@"formation_digest":formation,@"wallet":@100,
    @"roster":@[@{@"native_user_id":@41,@"character_id":@11001,@"level":@3}],@"items":@[@{@"master_item_id":@2003,@"amount":@7}]};
  NSMutableDictionary *afterWitness=[beforeWitness mutableCopy];afterWitness[@"wallet"]=@107;afterWitness[@"roster"]=rows;
  TutorialClient *client=[TutorialClient new];client.owner=@{@"player_id":owner};client.root=root;client.profile=after;
  NSMutableDictionary *receipt=[@{@"version":@1,@"build":@555,@"scope":@"reconstructed-free-tutorial-scout",@"revision":@"approximate-seven-v1",@"player_id":owner,
    @"claim_id":@"22222222-2222-4222-8222-222222222222",@"cost":@0,@"diamonds":@100,@"master_id":@35001,@"backend_owned_id":@900,@"starter_backend_id":@700,@"starter_level":@3,@"replayed":@NO}mutableCopy];
  if([scenario isEqual:@"bad-cost"])receipt[@"cost"]=@25;client.receipt=receipt;
  client.losePost=[scenario isEqual:@"post-loss"];client.loseProfile=[scenario isEqual:@"profile-loss"];client.loseAck=[scenario isEqual:@"ack-loss"];client.duplicateReply=[scenario isEqual:@"duplicate-reply"];client.deferAck=[scenario isEqual:@"deferred-ack"];
  __block NSDictionary *native=beforeWitness,*result=nil;__block NSError *failure=nil;__block unsigned applications=0,checkpoints=0,completions=0;
  __block BOOL failCallback=[scenario isEqual:@"callback-loss"],failCheckpoint=[scenario isEqual:@"checkpoint-loss"];
  SAOReadScoutWitness read=^NSDictionary *{return native;};
  SAOApplyScoutReceipt apply=^BOOL(NSDictionary *t,NSDictionary *p,NSArray *m){
   require([NSFileManager.defaultManager fileExistsAtPath:[root URLByAppendingPathComponent:@"tutorial-scout-native-application-v1.json"].path]);
   require([p isEqual:after]&&[m isEqual:afterMap]&&[t[@"selection"]isEqual:saomd::tutorialScoutSelection(owner)]);++applications;
   if([scenario isEqual:@"partial"]){NSMutableDictionary *partial=[beforeWitness mutableCopy];partial[@"wallet"]=@107;native=partial;return NO;}
   native=afterWitness;if(failCallback){failCallback=NO;return NO;}return YES;
  };
  BOOL(^checkpoint)(NSDictionary *)=^BOOL(NSDictionary *p){require([p isEqual:after]&&[native isEqual:afterWitness]);++checkpoints;if(failCheckpoint){failCheckpoint=NO;return NO;}return YES;};
  SAOReply done=^(NSDictionary *r,NSError *e){++completions;result=r;failure=e;client.completionBeforeAck=r&&!e;};
  SAOTutorialScoutCoordinator *coordinator=[[SAOTutorialScoutCoordinator alloc]initWithDirectory:root];
  [coordinator startWithClient:client ledger:ledger before:before nativeBefore:mapping formationDigest:formation current:^BOOL{return YES;}readWitness:read apply:apply checkpoint:checkpoint completion:done];
  require(completions==1);
  if(old){require(failure&&client.posts==0&&applications==0);}
  else if([scenario isEqual:@"bad-cost"]){require(failure&&applications==0&&checkpoints==0);}
  else if([scenario isEqual:@"partial"]){
   require(failure&&applications==1&&checkpoints==0);coordinator=[[SAOTutorialScoutCoordinator alloc]initWithDirectory:root];
   [coordinator startWithClient:client ledger:ledger before:nil nativeBefore:nil formationDigest:formation current:^BOOL{return YES;}readWitness:read apply:apply checkpoint:checkpoint completion:done];
   require(failure&&applications==1&&client.posts==1);
  }else{
   if(failure){require(!result);coordinator=[[SAOTutorialScoutCoordinator alloc]initWithDirectory:root];
    [coordinator startWithClient:client ledger:ledger before:nil nativeBefore:nil formationDigest:formation current:^BOOL{return YES;}readWitness:read apply:apply checkpoint:checkpoint completion:done];}
   require(!failure&&[result[@"delivered"]isEqual:@YES]&&applications==1&&client.grants==1);
   require([result[@"ui_resume_required"]isEqual:@([scenario isEqual:@"callback-loss"]||[scenario isEqual:@"checkpoint-loss"])]);
   unsigned posts=client.posts,callbacks=applications,saves=checkpoints;
   coordinator=[[SAOTutorialScoutCoordinator alloc]initWithDirectory:root];
   [coordinator startWithClient:client ledger:ledger before:nil nativeBefore:nil formationDigest:formation current:^BOOL{return YES;}readWitness:read apply:apply checkpoint:checkpoint completion:done];
   require(!failure&&client.posts==posts&&applications==callbacks&&checkpoints==saves&&[result[@"ui_resume_required"]isEqual:@YES]);
   NSError *error=nil;SAOScoutJournal *journal=[[SAOScoutJournal alloc]initForTutorialWithDirectory:root];
   NSDictionary *saved=[journal snapshotForOwner:owner error:&error];require(saved&&!error&&[saved[@"phase"]isEqual:@"DELIVERED"]&&[saved[@"native_witness"]isEqual:beforeWitness]);
   error=nil;require(![journal prepareTutorialBefore:before nativeRoster:mapping witness:beforeWitness formationDigest:formation error:&error]&&error);
   require([[[SAOScoutJournal alloc]initWithDirectory:root]snapshotForOwner:owner error:nil]==nil);
   error=nil;require(![[[SAOScoutJournal alloc]initWithDirectory:root]prepareSelection:saomd::tutorialScoutSelection(owner) before:before nativeRoster:mapping formationDigest:formation error:&error]&&error);
   error=nil;require(![journal snapshotForOwner:@"33333333-3333-4333-8333-333333333333" error:&error]&&error);
   require(![NSFileManager.defaultManager fileExistsAtPath:[root URLByAppendingPathComponent:@"scout-native-application-v1.json"].path]);
   require([saved[@"before"][@"party"]isEqual:after[@"party"]]&&[saved[@"before"][@"formation_revision"]isEqual:@2]);
  }
  require([root.lastPathComponent hasPrefix:@"saomd-tutorial-recovery-"]);[NSFileManager.defaultManager removeItemAtURL:root error:nil];
 }
 std::printf("PASS: %u beginner Scout durable request, receipt, native callback, checkpoint, restart and account-isolation assertions; synthetic only.\n",checks);
}return 0;}
