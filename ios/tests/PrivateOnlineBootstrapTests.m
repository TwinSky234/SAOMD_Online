#import "../backend/SAOPrivateOnlineBootstrap.h"
#import "../backend/SAOFreshProfileOwner.h"
#import "../backend/SAOFreshEnrollment.h"
#import <CommonCrypto/CommonDigest.h>
#include <stdio.h>
#include <stdlib.h>
static unsigned checks;
static void check(BOOL ok,unsigned line){if(!ok){fprintf(stderr,"Bootstrap assertion failed at line %u\n",line);abort();}++checks;}
#define require(ok) check((ok),__LINE__)
@interface PrivateVault : NSObject<SAOAccountVault>
@property NSDictionary *record;
@property unsigned reads,writes;
@end
@implementation PrivateVault
- (NSDictionary *)load:(NSError **)error {@synchronized(self){self.reads++;return [self.record copy];}}
- (BOOL)store:(NSDictionary *)record error:(NSError **)error {@synchronized(self){self.writes++;self.record=[record copy];return YES;}}
@end
static NSURL *directory(void){return [[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES].URLByResolvingSymlinksInPath URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];}
static NSString *digest(NSString *text){NSData *data=[text dataUsingEncoding:NSUTF8StringEncoding];unsigned char out[CC_SHA256_DIGEST_LENGTH];CC_SHA256(data.bytes,(CC_LONG)data.length,out);NSMutableString *hex=[NSMutableString string];for(unsigned i=0;i<sizeof(out);++i)[hex appendFormat:@"%02x",out[i]];return hex;}
static void pump(BOOL(^done)(void)){NSDate *limit=[NSDate dateWithTimeIntervalSinceNow:5];while(!done()&&limit.timeIntervalSinceNow>0)[NSRunLoop.currentRunLoop runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];require(done());}
int main(){@autoreleasepool{
 NSDictionary *config=@{@"schema":@1,@"enabled":@YES,@"native_build":@609,@"original_arm64_sha256":@"30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e"};
 NSString *bundle=@"org.saomd.revival.private";
 NSURL *reinstallURL=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:
   [@"saomd-reinstall-" stringByAppendingString:NSUUID.UUID.UUIDString]]];
 SAOStartupLedger *reinstalled=[[SAOStartupLedger alloc]initWithURL:reinstallURL error:nil];
 require([reinstalled observeReinstallation:nil]);
 require(![reinstalled observeReinstallation:nil]);
 NSDictionary *reinstallState=[reinstalled freshRegistrationState];
 require([reinstallState[@"phase"]isEqual:@"OBSERVED"]&&[reinstallState[@"installation_vault"]isEqual:@YES]);
 reinstalled=[[SAOStartupLedger alloc]initWithURL:reinstallURL error:nil];
 require([[reinstalled freshRegistrationState]isEqual:reinstallState]);
 require([NSFileManager.defaultManager removeItemAtURL:reinstallURL error:nil]);
 NSArray *hooks=SAORequiredPrivateOnlineHooks();NSArray *grafts=@[@{@"abi":@1,@"ios_record_size":@20,@"hook_count":@(hooks.count),@"hook_offsets":hooks}];
 for(NSString *hook in @[@"0xfd734",@"0x40f15c",@"0x1409e4",@"0x407abc",@"0x407d00",@"0x712714",@"0x71384c",@"0x713030",@"0x464e08"])require([hooks containsObject:hook]);
 require(hooks.count==132 && [hooks containsObject:@"0xa29da8"] && [hooks containsObject:@"0x1dc7fc"] && [hooks containsObject:@"0x1dca5c"] && [hooks containsObject:@"0x412e74"] && [hooks containsObject:@"0x115570"] && [hooks containsObject:@"0x566ff4"] && [hooks containsObject:@"0x2ea3e8"] && [hooks containsObject:@"0xab6b68"] && [hooks containsObject:@"0xa64d78"] && [hooks containsObject:@"0xb3f3f0"] && [hooks containsObject:@"0x49475c"] && [hooks containsObject:@"0x496bec"] && [hooks containsObject:@"0x51dff0"] && [hooks containsObject:@"0x1dee0c"] && [hooks containsObject:@"0x4100dc"] && [hooks containsObject:@"0x62d8e8"] && [hooks containsObject:@"0xf4040"] && [hooks containsObject:@"0x30d994"] && [hooks containsObject:@"0xd2d8"] && [hooks containsObject:@"0x2c5a68"] && [hooks containsObject:@"0x5d4e8"] && [hooks containsObject:@"0x1dcf1c"] && [hooks containsObject:@"0x1dd770"] && [hooks containsObject:@"0x3ea51c"] && [hooks containsObject:@"0x3ea92c"] && [hooks containsObject:@"0x4080c0"] && [hooks containsObject:@"0x1d92c0"] && [hooks containsObject:@"0x1d8e78"] && [hooks containsObject:@"0x3a92a8"]);require([hooks containsObject:@"0x1dfeb0"] && [hooks containsObject:@"0x1dfebc"]);require([hooks containsObject:@"0x4eaba4"] && [hooks containsObject:@"0x41452c"]);require([hooks containsObject:@"0x163c8c"]);require([hooks containsObject:@"0x2d8150"]);require([SAOPrivateOnlinePolicy(config,bundle,grafts,YES,YES)isEqual:@"ready"]);
 for(NSString *pvpHook in @[@"0xadac8",@"0x1e0a94",@"0x1e0a98",@"0x1e0a9c",@"0x1e0aa0",@"0x1e0aa4",@"0x40e5a4",@"0xe00d8",@"0x6d88c8",@"0x2bc900",@"0x2bcc48",@"0x1a03f0"])require([hooks containsObject:pvpHook]);
 require([hooks containsObject:@"0x175b68"]&&[hooks containsObject:@"0x1d854c"]&&[hooks containsObject:@"0x748890"]);
 require(SAOPrivateOnlineConfiguration(@{},@"org.saomd.revival.hookprobe")==nil);
 require([SAOPrivateOnlinePolicy(SAOPrivateOnlineConfiguration(@{},bundle),bundle,grafts,YES,YES)isEqual:@"ready"]);
 // iloader signs as <original bundle>.<team ID>; keep exact pilot boundaries.
 for(NSString *base in @[@"org.saomd.revival.private",@"org.saomd.revival.private.signfix1",@"org.saomd.revival.private.startup3"]){
  for(NSString *candidate in @[base,[base stringByAppendingString:@".AB12CD34EF"]]){
   require([SAOPrivateOnlineNamespace(candidate)isEqual:base]);
   require([SAOPrivateOnlinePolicy(SAOPrivateOnlineConfiguration(@{},candidate),candidate,grafts,YES,YES)isEqual:@"ready"]);
  }
 }
 for(NSString *candidate in @[@"org.saomd.revival.hookprobe.AB12CD34EF",@"org.saomd.revival.private2.AB12CD34EF",@"org.saomd.revival.private.",@"org.saomd.revival.private.ab12cd34ef",@"org.saomd.revival.private.AB12CD34E",@"org.saomd.revival.private.AB12CD34EF0",@"org.saomd.revival.private.AB12CD34EF.extra",@"org.saomd.revival.private.AB12-D34EF",@"org.saomd.revival.private.signfix1.AB12CD34EF.extra"]){
  require(SAOPrivateOnlineNamespace(candidate)==nil);
  require([SAOPrivateOnlinePolicy(config,candidate,grafts,YES,YES)isEqual:@"wrong-namespace"]);
 }
 require([SAOPrivateOnlinePolicy(config,@"org.saomd.revival.private.AB12CD34EF",@[],YES,YES)isEqual:@"missing-signed-hooks"]);
 NSMutableDictionary *off=[config mutableCopy];off[@"enabled"]=@NO;
 require([SAOPrivateOnlinePolicy(SAOPrivateOnlineConfiguration(@{@"SAOMDPrivateOnline":off},bundle),bundle,grafts,YES,YES)isEqual:@"disabled"]);
 require([SAOPrivateOnlinePolicy(nil,bundle,grafts,YES,YES)isEqual:@"disabled"]);
 require([SAOPrivateOnlinePolicy(config,@"org.saomd.revival.hookprobe",grafts,YES,YES)isEqual:@"wrong-namespace"]);
 require(![SAOPrivateOnlinePolicy(config,bundle,grafts,NO,YES)isEqual:@"ready"]);
 require(![SAOPrivateOnlinePolicy(config,bundle,grafts,YES,NO)isEqual:@"ready"]);
 require(![SAOPrivateOnlinePolicy(config,bundle,@[],YES,YES)isEqual:@"ready"]);
 NSArray *missing=@[@{@"abi":@1,@"ios_record_size":@20,@"hook_count":@26,@"hook_offsets":[hooks subarrayWithRange:NSMakeRange(0,26)]}];
 require(![SAOPrivateOnlinePolicy(config,bundle,missing,YES,YES)isEqual:@"ready"]);
 NSArray *oldLayout=@[@{@"abi":@1,@"ios_record_size":@24,@"hook_count":@(hooks.count),@"hook_offsets":hooks}];
 require([SAOPrivateOnlinePolicy(config,bundle,oldLayout,YES,YES)isEqual:@"invalid-signed-hooks"]);
 NSMutableDictionary *bad=[config mutableCopy];bad[@"enabled"]=@1;require([SAOPrivateOnlinePolicy(bad,bundle,grafts,YES,YES)isEqual:@"invalid-opt-in"]);
 NSDictionary *facts=@{@"before_startup":@YES,@"game_data_exists":@NO,@"formation_exists":@NO};
 PrivateVault *vault=[PrivateVault new];__block unsigned installs=0,http=0;
 __block SAOBackendClient *active=nil;__block SAOStartupLedger *activeLedger=nil;
 SAOSend never=^(NSURLRequest *request,void(^complete)(NSInteger,NSData *,NSError *)){http++;abort();};
 BOOL(^install)(SAOBackendClient *,SAOStartupLedger *)=^BOOL(SAOBackendClient *candidate,SAOStartupLedger *ledger){installs++;active=candidate;activeLedger=ledger;return YES;};
 NSURL *root=directory();
 NSDictionary *disabled=SAOBootstrapPrivateOnline(config,@"org.saomd.revival.hookprobe",grafts,YES,vault,root,facts,never,install);
 require(![disabled[@"startup_hooks_active"]boolValue]&&vault.reads==0&&vault.writes==0&&installs==0);
 NSDictionary *installed=SAOBootstrapPrivateOnline(config,bundle,grafts,YES,vault,root,facts,never,install);
 require([installed[@"startup_hooks_active"]boolValue]&&[installed[@"fresh_namespace_observed"]boolValue]&&installs==1);
 require([[activeLedger freshRegistrationState][@"phase"]isEqual:@"OBSERVED"]&&vault.writes==0&&http==0);
 [active close];
 NSDictionary *existing=@{@"before_startup":@YES,@"game_data_exists":@YES,@"formation_exists":@YES};
 NSData *observedBefore=[NSData dataWithContentsOfURL:[root URLByAppendingPathComponent:@"startup-ledger-v1.json"]];
 NSDictionary *drift=SAOBootstrapPrivateOnline(config,bundle,grafts,YES,vault,root,existing,never,install);
 require([drift[@"reason"]isEqual:@"unbound-startup-save-changed"]&&installs==1&&vault.writes==0);
 require([observedBefore isEqual:[NSData dataWithContentsOfURL:[root URLByAppendingPathComponent:@"startup-ledger-v1.json"]]]);
 NSDictionary *refused=SAOBootstrapPrivateOnline(config,bundle,grafts,YES,[PrivateVault new],directory(),existing,never,install);
 require([refused[@"reason"]isEqual:@"existing-or-unknown-save"]&&installs==1);
 PrivateVault *orphan=[PrivateVault new];orphan.record=@{@"credential":[@"" stringByPaddingToLength:43 withString:@"z" startingAtIndex:0]};
 refused=SAOBootstrapPrivateOnline(config,bundle,grafts,YES,orphan,directory(),facts,never,install);
 require(![refused[@"startup_hooks_active"]boolValue]&&orphan.writes==0&&installs==1);
 NSDictionary *defaults=@{@"before_startup":@YES,@"game_data_exists":@YES,@"formation_exists":@NO,@"native_defaults_only":@YES};
 refused=SAOBootstrapPrivateOnline(config,bundle,grafts,YES,[PrivateVault new],directory(),defaults,never,install);
 require([refused[@"reason"]isEqual:@"existing-or-unknown-save"]&&installs==1);
 NSDictionary *reopen=SAOBootstrapPrivateOnline(config,bundle,grafts,YES,vault,root,defaults,never,
  ^BOOL(SAOBackendClient *candidate,SAOStartupLedger *ledger){[candidate close];return YES;});
 require([reopen[@"startup_hooks_active"]boolValue]&&installs==1&&vault.writes==0);
 require([observedBefore isEqual:[NSData dataWithContentsOfURL:[root URLByAppendingPathComponent:@"startup-ledger-v1.json"]]]);
 NSString *credential=[@"" stringByPaddingToLength:43 withString:@"x" startingAtIndex:0];
 NSURL *resume=directory();SAOStartupLedger *resumeLedger=[[SAOStartupLedger alloc]initWithURL:[resume URLByAppendingPathComponent:@"startup-ledger-v1.json"] error:nil];
 require([resumeLedger observeBeforeStartup:YES credentialExists:NO gameDataExists:NO formationExists:NO error:nil]);
 require([resumeLedger recordRegistrationRequest:digest(credential) enrollment:[resumeLedger freshRegistrationState][@"enrollment"] error:nil]);
 PrivateVault *pending=[PrivateVault new];pending.record=@{@"credential":credential,@"ios_enrollment":[resumeLedger freshRegistrationState][@"enrollment"]};
 installed=SAOBootstrapPrivateOnline(config,bundle,grafts,YES,pending,resume,existing,never,install);
 require([installed[@"startup_hooks_active"]boolValue]&&installs==2&&pending.writes==0&&http==0);[active close];
 pending.record=@{@"credential":[@"" stringByPaddingToLength:43 withString:@"y" startingAtIndex:0],@"ios_enrollment":[resumeLedger freshRegistrationState][@"enrollment"]};
 refused=SAOBootstrapPrivateOnline(config,bundle,grafts,YES,pending,resume,existing,never,install);
 require([refused[@"reason"]isEqual:@"credential-fingerprint-mismatch"]&&installs==2);
 // The original profile action, NOT bootstrap/constructor, starts registration.
 PrivateVault *fresh=[PrivateVault new];NSURL *profileDir=directory();
 SAOStartupLedger *profileLedger=[[SAOStartupLedger alloc]initWithURL:[profileDir URLByAppendingPathComponent:@"startup-ledger-v1.json"] error:nil];
 require([profileLedger observeBeforeStartup:YES credentialExists:NO gameDataExists:NO formationExists:NO error:nil]);
 NSDictionary *receipt=@{@"protocol":@1,@"client_build":@555,@"created":@YES,@"player_id":@"11111111-1111-4111-8111-111111111111",@"player_code":@"SAO-0123456789ABCDEF0123"};
 __block unsigned registrations=0;SAOBackendClient *client=[[SAOBackendClient alloc]initWithVault:fresh sender:^(NSURLRequest *request,void(^complete)(NSInteger,NSData *,NSError *)){
  registrations++;require([request.URL.path hasSuffix:@"/saomd-bootstrap/register"]);
  require([[[profileLedger freshRegistrationState]objectForKey:@"phase"]isEqual:@"CREDENTIAL_WRITTEN"]);
  complete(201,[NSJSONSerialization dataWithJSONObject:receipt options:0 error:nil],nil);
 } journalDirectory:profileDir];
 __block BOOL done=NO;__block NSDictionary *owner=nil;
 SAOEnsureFreshProfileOwner(client,profileLedger,^BOOL{return YES;},^(NSDictionary *reply,NSError *error){require(!error);owner=reply;done=YES;});pump(^BOOL{return done;});
 require(owner&&registrations==1&&[[profileLedger snapshotForOwner:owner[@"player_id"]][@"original_registration"]isEqual:owner]);
 done=NO;SAOEnsureFreshProfileOwner(client,profileLedger,^BOOL{return YES;},^(NSDictionary *reply,NSError *error){require(!error&&[reply isEqual:owner]);done=YES;});pump(^BOOL{return done;});
 require(registrations==1);done=NO;
 SAOEnsureFreshProfileOwner(client,profileLedger,^BOOL{return NO;},^(NSDictionary *reply,NSError *error){require(!reply&&error);done=YES;});pump(^BOOL{return done;});
 require(registrations==1);
 NSURL *partyFile=[profileDir URLByAppendingPathComponent:@"party.json"];
 NSData *party=[NSJSONSerialization dataWithJSONObject:@{@"selected":@2,@"members":@[@8,@9,@0]} options:NSJSONWritingSortedKeys error:nil];
 require([party writeToURL:partyFile atomically:YES]);
 installed=SAOBootstrapPrivateOnline(config,bundle,grafts,YES,fresh,profileDir,existing,never,install);
 require([installed[@"startup_hooks_active"]boolValue]&&installs==3&&http==0);
 require([party isEqual:[NSData dataWithContentsOfURL:partyFile]]);[active close];
 NSDictionary *correctCredential=[fresh.record copy];NSMutableDictionary *wrongOwner=[fresh.record mutableCopy];wrongOwner[@"player_id"]=@"33333333-3333-4333-8333-333333333333";fresh.record=wrongOwner;
 refused=SAOBootstrapPrivateOnline(config,bundle,grafts,YES,fresh,profileDir,existing,never,install);
 require([refused[@"reason"]isEqual:@"owner-enrollment-mismatch"]&&installs==3);
 fresh.record=correctCredential;[client close];
 printf("PASS: %u private auto-start opt-in, complete graft set, empty/same-enrollment admission, zero constructor HTTP and profile-driven registration assertions.\n",checks);
}return 0;}
