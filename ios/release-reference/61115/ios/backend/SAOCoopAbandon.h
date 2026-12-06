#import "SAOCoopContract.h"
// Compensation for a validated directory reservation/publication whose native
// controller could not accept the reply. Reuse its exact session and room;
// never derive them from a newer scene or send with a different account.
static inline NSDictionary *SAOCoopAbandonRequest(NSDictionary *request,NSDictionary *reply,
    NSDictionary *identity,NSDictionary *capturedOwner,NSDictionary *currentOwner){
  if(!capturedOwner||![capturedOwner isEqual:currentOwner]||
     !SAOValidMultiplayerIdentity(identity,capturedOwner)||!SAOValidCoopReply(reply,request))return nil;
  NSString *action=request[@"action"];
  if(![@[@"publish",@"join"]containsObject:action])return nil;
  if([action isEqual:@"publish"]&&![reply[@"party"][@"host_user_id"]isEqual:identity[@"native_user_id"]])return nil;
  return @{@"protocol":@1,@"client_build":@555,@"action":[action isEqual:@"publish"]?@"close":@"leave",
    @"session_id":request[@"session_id"],@"room_number":request[@"room_number"]};
}
