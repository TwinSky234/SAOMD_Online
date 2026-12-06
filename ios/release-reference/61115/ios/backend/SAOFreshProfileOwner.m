#import "SAOFreshProfileOwner.h"
#import "SAOFreshEnrollment.h"
#import "SAOStartupCallbacks.h"
static NSError *invalid(void){return [NSError errorWithDomain:@"org.saomd.fresh-profile-owner" code:1 userInfo:nil];}
void SAOEnsureFreshProfileOwner(SAOBackendClient *client,SAOStartupLedger *ledger,BOOL(^current)(void),SAOReply completion){
 if(!client||!ledger||!current||!completion||!NSThread.isMainThread){if(completion)completion(nil,invalid());return;}
 NSDictionary *state=[ledger freshRegistrationState];NSString *enrollment=[state[@"enrollment"]copy];
 if(!enrollment||![@[@"OBSERVED",@"CREDENTIAL_WRITTEN",@"ACCOUNT_BOUND"]containsObject:state[@"phase"]]||!current()){completion(nil,invalid());return;}
 NSDictionary *owner=[client existingPublicOwner:nil];
 if(owner&&[state[@"owner"]isEqual:owner[@"player_id"]]&&[state[@"original_registration"]isEqual:owner]){completion(owner,nil);return;}
 [client registerFreshPlayerWithLedger:ledger completion:^(NSDictionary *registered,NSError *error){
  BOOL live=NSThread.isMainThread&&current()&&[[ledger freshRegistrationState][@"enrollment"]isEqual:enrollment];
  NSDictionary *bound=[client existingPublicOwner:nil];
  if(error||!live||!bound||![registered[@"player_id"]isEqual:bound[@"player_id"]]||![registered[@"player_code"]isEqual:bound[@"player_code"]]||
     ![ledger recordOriginalRegistration:registered owner:bound[@"player_id"] error:&error]){completion(nil,error?:invalid());return;}
  completion(bound,nil);
 }];
}
