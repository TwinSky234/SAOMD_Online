#import "../backend/SAOBackendClient.h"
#include <stdio.h>
@interface CoopVault:NSObject<SAOAccountVault>
@property(atomic,copy) NSDictionary *record;
@end
@implementation CoopVault
- (NSDictionary *)load:(NSError **)error{return self.record;}
- (BOOL)store:(NSDictionary *)record error:(NSError **)error{abort();}
@end
static unsigned checks;static void require(BOOL n){if(!n)abort();++checks;}
static NSDictionary *owner(void){return @{@"credential":@"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",@"player_id":@"11111111-1111-4111-8111-111111111111",@"player_code":@"SAO-AAAAAAAAAAAAAAAAAAAA"};}
static void waitFor(BOOL(^done)(void)){NSDate *end=[NSDate dateWithTimeIntervalSinceNow:3];while(!done()&&end.timeIntervalSinceNow>0)[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.005]];require(done());}
int main(){@autoreleasepool{
 NSURL *root=[[NSURL fileURLWithPath:NSTemporaryDirectory()]URLByAppendingPathComponent:[@"saomd-coop-transport-" stringByAppendingString:NSUUID.UUID.UUIDString]];
 for(NSString *kind in @[@"identity",@"directory"]){
  for(NSString *scenario in @[@"success",@"duplicate",@"owner-switch",@"credential-switch",@"closed",@"malformed"]){
   CoopVault *vault=[CoopVault new];vault.record=owner();__block unsigned requests=0,completions=0;
   __block void(^pending)(NSInteger,NSData *,NSError *);__block NSDictionary *sent;
   SAOSend sender=^(NSURLRequest *request,void(^done)(NSInteger,NSData *,NSError *)){
    ++requests;pending=[done copy];sent=[NSJSONSerialization JSONObjectWithData:request.HTTPBody options:0 error:nil];
    require([[request valueForHTTPHeaderField:@"Authorization"] isEqual:[@"Bearer " stringByAppendingString:owner()[@"credential"]]]);
    require([request.URL.path hasSuffix:[kind isEqual:@"identity"]?@"/saomd-multiplayer/identity":@"/saomd-coop/directory"]);
   };
   SAOBackendClient *client=[[SAOBackendClient alloc]initWithVault:vault sender:sender journalDirectory:root];
   __block BOOL finished=NO;__block NSError *failure=nil;__block NSDictionary *result=nil;
   SAOReply done=^(NSDictionary *value,NSError *error){require(NSThread.isMainThread);++completions;result=value;failure=error;finished=YES;};
   if([kind isEqual:@"identity"])[client ensureMultiplayerIdentityWithCompletion:done];
   else{
    NSMutableDictionary *request=[@{@"protocol":@1,@"client_build":@555,@"action":@"search",@"session_id":@"11111111-1111-4111-8111-111111111111",@"quest_id":@0} mutableCopy];
    [client requestCoopDirectory:request completion:done];request[@"quest_id"]=@123; // Input was frozen before dispatch.
   }
   waitFor(^BOOL{return pending!=nil;});require(requests==1);
   NSDictionary *reply;
   if([kind isEqual:@"identity"]){require(sent.count==2);reply=@{@"version":@1,@"build":@555,@"scope":@"registered-multiplayer-identity",@"complete":@YES,@"player_id":owner()[@"player_id"],@"player_code":owner()[@"player_code"],@"native_user_id":@"100000001"};}
   else{require([sent[@"quest_id"] isEqual:@0]&&sent.count==5);reply=@{@"version":@1,@"build":@555,@"scope":@"development-quest-party-directory",@"battle_validated":@NO,@"rewards_enabled":@NO,@"reservation":@NO,@"parties":@[]};}
   if([scenario isEqual:@"owner-switch"]){NSMutableDictionary *other=[owner() mutableCopy];other[@"player_id"]=@"22222222-2222-4222-8222-222222222222";vault.record=other;}
   if([scenario isEqual:@"credential-switch"]){NSMutableDictionary *other=[owner() mutableCopy];other[@"credential"]=@"BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB";vault.record=other;}
   if([scenario isEqual:@"closed"])[client close];
   NSDictionary *expectedOwner=vault.record;
   if([scenario isEqual:@"malformed"])reply=@{};
   NSData *bytes=[NSJSONSerialization dataWithJSONObject:reply options:0 error:nil];pending(200,bytes,nil);
   if([scenario isEqual:@"duplicate"])pending(200,bytes,nil);
   waitFor(^BOOL{return finished;});
   BOOL success=[@[@"success",@"duplicate"] containsObject:scenario];require(success?(!failure&&result!=nil):(failure&&result==nil));
   // Drain already queued duplicate completions instead of sleeping.
   __block BOOL drained=NO;dispatch_async(dispatch_get_main_queue(),^{drained=YES;});waitFor(^BOOL{return drained;});
   require(completions==1&&[vault.record isEqual:expectedOwner]);
   [client close];pending=nil;
  }
 }
 require(![NSFileManager.defaultManager fileExistsAtPath:root.path]);
 printf("PASS: %u co-op transport owner/credential continuity, retirement and duplicate callback assertions; no HTTP or account writes.\n",checks);
}return 0;}
