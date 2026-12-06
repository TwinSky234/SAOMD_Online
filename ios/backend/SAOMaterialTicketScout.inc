static BOOL validMaterialTicketSelection(NSDictionary *selection){
  if(![selection isKindOfClass:NSDictionary.class]||selection.count!=3)return NO;
  for(NSString *field in @[@"banner_id",@"revision",@"expected_items"]){
    id value=selection[field];
    if(![value isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)value)==CFBooleanGetTypeID()||
       [value doubleValue]!=[value longLongValue]||[value longLongValue]>INT32_MAX||
       [value longLongValue]<([field isEqual:@"expected_items"]?0:1))return NO;
  }
  return YES;
}

- (void)redeemMaterialTicket:(NSDictionary *)selection event:(uint32_t)event completion:(SAOReply)completion {
  NSString *build=scoutBuild();
  if(build.integerValue<61105||!validScoutEventNumber(@(event))||(selection&&!validMaterialTicketSelection(selection))){
    [self finish:completion reply:nil error:failure(117)];return;
  }
  dispatch_async(_queue,^{
    NSError *error=nil;
    NSDictionary *owner=[self->_vault load:&error];
    if(error||!validOwner(owner)){[self finish:completion reply:nil error:error?:failure(115)];return;}
    NSString *slot=[NSString stringWithFormat:@"/saomd-medal-scout/material-draw/%@/%u",owner[@"player_id"],event];
    if([self->_activeMutations containsObject:slot]){[self finish:completion reply:nil error:failure(119)];return;}
    NSURL *file=[self journalForPath:slot];
    NSDictionary *intent=nil;
    if([NSFileManager.defaultManager fileExistsAtPath:file.path]){
      NSData *data=[NSData dataWithContentsOfURL:file options:0 error:&error];
      id saved=data.length>=2&&data.length<=8192?[NSJSONSerialization JSONObjectWithData:data options:0 error:&error]:nil;
      if(error||![saved isKindOfClass:NSDictionary.class]||![saved[@"owner"]isEqual:owner[@"player_id"]]||
         ![saved[@"event"]isEqual:@(event)]||![saved[@"version"]isEqual:@1]||
         !matches(saved[@"key"],@"^material_scout_[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$")||
         !validMaterialTicketSelection(saved[@"selection"])){
        [self finish:completion reply:nil error:error?:failure(120)];return;
      }
      intent=saved;
    }else if(selection){
      NSString *key=[@"material_scout_" stringByAppendingString:NSUUID.UUID.UUIDString.lowercaseString];
      intent=@{@"owner":owner[@"player_id"],@"event":@(event),@"selection":selection,@"key":key,@"version":@1};
      if(![self persistJournal:intent at:file error:&error]){[self finish:completion reply:nil error:error?:failure(121)];return;}
    }else{
      [self finish:completion reply:@{@"pending":@NO} error:nil];return;
    }
    NSDictionary *saved=intent[@"selection"];
    NSMutableDictionary *request=[saved mutableCopy];request[@"request_key"]=intent[@"key"];
    NSString *path=[NSString stringWithFormat:@"/saomd-medal-scout/material-draw?build=%@&event_id=%u",build,event];
    [self->_activeMutations addObject:slot];
    [self sendPath:path method:@"POST" body:request credential:owner[@"credential"] completion:^(NSDictionary *receipt,NSError *requestError){
      [self->_activeMutations removeObject:slot];
      BOOL scoped=!requestError&&[self scoutOwnerStillCurrent:owner]&&
        [receipt[@"scope"]isEqual:@"registered-material-ticket-scout"]&&[receipt[@"player_id"]isEqual:owner[@"player_id"]]&&
        [receipt[@"event_id"]isEqual:@(event)]&&[receipt[@"request_key"]isEqual:intent[@"key"]];
      BOOL declined=scoped&&[receipt[@"declined"]isEqual:@YES]&&[receipt[@"error"]isKindOfClass:NSString.class];
      NSDictionary *reward=[receipt[@"result"]isKindOfClass:NSDictionary.class]?receipt[@"result"]:nil;
      id after=receipt[@"items_after"],cost=receipt[@"cost"],name=reward[@"name"];
      BOOL committed=scoped&&[receipt[@"draw_id"]isKindOfClass:NSString.class]&&
        [receipt[@"banner_id"]isEqual:saved[@"banner_id"]]&&[receipt[@"revision"]isEqual:saved[@"revision"]]&&
        [receipt[@"items_before"]isEqual:saved[@"expected_items"]]&&[after isKindOfClass:NSNumber.class]&&[cost isKindOfClass:NSNumber.class]&&
        [after longLongValue]>=0&&[cost longLongValue]>0&&[cost longLongValue]<=1000&&
        [after longLongValue]+[cost longLongValue]==[saved[@"expected_items"]longLongValue]&&
        [@[@1,@2,@4]containsObject:reward[@"reward_type"]?:NSNull.null]&&[reward[@"gift_id"]isKindOfClass:NSNumber.class]&&
        [reward[@"amount"]isKindOfClass:NSNumber.class]&&[reward[@"amount"]longLongValue]>0&&
        [name isKindOfClass:NSString.class]&&[name length]>0&&[name length]<=180;
      if(!declined&&!committed){[self finish:completion reply:nil error:requestError?:failure(122)];return;}
      // The server already saved the Gift Box reward. Local cleanup only retires the request key.
      [NSFileManager.defaultManager removeItemAtURL:file error:nil];
      [self finish:completion reply:receipt error:nil];
    }];
  });
}
