#import "ScoutNativeCoordinator.h"
#include <stdexcept>
namespace {
bool busy=false; // Original callbacks and witnesses are main/render-thread only.
struct MainOperation {MainOperation(){if(busy)throw std::runtime_error("Scout callback reentered");busy=true;}~MainOperation(){busy=false;}};
NSError *pending(){return [NSError errorWithDomain:@"org.saomd.scout-native-coordinator" code:1 userInfo:@{NSLocalizedDescriptionKey:@"Scout native delivery pending; account and formation preserved"}];}
NSDictionary *receiptTransaction(NSDictionary *transaction){
  if(![transaction isKindOfClass:NSDictionary.class]||![@[@"RECEIPT",@"HYDRATED"] containsObject:transaction[@"phase"]])return nil;
  NSMutableDictionary *normalized=[transaction mutableCopy];normalized[@"phase"]=@"RECEIPT";
  [normalized removeObjectForKey:@"after"];[normalized removeObjectForKey:@"native_after"];return normalized;
}
}
@implementation SAOScoutNativeCoordinator {SAOScoutNativeJournal *_journal;}
- (instancetype)initWithJournal:(SAOScoutNativeJournal *)journal {if((self=[super init])){if(!journal)return nil;_journal=journal;}return self;}
- (NSDictionary *)applySavedTransaction:(NSDictionary *)transaction profile:(NSDictionary *)profile mapping:(NSArray *)mapping readWitness:(SAOReadScoutWitness)read apply:(SAOApplyScoutReceipt)apply error:(NSError **)error {
  if(!NSThread.isMainThread||!read||!apply){if(error)*error=pending();return nil;}
  try{MainOperation active;
    NSDictionary *source=receiptTransaction(transaction),*observed=read();if(!source||!observed){if(error)*error=pending();return nil;}
    NSDictionary *intent=[_journal prepareTransaction:source profile:profile nativeMapping:mapping observed:observed error:error];if(!intent)return nil;
    NSString *owner=intent[@"owner"],*key=intent[@"request_key"];
    NSString *decision=[_journal decisionForOwner:owner requestKey:key observed:observed error:error];if(!decision)return nil;
    BOOL invoked=[decision isEqual:@"apply"];
    // INTENT is on disk before original code can touch wallet/items/roster or
    // dispatch its result event. A failed/partial callback never clears it.
    if(invoked&&!apply(source,profile,mapping)){if(error)*error=pending();return nil;}
    NSDictionary *after=read();if(!after||![_journal confirmForOwner:owner requestKey:key observed:after error:error]){if(error&&!*error)*error=pending();return nil;}
    return @{@"native_ready":@YES,@"native_callback_invoked":@(invoked),@"recovered_without_callback":@(!invoked),
      @"request_key":key,@"draw_id":source[@"receipt"][@"draw_id"]?:source[@"receipt"][@"claim_id"],@"owner":owner,@"formation_digest":intent[@"expected"][@"formation_digest"]};
  }catch(...){if(error)*error=pending();return nil;}
}
- (void)finishWithClient:(SAOBackendClient *)client mapping:(NSArray *)mapping readWitness:(SAOReadScoutWitness)read apply:(SAOApplyScoutReceipt)apply completion:(SAOReply)completion {
  if(!NSThread.isMainThread||!client||!read||!apply||!completion||![mapping isKindOfClass:NSArray.class]||![NSJSONSerialization isValidJSONObject:mapping]){if(completion)completion(nil,pending());return;}
  NSData *data=[NSJSONSerialization dataWithJSONObject:mapping options:0 error:nil];
  if(!data||data.length>1048576){completion(nil,pending());return;}
  NSArray *frozen=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
  [self finishWithClient:client mappingForTransaction:^NSArray *(NSDictionary *transaction,NSDictionary *profile){return frozen;}
    readWitness:read apply:apply completion:completion];
}
- (void)finishWithClient:(SAOBackendClient *)client mappingForTransaction:(SAOScoutMapping)mapping readWitness:(SAOReadScoutWitness)read apply:(SAOApplyScoutReceipt)apply completion:(SAOReply)completion {
  if(!NSThread.isMainThread||!client||!mapping||!read||!apply||!completion){if(completion)completion(nil,pending());return;}
  [client recoverScoutWithCompletion:^(NSDictionary *reply,NSError *error){
    if(error){completion(nil,error);return;}
    if([reply[@"pending"] isEqual:@NO]||[reply[@"delivered"] isEqual:@YES]){completion(reply,nil);return;}
    NSDictionary *transaction=reply[@"transaction"],*profile=reply[@"current_profile"];
    NSArray *frozen=nil;
    try{
      NSArray *proposed=mapping(transaction,profile);
      if(![proposed isKindOfClass:NSArray.class]||![NSJSONSerialization isValidJSONObject:proposed])throw std::invalid_argument("Scout mapping unavailable");
      NSData *bytes=[NSJSONSerialization dataWithJSONObject:proposed options:0 error:nil];
      if(!bytes||bytes.length>1048576)throw std::invalid_argument("Scout mapping bounds");
      frozen=[NSJSONSerialization JSONObjectWithData:bytes options:0 error:nil];
    }catch(...){completion(nil,pending());return;}
    NSError *nativeError=nil;NSDictionary *result=[self applySavedTransaction:transaction profile:profile mapping:frozen readWitness:read apply:apply error:&nativeError];
    if(!result){completion(nil,nativeError?:pending());return;}
    if(self.profileReady&&!self.profileReady(profile)){completion(nil,pending());return;}
    [client recordScoutNativeProfile:profile nativeRoster:frozen formationDigest:result[@"formation_digest"] requestKey:result[@"request_key"] completion:^(NSDictionary *recorded,NSError *saveError){
      if(saveError){completion(nil,saveError);return;}
      NSError *witnessError=nil;NSDictionary *current=read();
      if(!current||![[self->_journal decisionForOwner:result[@"owner"] requestKey:result[@"request_key"] observed:current error:&witnessError] isEqual:@"confirm"]){completion(nil,witnessError?:pending());return;}
      [client acknowledgeScoutDraw:result[@"draw_id"] nativeRoster:frozen formationDigest:result[@"formation_digest"] requestKey:result[@"request_key"] completion:^(NSDictionary *ack,NSError *ackError){
        if(ackError){completion(nil,ackError);return;}
        NSMutableDictionary *finished=[result mutableCopy];finished[@"acknowledged"]=@YES;
        // A recovered result does not replay the reward consumer just to show
        // an animation. Its original UI continuation still needs scene wiring.
        finished[@"ui_resume_required"]=result[@"recovered_without_callback"];completion(finished,nil);
      }];
    }];
  }];
}
@end
