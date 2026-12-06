- (void)submitStoryObjectives:(NSDictionary *)selection completion:(SAOReply)completion {
 NSError *copyError=nil;NSData *data=[NSJSONSerialization isValidJSONObject:selection]?[NSJSONSerialization dataWithJSONObject:selection options:0 error:&copyError]:nil;
 NSDictionary *frozen=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:&copyError]:nil;
 if(!SAOValidStoryObjectiveSelection(frozen)||copyError){[self finish:completion reply:nil error:copyError?:failure(173)];return;}
 dispatch_async(_queue,^{
  NSError *error=nil;NSDictionary *owner=[self->_vault load:&error];if(error||!validOwner(owner)){[self finish:completion reply:nil error:error?:failure(174)];return;}
  NSDictionary *request=@{@"version":@1,@"build":@(ContractBuild),@"operation":@"bonus",@"stage_id":frozen[@"stage_id"],@"slots":frozen[@"slots"]};
  __block BOOL completed=NO;
  [self sendPath:@"/saomd-missions/action" method:@"POST" body:request credential:owner[@"credential"] completion:^(NSDictionary *reply,NSError *requestError){
   if(completed)return;completed=YES;
   if(requestError||![self scoutOwnerStillCurrent:owner]||!SAOValidStoryObjectiveReply(reply,owner[@"player_id"])){[self finish:completion reply:nil error:requestError?:failure(175)];return;}
   [self finish:completion reply:reply error:nil];
  }];
 });
}
- (void)recoverStoryClearWithCompletion:(SAOReply)completion {
 dispatch_async(_queue,^{
  NSString *path=@"/saomd-api/v1/story/clear";NSError *error=nil;NSDictionary *owner=[self->_vault load:&error];
  if(error||!validOwner(owner)||[self->_activeMutations containsObject:path]){[self finish:completion reply:nil error:error?:failure(170)];return;}
  NSURL *file=[self journalForPath:path];
  if(![NSFileManager.defaultManager fileExistsAtPath:file.path]){[self finish:completion reply:@{@"pending":@NO} error:nil];return;}
  NSData *data=[NSData dataWithContentsOfURL:file options:0 error:&error];
  id record=data.length>=2&&data.length<=8192?[NSJSONSerialization JSONObjectWithData:data options:0 error:&error]:nil;
  if(error||![record isKindOfClass:NSDictionary.class]||![record[@"player_id"]isEqual:owner[@"player_id"]]||![record[@"path"]isEqual:path]||![record[@"schema"]isEqual:@1]||!SAOValidRequestKey(path,record[@"request_key"])||!SAOValidMutation(path,record[@"selection"])){
   [self finish:completion reply:nil error:error?:failure(171)];return;
  }
  NSDictionary *selection=record[@"selection"];
  [self mutatePath:path body:selection expectedScope:@"registered-main-story-progress" completion:^(NSDictionary *reply,NSError *failure){
   if(failure){completion(nil,failure);return;}
   if(![self scoutOwnerStillCurrent:owner]){completion(nil,[NSError errorWithDomain:@"org.saomd.backend" code:172 userInfo:nil]);return;}
   NSMutableDictionary *result=[reply mutableCopy];result[@"ios_selection"]=selection;completion(result,nil);
  }];
 });
}
