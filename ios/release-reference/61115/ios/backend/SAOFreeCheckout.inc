// Included inside SAOBackendClient's implementation to reuse its bounded,
// redirect-free sender, serial queue and protected request journal.
- (void)startFreeDiamondCheckout:(NSString *)product completion:(SAOReply)completion {
  if(!freeCheckoutPackAmount(product)){
    [self finish:completion reply:nil error:failure(150)];return;
  }
  [self freeCheckout:product acknowledge:nil completion:completion];
}
- (void)recoverFreeDiamondCheckoutWithCompletion:(SAOReply)completion {
  [self freeCheckout:nil acknowledge:nil completion:completion];
}
- (void)acknowledgeFreeDiamondCheckout:(NSString *)session completion:(SAOReply)completion {
  if(!matches(session,@"cs_live_[A-Za-z0-9]{10,200}")){[self finish:completion reply:nil error:failure(150)];return;}
  [self freeCheckout:nil acknowledge:session completion:completion];
}
- (void)freeCheckout:(NSString *)product acknowledge:(NSString *)ack completion:(SAOReply)completion {
  product=[product copy];ack=[ack copy];
  dispatch_async(_queue,^{
    NSString *path=@"/saomd-stripe-shop/start";NSError *error=nil;
    NSDictionary *owner=[self->_vault load:&error];
    BOOL closed;@synchronized(self){closed=self->_coopClosed;}
    if(closed||error||!validOwner(owner)||[self->_activeMutations containsObject:path]){
      [self finish:completion reply:nil error:error?:failure(151)];return;
    }
    NSURL *file=[self journalForPath:path];NSMutableDictionary *record=nil;
    if([NSFileManager.defaultManager fileExistsAtPath:file.path]){
      NSData *data=[NSData dataWithContentsOfURL:file options:0 error:&error];
      id value=data.length>=2&&data.length<=8192?[NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingMutableContainers error:&error]:nil;
      if(error||![value isKindOfClass:NSMutableDictionary.class]||![value[@"schema"] isEqual:@1]||
         ![value[@"player_id"] isEqual:owner[@"player_id"]]||
         !matches(value[@"request_key"],@"[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}")||
         !freeCheckoutPackAmount(value[@"product_id"])||
         (value[@"session_id"]&&!matches(value[@"session_id"],@"cs_live_[A-Za-z0-9]{10,200}"))){
        [self finish:completion reply:nil error:failure(152)];return;
      }
      record=value;
    }
    if(ack){
      BOOL ok=[record[@"session_id"] isEqual:ack]&&[@[@"complete",@"expired",@"exhausted"] containsObject:record[@"terminal"]];
      if(ok)ok=[NSFileManager.defaultManager removeItemAtURL:file error:&error];
      [self finishCoop:completion owner:owner reply:ok?@{@"acknowledged":@YES}:nil error:ok?nil:(error?:failure(153))];return;
    }
    if(record&&product&&![record[@"product_id"] isEqual:product]){[self finish:completion reply:nil error:failure(154)];return;}
    if(!record){
      if(!product){[self finish:completion reply:@{@"pending":@NO} error:nil];return;}
      record=[@{@"schema":@1,@"player_id":owner[@"player_id"],@"product_id":product,@"request_key":NSUUID.UUID.UUIDString.lowercaseString} mutableCopy];
      if(![self persistJournal:record at:file error:&error]){[self finish:completion reply:nil error:error?:failure(155)];return;}
    }
    BOOL status=record[@"session_id"]!=nil;
    NSDictionary *body=status?@{@"session_id":record[@"session_id"]}:@{@"product_id":record[@"product_id"],@"request_key":record[@"request_key"]};
    [self->_activeMutations addObject:path];
    __block BOOL completed=NO;
    [self sendPath:status?@"/saomd-stripe-shop/status":path method:@"POST" body:body credential:owner[@"credential"] completion:^(NSDictionary *reply,NSError *requestError){
      if(completed)return;completed=YES;
      [self->_activeMutations removeObject:path];
      if(requestError||![self scoutOwnerStillCurrent:owner]||![reply[@"player_id"] isEqual:owner[@"player_id"]]){
        [self finishCoop:completion owner:owner reply:nil error:requestError?:failure(156)];return;
      }
      BOOL exhausted=[reply[@"scope"] isEqual:@"registered-live-zero-checkout-status"]&&
        [reply[@"status"] isEqual:@"exhausted"]&&[reply[@"credited"] isEqual:@NO]&&
        [reply[@"product_id"] isEqual:record[@"product_id"]];
      if(exhausted&&!status&&!reply[@"session_id"]){
        NSError *deleteError=nil;
        BOOL removed=[NSFileManager.defaultManager removeItemAtURL:file error:&deleteError];
        [self finishCoop:completion owner:owner reply:removed?reply:nil error:removed?nil:(deleteError?:failure(157))];
        return;
      }
      BOOL valid=NO;
      if(!status){
        NSURL *url=[reply[@"checkout_url"] isKindOfClass:NSString.class]?[NSURL URLWithString:reply[@"checkout_url"]]:nil;
        valid=[reply[@"scope"] isEqual:@"registered-live-zero-checkout"]&&[reply[@"product_id"] isEqual:record[@"product_id"]]&&
          [reply[@"amount"] isEqual:@0]&&[reply[@"currency"] isEqual:@"sgd"]&&matches(reply[@"session_id"],@"cs_live_[A-Za-z0-9]{10,200}")&&
          [url.scheme isEqual:@"https"]&&[url.host isEqual:@"checkout.stripe.com"]&&(!url.port||url.port.integerValue==443)&&!url.user&&!url.password&&[url.path hasPrefix:@"/c/pay/"];
        if(valid){record[@"session_id"]=reply[@"session_id"];record[@"checkout_url"]=url.absoluteString;}
      }else if([reply[@"scope"] isEqual:@"registered-live-zero-checkout-status"]){
        valid=exhausted||([@[@"open",@"expired"] containsObject:reply[@"status"]]&&[reply[@"credited"] isEqual:@NO]);
        if(exhausted||(valid&&[reply[@"status"] isEqual:@"expired"]))record[@"terminal"]=reply[@"status"];
      }else if([reply[@"scope"] isEqual:@"registered-live-zero-diamond-claim"]){
        NSNumber *wallet=reply[@"diamonds"],*credited=reply[@"credited"];
        NSInteger amount=freeCheckoutPackAmount(record[@"product_id"]);
        valid=[reply[@"product_id"] isEqual:record[@"product_id"]]&&[wallet isKindOfClass:NSNumber.class]&&
          CFGetTypeID((__bridge CFTypeRef)wallet)!=CFBooleanGetTypeID()&&wallet.doubleValue==wallet.longLongValue&&wallet.longLongValue>=0&&wallet.longLongValue<=INT32_MAX&&
          [credited isKindOfClass:NSNumber.class]&&credited.integerValue==amount&&credited.doubleValue==amount&&
          matches(reply[@"receipt_id"],@"[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}");
        if(valid)record[@"terminal"]=@"complete";
      }
      NSError *saveError=nil;
      if(!valid||![self persistJournal:record at:file error:&saveError]){[self finishCoop:completion owner:owner reply:nil error:saveError?:failure(157)];return;}
      NSMutableDictionary *result=[reply mutableCopy];result[@"ios_session_id"]=record[@"session_id"];
      if(record[@"checkout_url"])result[@"ios_checkout_url"]=record[@"checkout_url"];
      [self finishCoop:completion owner:owner reply:result error:nil];
    }];
  });
}
