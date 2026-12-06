#import "TutorialScoutCoordinator.h"
#include "ScoutDrawData.hpp"
#include "TutorialScoutContract.hpp"
namespace {
bool tutorialOperationBusy=false;
NSError *tutorialPending(){return [NSError errorWithDomain:@"org.saomd.tutorial-scout" code:1 userInfo:@{NSLocalizedDescriptionKey:@"Beginner Scout delivery pending; saved claim preserved"}];}
NSDictionary *nativeTransaction(NSDictionary *transaction){
  NSMutableDictionary *r=[transaction mutableCopy];r[@"phase"]=@"RECEIPT";
  for(NSString *key in @[@"transport_key",@"native_witness",@"after",@"native_after"])[r removeObjectForKey:key];return r;
}
}
@interface SAOTutorialScoutCoordinator ()
- (void)deliver:(NSDictionary *)state client:(SAOBackendClient *)client live:(BOOL(^)(void))live
    read:(SAOReadScoutWitness)read apply:(SAOApplyScoutReceipt)apply checkpoint:(BOOL(^)(NSDictionary *))checkpoint completion:(SAOReply)completion;
@end
@implementation SAOTutorialScoutCoordinator {SAOScoutJournal *_transport;SAOScoutNativeJournal *_native;}
- (instancetype)initWithDirectory:(NSURL *)directory {
  if((self=[super init])){_transport=[[SAOScoutJournal alloc]initForTutorialWithDirectory:directory];_native=[[SAOScoutNativeJournal alloc]initForTutorialWithDirectory:directory];if(!_transport||!_native)return nil;}return self;
}
- (void)acknowledge:(NSDictionary *)state client:(SAOBackendClient *)client live:(BOOL(^)(void))live requiresUIResume:(BOOL)resume completion:(SAOReply)completion {
  if(!live()){completion(nil,tutorialPending());return;}
  // Native checkpoint + DELIVERED are already durable. Present the original
  // result now, before optional transport cleanup; a slow/lost cleanup reply
  // must not leave the recovered result behind Now Connecting for25seconds.
  completion(@{@"native_ready":@YES,@"delivered":@YES,@"claim_id":state[@"receipt"][@"claim_id"],
    @"acknowledged":@NO,@"cleanup_pending":@YES,@"ui_resume_required":@(resume)},nil);
  [client acknowledgePath:@"/saomd-tutorial-scout/claim" requestKey:state[@"transport_key"] completion:^(NSDictionary *,NSError *){
    // Cleanup is idempotent and retried from the saved DELIVERED journal.
    // It never replays the native grant or calls the UI completion twice.
  }];
}
- (void)startWithClient:(SAOBackendClient *)client ledger:(SAOStartupLedger *)ledger before:(NSDictionary *)before nativeBefore:(NSArray *)native
    formationDigest:(NSString *)formation current:(BOOL(^)(void))current readWitness:(SAOReadScoutWitness)read
    apply:(SAOApplyScoutReceipt)apply checkpoint:(BOOL(^)(NSDictionary *))checkpoint completion:(SAOReply)completion {
  if(!NSThread.isMainThread||tutorialOperationBusy||!client||!ledger||!current||!read||!apply||!checkpoint||!completion){if(completion)completion(nil,tutorialPending());return;}
  NSDictionary *owner=[[client existingPublicOwner:nil]copy];NSString *player=owner[@"player_id"];
  NSDictionary *enrollment=[ledger snapshotForOwner:player];NSString *token=enrollment[@"enrollment"];
  if(!player||!token||![enrollment[@"original_flow_revision"]isEqual:@1]||![enrollment[@"original_registration"][@"player_id"]isEqual:player]){completion(nil,tutorialPending());return;}
  BOOL(^live)(void)=^BOOL{
    NSDictionary *s=[ledger snapshotForOwner:player];return NSThread.isMainThread&&current()&&[[client existingPublicOwner:nil]isEqual:owner]&&
      [s[@"enrollment"]isEqual:token]&&[s[@"original_flow_revision"]isEqual:@1]&&[s[@"original_registration"][@"player_id"]isEqual:player]&&
      [@[@"ACCOUNT_BOUND",@"COMPLETE"]containsObject:s[@"phase"]];
  };
  if(!live()){completion(nil,tutorialPending());return;}
  NSError *error=nil;NSDictionary *state=[_transport snapshotForOwner:player error:&error];
  if(error){completion(nil,error);return;}
  if(!state){
    if(![enrollment[@"phase"]isEqual:@"ACCOUNT_BOUND"]||![before isKindOfClass:NSDictionary.class]||![before[@"player"]isKindOfClass:NSDictionary.class]||![before[@"player"][@"id"]isEqual:player]){completion(nil,tutorialPending());return;}
    state=[_transport prepareTutorialBefore:before nativeRoster:native witness:read() formationDigest:formation error:&error];
    if(!state){completion(nil,error?:tutorialPending());return;}
  }
  if(![state[@"formation_digest"]isEqual:formation]){completion(nil,tutorialPending());return;}
  tutorialOperationBusy=true;__block BOOL finished=NO;
  SAOReply finish=^(NSDictionary *reply,NSError *failure){if(finished)return;finished=YES;tutorialOperationBusy=false;completion(reply,failure);};
  if([state[@"phase"]isEqual:@"DELIVERED"]){[self acknowledge:state client:client live:live requiresUIResume:YES completion:finish];return;}
  if(![state[@"phase"]isEqual:@"REQUESTED"]){[self deliver:state client:client live:live read:read apply:apply checkpoint:checkpoint completion:finish];return;}
  NSString *key=state[@"request_key"];
  __block BOOL receivedPost=NO;
  [client mutatePath:@"/saomd-tutorial-scout/claim" body:@{@"protocol":@1,@"build":@555,@"revision":@"approximate-seven-v1"}
    expectedScope:@"reconstructed-free-tutorial-scout" completion:^(NSDictionary *reply,NSError *failure){
      if(finished||receivedPost)return;receivedPost=YES;
      if(failure||!live()){finish(nil,failure?:tutorialPending());return;}
      NSMutableDictionary *receipt=[reply mutableCopy];NSString *transportKey=receipt[@"ios_request_key"];
      [receipt removeObjectForKey:@"ios_request_key"];[receipt removeObjectForKey:@"ios_authoritative_diamonds"];
      NSError *saveError=nil;
      if(![self->_transport recordTutorialReceipt:receipt transportKey:transportKey owner:player requestKey:key error:&saveError]){finish(nil,saveError?:tutorialPending());return;}
      NSDictionary *saved=[self->_transport snapshotForOwner:player error:&saveError];
      if(!saved){finish(nil,saveError?:tutorialPending());return;}
      [self deliver:saved client:client live:live read:read apply:apply checkpoint:checkpoint completion:finish];
    }];
}
- (void)deliver:(NSDictionary *)state client:(SAOBackendClient *)client live:(BOOL(^)(void))live read:(SAOReadScoutWitness)read
    apply:(SAOApplyScoutReceipt)apply checkpoint:(BOOL(^)(NSDictionary *))checkpoint completion:(SAOReply)completion {
  if(!live()){completion(nil,tutorialPending());return;}
  // Once native hydration is checkpointed, use the exact saved after-state.
  // Refreshing it could silently rewrite the target of an interrupted callback.
  __block BOOL receivedProfile=NO;
  void (^consume)(NSDictionary *,NSError *)=^(NSDictionary *profile,NSError *error){
    if(receivedProfile)return;receivedProfile=YES;
    if(error||!live()){completion(nil,error?:tutorialPending());return;}
    try{
      NSArray *mapping=state[@"native_after"]?:SAOScoutNativeMapping(state[@"native_before"],profile);
      NSDictionary *source=nativeTransaction(state);NSError *failure=nil;
      if(![self->_native prepareTransaction:source profile:profile nativeMapping:mapping observed:state[@"native_witness"] error:&failure]){completion(nil,failure?:tutorialPending());return;}
      SAOScoutNativeCoordinator *delivery=[[SAOScoutNativeCoordinator alloc]initWithJournal:self->_native];
      NSDictionary *result=[delivery applySavedTransaction:source profile:profile mapping:mapping readWitness:^NSDictionary *{return live()?read():nil;} apply:^BOOL(NSDictionary *t,NSDictionary *p,NSArray *m){return live()&&apply(t,p,m);} error:&failure];
      if(!result||!live()||!checkpoint(profile)||!live()){completion(nil,failure?:tutorialPending());return;}
      NSString *owner=state[@"owner"],*key=state[@"request_key"];
      if(![[self->_native decisionForOwner:owner requestKey:key observed:read() error:&failure]isEqual:@"confirm"]||
        ![self->_transport recordHydratedProfile:profile nativeRoster:mapping formationDigest:state[@"formation_digest"] owner:owner requestKey:key error:&failure]||
        ![self->_transport acknowledgeNativeReceipt:state[@"receipt"][@"claim_id"] nativeRoster:mapping formationDigest:state[@"formation_digest"] owner:owner requestKey:key error:&failure]){completion(nil,failure?:tutorialPending());return;}
      NSDictionary *saved=[self->_transport snapshotForOwner:owner error:&failure];if(!saved){completion(nil,failure?:tutorialPending());return;}
      [self acknowledge:saved client:client live:live requiresUIResume:[result[@"recovered_without_callback"]boolValue] completion:completion];
    }catch(...){completion(nil,tutorialPending());}
  };
  if(state[@"after"])consume(state[@"after"],nil);
  else [client readPath:@"/saomd-api/v1/owned-profile" completion:consume];
}
@end
