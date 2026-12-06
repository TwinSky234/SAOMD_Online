#import "../backend/SAOBackendClient.h"
#import "../backend/SAOFreshEnrollment.h"
#include <stdio.h>
#include <stdlib.h>
@interface EnrollmentVault : NSObject<SAOAccountVault>
@property NSDictionary *record;
@property BOOL failInitial,failBound;
@end
@implementation EnrollmentVault
- (NSDictionary *)load:(NSError **)error{return _record;}
- (BOOL)store:(NSDictionary *)record error:(NSError **)error{
  if((_failInitial&&!_record)||(_failBound&&record[@"player_id"])){
    _failInitial=NO;_failBound=NO;if(error)*error=[NSError errorWithDomain:@"fixture-vault" code:1 userInfo:nil];return NO;
  }
  _record=[record copy];return YES;
}
@end
static unsigned checks;
static void check(BOOL n,int line){if(!n){fprintf(stderr,"FAIL FreshRegistrationTests:%d\n",line);abort();}++checks;}
#define require(x) check((x),__LINE__)
static void waitFor(BOOL(^done)(void)){NSDate *end=[NSDate dateWithTimeIntervalSinceNow:4];
  while(!done()&&end.timeIntervalSinceNow>0)[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.01]];require(done());}
int main(){@autoreleasepool{
  NSString *owner=@"11111111-1111-4111-8111-111111111111",*code=@"SAO-AAAAAAAAAAAAAAAAAAAA";
  for(NSString *mode in @[@"normal",@"lost-response",@"initial-write-failed",@"bound-write-failed",@"changed-vault"]){
    NSURL *root=[[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES] URLByAppendingPathComponent:[@"saomd-enrollment-" stringByAppendingString:NSUUID.UUID.UUIDString]];
    NSURL *file=[root URLByAppendingPathComponent:@"startup.json"];NSError *error=nil;
    __block SAOStartupLedger *ledger=[[SAOStartupLedger alloc]initWithURL:file error:&error];require(ledger&&!error);
    EnrollmentVault *vault=[EnrollmentVault new];vault.failInitial=[mode isEqual:@"initial-write-failed"];vault.failBound=[mode isEqual:@"bound-write-failed"];
    __block unsigned sent=0,created=0;__block NSString *credential=nil;
    NSDictionary *foreign=@{@"credential":@"BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB",@"player_id":@"22222222-2222-4222-8222-222222222222",@"player_code":@"SAO-BBBBBBBBBBBBBBBBBBBB"};
    SAOSend sender=^(NSURLRequest *request,void(^done)(NSInteger,NSData *,NSError *)){
      ++sent;require([request.HTTPMethod isEqual:@"POST"]&&[request.URL.path hasSuffix:@"/saomd-bootstrap/register"]);
      require(![request valueForHTTPHeaderField:@"Authorization"]);
      NSDictionary *body=[NSJSONSerialization JSONObjectWithData:request.HTTPBody options:0 error:nil];
      require(body.count==3&&[body[@"client_build"] isEqual:@555]&&[body[@"protocol"] isEqual:@1]);
      if(!credential){credential=body[@"credential"];++created;}require([credential isEqual:body[@"credential"]]);
      NSDictionary *state=[ledger freshRegistrationState];
      require([state[@"phase"] isEqual:@"CREDENTIAL_WRITTEN"]&&[state[@"registration_requested"] isEqual:@YES]);
      require([vault.record[@"credential"] isEqual:credential]&&[vault.record[@"ios_enrollment"] isEqual:state[@"enrollment"]]);
      require([NSFileManager.defaultManager fileExistsAtPath:file.path]);
      if(sent==1&&[mode isEqual:@"lost-response"]){done(0,nil,[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorTimedOut userInfo:nil]);return;}
      if([mode isEqual:@"changed-vault"])vault.record=foreign;
      NSDictionary *reply=@{@"protocol":@1,@"client_build":@555,@"player_id":owner,@"player_code":code,@"created":sent==1?@YES:@NO};
      done(sent==1?201:200,[NSJSONSerialization dataWithJSONObject:reply options:0 error:nil],nil);
    };
    SAOBackendClient *client=[[SAOBackendClient alloc]initWithVault:vault sender:sender journalDirectory:[root URLByAppendingPathComponent:@"requests"]];
    __block BOOL done=NO;__block NSDictionary *receipt=nil;__block NSError *failure=nil;
    SAOReply complete=^(NSDictionary *r,NSError *e){require(NSThread.isMainThread);receipt=r;failure=e;done=YES;};
    [client registerFreshPlayerWithLedger:ledger completion:complete];waitFor(^BOOL{return done;});
    require(failure&&sent==0&&!vault.record); // No observed fresh namespace.
    require([ledger observeBeforeStartup:YES credentialExists:NO gameDataExists:NO formationExists:NO error:&error]);
    NSString *enrollment=[ledger freshRegistrationState][@"enrollment"];
    done=NO;[client registerFreshPlayerWithLedger:ledger completion:complete];waitFor(^BOOL{return done;});
    if([mode isEqual:@"changed-vault"]){
      require(failure&&sent==1&&created==1&&[vault.record isEqual:foreign]&&![ledger snapshotForOwner:owner]);
    }else{
      if(![mode isEqual:@"normal"]){
        require(failure&&![ledger snapshotForOwner:owner]);
        if([mode isEqual:@"initial-write-failed"])require(sent==0&&!vault.record&&[[ledger freshRegistrationState][@"phase"] isEqual:@"OBSERVED"]);
        else require(sent==1&&created==1&&[[ledger freshRegistrationState][@"phase"] isEqual:@"CREDENTIAL_WRITTEN"]);
        // Recreate the transport AND ledger. No new credential or enrollment.
        ledger=[[SAOStartupLedger alloc]initWithURL:file error:&error];require(ledger!=nil);
        client=[[SAOBackendClient alloc]initWithVault:vault sender:sender journalDirectory:[root URLByAppendingPathComponent:@"requests"]];
        done=NO;[client registerFreshPlayerWithLedger:ledger completion:complete];waitFor(^BOOL{return done;});
      }
      require(!failure&&[receipt[@"player_id"] isEqual:owner]&&[vault.record[@"credential"] isEqual:credential]&&created==1);
      require([vault.record[@"ios_enrollment"] isEqual:enrollment]&&[[ledger snapshotForOwner:owner][@"phase"] isEqual:@"ACCOUNT_BOUND"]);
      unsigned previous=sent;NSDictionary *saved=[vault.record copy];
      done=NO;[client registerFreshPlayerWithLedger:ledger completion:complete];waitFor(^BOOL{return done;});
      require(!failure&&[receipt[@"created"] isEqual:@NO]&&sent==previous&&[vault.record isEqual:saved]);
      require([ledger completeOriginalTutorialForOwner:owner error:&error]);
      done=NO;[client registerFreshPlayerWithLedger:ledger completion:complete];waitFor(^BOOL{return done;});
      require(!failure&&sent==previous&&[[ledger snapshotForOwner:owner][@"phase"] isEqual:@"COMPLETE"]);
      SAOStartupLedger *other=[[SAOStartupLedger alloc]initWithURL:[root URLByAppendingPathComponent:@"other.json"] error:&error];
      require([other observeBeforeStartup:YES credentialExists:NO gameDataExists:NO formationExists:NO error:&error]);
      done=NO;[client registerFreshPlayerWithLedger:other completion:complete];waitFor(^BOOL{return done;});
      require(failure&&sent==previous&&[vault.record isEqual:saved]&&[[other freshRegistrationState][@"phase"] isEqual:@"OBSERVED"]);
    }
    require([root.path hasPrefix:NSTemporaryDirectory()]&&[root.lastPathComponent hasPrefix:@"saomd-enrollment-"]);
    [NSFileManager.defaultManager removeItemAtURL:root error:nil];
  }
  printf("PASS: %u fresh enrollment, durable credential, lost-response, restart and account-isolation assertions; synthetic HTTP only.\n",checks);
}return 0;}
