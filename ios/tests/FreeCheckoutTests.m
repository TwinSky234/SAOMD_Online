#import "../backend/SAOBackendClient.h"
#include <stdio.h>
@interface CheckoutVault:NSObject<SAOAccountVault>
@property(atomic,copy) NSDictionary *record;
@end
@implementation CheckoutVault
- (NSDictionary *)load:(NSError **)error{return self.record;}
- (BOOL)store:(NSDictionary *)record error:(NSError **)error{abort();}
@end
static unsigned checks;static void require(BOOL ok){if(!ok)abort();++checks;}
static void waitFor(BOOL(^done)(void)){NSDate *end=[NSDate dateWithTimeIntervalSinceNow:4];while(!done()&&end.timeIntervalSinceNow>0)[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.005]];require(done());}
int main(){@autoreleasepool{
 NSDictionary *owner=@{@"credential":@"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",@"player_id":@"11111111-1111-4111-8111-111111111111",@"player_code":@"SAO-AAAAAAAAAAAAAAAAAAAA"};
 NSString *session=@"cs_live_1234567890abcdefgh";
 for(NSString *scenario in @[@"success",@"network-retry",@"owner-switch",@"foreign-url",@"changed-price",@"cross-owner",@"fractional-wallet",
                             @"exhausted-start",@"exhausted-status",@"exhausted-wrong-product"]){
  CheckoutVault *vault=[CheckoutVault new];vault.record=owner;
  NSURL *root=[[NSURL fileURLWithPath:NSTemporaryDirectory()]URLByAppendingPathComponent:[@"saomd-checkout-" stringByAppendingString:NSUUID.UUID.UUIDString]];
  __block unsigned requests=0;__block NSDictionary *selection=nil;__block BOOL retryFailed=NO;
  SAOSend send=^(NSURLRequest *request,void(^done)(NSInteger,NSData *,NSError *)){
   ++requests;require([[request valueForHTTPHeaderField:@"Authorization"] isEqual:[@"Bearer " stringByAppendingString:owner[@"credential"]]]);
   NSDictionary *body=[NSJSONSerialization JSONObjectWithData:request.HTTPBody options:0 error:nil];NSMutableDictionary *reply;
   if([request.URL.path hasSuffix:@"/start"]){
    require(body.count==2&&[body[@"product_id"] isEqual:@"md-5"]);if(selection)require([selection isEqual:body]);else selection=body;
    if([scenario isEqual:@"network-retry"]&&!retryFailed){retryFailed=YES;done(503,[NSData data],nil);return;}
    reply=[@{@"scope":@"registered-live-zero-checkout",@"player_id":owner[@"player_id"],@"product_id":@"md-5",@"session_id":session,@"checkout_url":@"https://checkout.stripe.com/c/pay/example",@"amount":@0,@"currency":@"sgd"}mutableCopy];
    if([scenario isEqual:@"owner-switch"]){NSMutableDictionary *other=[owner mutableCopy];other[@"credential"]=@"BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB";vault.record=other;}
    if([scenario isEqual:@"foreign-url"])reply[@"checkout_url"]=@"https://example.com/c/pay/example";
    if([scenario isEqual:@"changed-price"])reply[@"amount"]=@1;
    if([scenario isEqual:@"cross-owner"])reply[@"player_id"]=@"22222222-2222-4222-8222-222222222222";
    if([scenario isEqual:@"exhausted-start"])reply=[@{@"scope":@"registered-live-zero-checkout-status",
     @"player_id":owner[@"player_id"],@"product_id":@"md-5",@"status":@"exhausted",@"credited":@NO}mutableCopy];
   }else{
    require([request.URL.path hasSuffix:@"/status"]&&body.count==1&&[body[@"session_id"] isEqual:session]);
    reply=[@{@"scope":@"registered-live-zero-diamond-claim",@"player_id":owner[@"player_id"],@"product_id":@"md-5",@"diamonds":@5,@"credited":@5,@"receipt_id":@"33333333-3333-4333-8333-333333333333",@"replayed":@YES}mutableCopy];
    if([scenario isEqual:@"fractional-wallet"])reply[@"diamonds"]=@5.5;
    if([scenario hasPrefix:@"exhausted-"])reply=[@{@"scope":@"registered-live-zero-checkout-status",
     @"player_id":owner[@"player_id"],@"product_id":[scenario isEqual:@"exhausted-status"]?@"md-5":@"md-25",
     @"status":@"exhausted",@"credited":@NO}mutableCopy];
   }
   NSData *bytes=[NSJSONSerialization dataWithJSONObject:reply options:0 error:nil];done(200,bytes,nil);done(200,bytes,nil);
  };
  SAOBackendClient *client=[[SAOBackendClient alloc]initWithVault:vault sender:send journalDirectory:root];
  __block BOOL finished=NO;__block NSDictionary *result=nil;__block NSError *error=nil;__block unsigned callbacks=0;
  SAOReply completion=^(NSDictionary *value,NSError *failure){require(NSThread.isMainThread);++callbacks;result=value;error=failure;finished=YES;};
  [client startFreeDiamondCheckout:@"md-5" completion:completion];waitFor(^BOOL{return finished;});
  if([scenario isEqual:@"network-retry"]){
   require(error!=nil);[client close];client=[[SAOBackendClient alloc]initWithVault:vault sender:send journalDirectory:root];finished=NO;
   [client recoverFreeDiamondCheckoutWithCompletion:completion];waitFor(^BOOL{return finished;});
  }
  BOOL exhaustedBeforeSession=[scenario isEqual:@"exhausted-start"];
  BOOL exhaustedAfterSession=[scenario isEqual:@"exhausted-status"];
  BOOL success=[@[@"success",@"network-retry",@"fractional-wallet",@"exhausted-status",@"exhausted-wrong-product"] containsObject:scenario];
  if(exhaustedBeforeSession){
   require(!error&&[result[@"status"] isEqual:@"exhausted"]&&!result[@"ios_session_id"]);
   finished=NO;[client recoverFreeDiamondCheckoutWithCompletion:completion];waitFor(^BOOL{return finished;});
   require(!error&&[result[@"pending"] isEqual:@NO]&&requests==1);
  }else require(success?(!error&&[result[@"ios_session_id"] isEqual:session]):(error&&result==nil));
  if(success){
   unsigned before=requests;finished=NO;[client startFreeDiamondCheckout:@"md-25" completion:completion];waitFor(^BOOL{return finished;});require(error&&requests==before);
   [client close];client=[[SAOBackendClient alloc]initWithVault:vault sender:send journalDirectory:root];finished=NO;
   [client recoverFreeDiamondCheckoutWithCompletion:completion];waitFor(^BOOL{return finished;});
   BOOL valid=![scenario isEqual:@"fractional-wallet"]&&![scenario isEqual:@"exhausted-wrong-product"];
   if(exhaustedAfterSession)require(!error&&[result[@"status"] isEqual:@"exhausted"]&&[result[@"ios_session_id"] isEqual:session]);
   else require(valid?(!error&&[result[@"diamonds"] isEqual:@5]):(error&&result==nil));
   before=requests;finished=NO;[client acknowledgeFreeDiamondCheckout:session completion:completion];waitFor(^BOOL{return finished;});require(valid?!error:error!=nil);require(requests==before);
   if(valid){finished=NO;[client recoverFreeDiamondCheckoutWithCompletion:completion];waitFor(^BOOL{return finished;});require(!error&&[result[@"pending"] isEqual:@NO]&&requests==before);}
  }
  [client close];require([vault.record isEqual:owner]||[scenario isEqual:@"owner-switch"]);
  require([NSFileManager.defaultManager removeItemAtURL:root error:nil]);
 }
 printf("PASS: %u zero-checkout restart, idempotency, owner, redirect, amount and receipt assertions; no live HTTP/account writes.\n",checks);
}return 0;}
