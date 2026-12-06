#import "../backend/SAOBackendClient.h"
#include <stdio.h>
@interface ObjectiveVault:NSObject<SAOAccountVault>
@property(atomic,copy) NSDictionary *record;
@end
@implementation ObjectiveVault
- (NSDictionary *)load:(NSError **)error{return self.record;}
- (BOOL)store:(NSDictionary *)record error:(NSError **)error{abort();}
@end
static unsigned checks;static void need(BOOL ok){if(!ok)abort();++checks;}
static void waitFor(BOOL(^done)(void)){NSDate *end=[NSDate dateWithTimeIntervalSinceNow:4];while(!done()&&end.timeIntervalSinceNow>0)[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.005]];need(done());}
int main(){@autoreleasepool{
 NSDictionary *owner=@{@"credential":@"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",@"player_id":@"11111111-1111-4111-8111-111111111111",@"player_code":@"SAO-AAAAAAAAAAAAAAAAAAAA"};
 NSDictionary *selection=@{@"stage_id":@100100101,@"slots":@[@1,@2]};
 for(NSString *scenario in @[@"success",@"retry",@"cross-owner",@"credential-change",@"operation",@"numeric-accepted",@"numeric-formation",@"boolean-build"]){
  ObjectiveVault *vault=[ObjectiveVault new];vault.record=owner;__block unsigned requests=0;
  SAOSend sender=^(NSURLRequest *request,void(^done)(NSInteger,NSData *,NSError *)){
   ++requests;need([request.URL.path hasSuffix:@"/saomd-missions/action"]);need([[request valueForHTTPHeaderField:@"Authorization"]isEqual:[@"Bearer "stringByAppendingString:owner[@"credential"]]]);
   NSDictionary *body=[NSJSONSerialization JSONObjectWithData:request.HTTPBody options:0 error:nil];
   need([body isEqual:@{@"version":@1,@"build":@555,@"operation":@"bonus",@"stage_id":@100100101,@"slots":@[@1,@2]}]);
   if([scenario isEqual:@"retry"]&&requests==1){done(503,[NSData data],nil);return;}
   NSMutableDictionary *reply=[@{@"scope":@"registered-mission-gift-reply",@"player_id":owner[@"player_id"],@"version":@1,@"build":@555,@"operation":@"bonus",@"accepted":@YES,@"formation_changes":@NO}mutableCopy];
   if([scenario isEqual:@"cross-owner"])reply[@"player_id"]=@"22222222-2222-4222-8222-222222222222";
   if([scenario isEqual:@"credential-change"]){NSMutableDictionary *next=[owner mutableCopy];next[@"credential"]=@"BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB";vault.record=next;}
   if([scenario isEqual:@"operation"])reply[@"operation"]=@"claim";
   if([scenario isEqual:@"numeric-accepted"])reply[@"accepted"]=@1;
   if([scenario isEqual:@"numeric-formation"])reply[@"formation_changes"]=@0;
   if([scenario isEqual:@"boolean-build"])reply[@"build"]=@YES;
   NSData *bytes=[NSJSONSerialization dataWithJSONObject:reply options:0 error:nil];done(200,bytes,nil);done(200,bytes,nil);
  };
  SAOBackendClient *client=[[SAOBackendClient alloc]initWithVault:vault sender:sender];
  __block BOOL finished=NO;__block NSError *error=nil;__block NSDictionary *result=nil;__block unsigned callbacks=0;
  SAOReply completion=^(NSDictionary *reply,NSError *failure){need(NSThread.isMainThread);++callbacks;result=reply;error=failure;finished=YES;};
  [client submitStoryObjectives:selection completion:completion];waitFor(^BOOL{return finished;});
  if([scenario isEqual:@"retry"]){need(error!=nil);finished=NO;[client submitStoryObjectives:selection completion:completion];waitFor(^BOOL{return finished;});need(requests==2);}
  BOOL success=[@[@"success",@"retry"]containsObject:scenario];need(success?(!error&&result!=nil):(error&&result==nil));
  need(callbacks==([scenario isEqual:@"retry"]?2u:1u));
  unsigned before=requests;finished=NO;[client submitStoryObjectives:@{@"stage_id":@100100101,@"slots":@[@YES]}completion:completion];waitFor(^BOOL{return finished;});need(error&&requests==before);
  [client close];
 }
 printf("PASS: %u objective transport retry, owner, callback, strict-boolean and no-live-HTTP checks.\n",checks);
}return 0;}
