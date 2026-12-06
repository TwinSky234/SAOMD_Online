#import "SAOPrivateOnlineBootstrap.h"
#import "SAOFreshEnrollment.h"
#import <CommonCrypto/CommonDigest.h>
static BOOL flag(id value){return [value isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)value)==CFBooleanGetTypeID();}
static BOOL number(id value,NSInteger expected){return [value isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)value)!=CFBooleanGetTypeID()&&[value doubleValue]==expected;}
static NSString *fingerprint(id credential){
 if(![credential isKindOfClass:NSString.class]||[credential rangeOfString:@"^[A-Za-z0-9_-]{43}$" options:NSRegularExpressionSearch].location==NSNotFound)return nil;
 NSData *data=[credential dataUsingEncoding:NSUTF8StringEncoding];unsigned char bytes[CC_SHA256_DIGEST_LENGTH];CC_SHA256(data.bytes,(CC_LONG)data.length,bytes);
 NSMutableString *hex=[NSMutableString string];for(unsigned i=0;i<sizeof(bytes);++i)[hex appendFormat:@"%02x",bytes[i]];return hex;
}
NSString *SAOPrivateOnlineNamespace(NSString *bundle){
 if(![bundle isKindOfClass:NSString.class])return nil;
 for(NSString *base in @[@"org.saomd.revival.private",@"org.saomd.revival.private.signfix1",@"org.saomd.revival.private.startup3"]){
  if([bundle isEqual:base])return base;
  NSString *prefix=[base stringByAppendingString:@"."];
  if(![bundle hasPrefix:prefix])continue;
  NSString *team=[bundle substringFromIndex:prefix.length];
  if(team.length==10&&[team rangeOfString:@"^[A-Z0-9]{10}$" options:NSRegularExpressionSearch].location!=NSNotFound)return base;
 }
 return nil;
}
id SAOPrivateOnlineConfiguration(NSDictionary *info,NSString *bundle){
 if(info[@"SAOMDPrivateOnline"]!=nil)return info[@"SAOMDPrivateOnline"];
 if(!SAOPrivateOnlineNamespace(bundle))return nil;
 return @{@"schema":@1,@"enabled":@YES,@"native_build":@609,@"original_arm64_sha256":@"30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e"};
}
NSArray<NSString *> *SAORequiredPrivateOnlineHooks(void){return @[@"0x3fda10",@"0x23b720",@"0x608ff8",@"0x411ebc",@"0x14a7a0",@"0x14c7c8",@"0x4bd1e4",@"0x4e2af4",@"0x1efe70",@"0xd2d8",@"0xd3f8",@"0x6bd48",@"0x6b8c4",@"0x10ad18",@"0x6f7784",@"0x6f780c",@"0x5d4e8",@"0x8644c",@"0x86c20",@"0xadac8",@"0xe00d8",@"0xf8d08",@"0xfb334",@"0xfd734",@"0x40f15c",@"0x10c6e8",@"0x10d0f0",@"0x10d538",@"0x10d8c8",@"0x10dab0",@"0x10db98",@"0x140858",@"0x1409e4",@"0x163c8c",@"0x175b68",@"0x1a03f0",@"0x1b177c",@"0x1b178c",@"0x1d5630",@"0x1d6490",@"0x1d6780",@"0x1d6cf8",@"0x1d7274",@"0x1d8200",@"0x1d854c",@"0x1d8e78",@"0x1d8e7c",@"0x1d92c0",@"0x1d92cc",@"0x1dc7fc",@"0x1dca5c",@"0x1dcb20",@"0x1dcb54",@"0x1dcb58",@"0x1dcb5c",@"0x1dcb68",@"0x1dcb6c",@"0x1dcb74",@"0x1dcf0c",@"0x1dcf1c",@"0x1e0a94",@"0x1e0a98",@"0x1e0a9c",@"0x1e0aa0",@"0x1e0aa4",@"0x1e0ab8",@"0x1e0ca8",@"0x1dd07c",@"0x1dd770",@"0x1dea4c",@"0x1dea54",@"0x1df264",@"0x1df4a8",@"0x1df4c8",@"0x1df4dc",@"0x1df4e0",@"0x1df4e4",@"0x1df8f8",@"0x1dfeb0",@"0x1dfebc",@"0x104c54",@"0x228ae8",@"0x2bc900",@"0x2bcc48",@"0x2c5a68",@"0x2ea3e8",@"0x2d8150",@"0x1dee0c",@"0x4100dc",@"0x62d8e8",@"0x49475c",@"0x496bec",@"0x51dff0",@"0xa64d78",@"0xb3f3f0",@"0xf4040",@"0x30d994",@"0x412e74",@"0x32a320",@"0x38499c",@"0x38545c",@"0x38b17c",@"0x3a92a8",@"0x3ea51c",@"0x3ea92c",@"0x3fe04c",@"0x3ff2b8",@"0x3ff82c",@"0x4032c8",@"0x407abc",@"0x407d00",@"0x464e08",@"0x4080c0",@"0x40e5a4",@"0x4133f0",@"0x50d054",@"0x566ff4",@"0x6fa04c",@"0x115570",@"0x115f9c",@"0x41452c",@"0x421660",@"0x4242f4",@"0x424bcc",@"0x424d9c",@"0x4383a4",@"0x4eaba4",@"0x4fbdb0",@"0x4fd7ac",@"0x50ffb4",@"0x50ffe8",@"0x61377c",@"0x665198",@"0x690dc0",@"0x6d88c8",@"0x70a568",@"0x712714",@"0x713030",@"0x71384c",@"0x721558",@"0x748890",@"0x790650",@"0x790a34",@"0x790dac",@"0x7925d8",@"0x79ad3c",@"0xa05e24",@"0xa29da8",@"0xab6b68",@"0x23da78",@"0x3ff644",@"0xf0c10",@"0xf012c",@"0x140cf4",@"0x20fbb0",@"0x184fb4",@"0x4460a8",@"0x20fae4",@"0x20b480"];}
NSString *SAOPrivateOnlinePolicy(id config,NSString *bundle,NSArray *grafts,BOOL mainThread,BOOL imageMatches){
 if(!config)return @"disabled";
 if(![config isKindOfClass:NSDictionary.class]||!number(config[@"schema"],1)||!flag(config[@"enabled"])||
  !number(config[@"native_build"],609)||![config[@"original_arm64_sha256"]isEqual:@"30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e"])return @"invalid-opt-in";
 if(![config[@"enabled"]boolValue])return @"disabled";
 if(!SAOPrivateOnlineNamespace(bundle))return @"wrong-namespace";
 if(!mainThread)return @"late-or-foreign-thread";
 if(!imageMatches)return @"wrong-native-image";
 if(![grafts isKindOfClass:NSArray.class]||grafts.count==0)return @"missing-signed-hooks";
 NSMutableSet *offsets=[NSMutableSet set];
 for(id table in grafts){
  if(![table isKindOfClass:NSDictionary.class]||!number(table[@"abi"],1)||!number(table[@"ios_record_size"],20)||
   ![table[@"hook_offsets"]isKindOfClass:NSArray.class]||[table[@"hook_offsets"]count]>256||!number(table[@"hook_count"],[table[@"hook_offsets"]count]))return @"invalid-signed-hooks";
  for(id offset in table[@"hook_offsets"]){
   if(![offset isKindOfClass:NSString.class]||[offset rangeOfString:@"^0x[0-9a-f]+$" options:NSRegularExpressionSearch].location==NSNotFound||[offsets containsObject:offset])return @"invalid-signed-hooks";
   [offsets addObject:offset];
  }
 }
 return [[NSSet setWithArray:SAORequiredPrivateOnlineHooks()]isSubsetOfSet:offsets]?@"ready":@"missing-signed-hooks";
}
static NSDictionary *status(NSString *reason,BOOL installed,BOOL observed){return @{@"reason":reason,@"startup_hooks_active":@(installed),@"fresh_namespace_observed":@(observed),@"registration_started_by_bootstrap":@NO,@"native_save_modified_by_bootstrap":@NO};}
NSDictionary *SAOBootstrapPrivateOnline(NSDictionary *config,NSString *bundle,NSArray *grafts,BOOL imageMatches,
 id<SAOAccountVault> vault,NSURL *directory,NSDictionary *facts,SAOSend sender,BOOL(^install)(SAOBackendClient *,SAOStartupLedger *)){
 NSString *decision=SAOPrivateOnlinePolicy(config,bundle,grafts,NSThread.isMainThread,imageMatches);
 if(![decision isEqual:@"ready"])return status(decision,NO,NO);
 if(!vault||!directory.isFileURL||!install||![facts isKindOfClass:NSDictionary.class])return status(@"unavailable-startup-context",NO,NO);
 for(NSString *key in @[@"before_startup",@"game_data_exists",@"formation_exists"])if(!flag(facts[key]))return status(@"unverified-startup-context",NO,NO);
 if(![facts[@"before_startup"]boolValue])return status(@"late-or-foreign-thread",NO,NO);
 if(![[directory.URLByResolvingSymlinksInPath.path stringByStandardizingPath]isEqual:[directory.URLByStandardizingPath.path stringByStandardizingPath]])return status(@"unsafe-state-directory",NO,NO);
 NSError *error=nil;
 SAOStartupLedger *ledger=[[SAOStartupLedger alloc]initWithURL:[directory URLByAppendingPathComponent:@"startup-ledger-v1.json"] error:&error];
 if(!ledger||error)return status(@"invalid-enrollment-ledger",NO,NO);
 NSDictionary *credential=[vault load:&error];if(error||(credential&&![credential isKindOfClass:NSDictionary.class]))return status(@"credential-unavailable",NO,NO);
 NSDictionary *state=[ledger freshRegistrationState];BOOL observed=NO;
 if(!state){
  if(![ledger observeBeforeStartup:YES credentialExists:credential!=nil gameDataExists:[facts[@"game_data_exists"]boolValue] formationExists:[facts[@"formation_exists"]boolValue] error:&error])return status(@"existing-or-unknown-save",NO,NO);
  observed=YES;state=[ledger freshRegistrationState];
 }
 NSString *phase=state[@"phase"],*enrollment=state[@"enrollment"];
 // The original title writes user_default before Link Start. An existing
 // OBSERVED ledger proves this container was empty before that first boot.
 // No other native data, formation, or credential can use this exception.
 BOOL onlyDefaults=flag(facts[@"native_defaults_only"])&&[facts[@"native_defaults_only"]boolValue]&&
   [state[@"original_flow_revision"]isEqual:@1]&&!credential;
 if([phase isEqual:@"OBSERVED"]&&(([facts[@"game_data_exists"]boolValue]&&!onlyDefaults)||
    [facts[@"formation_exists"]boolValue]))return status(@"unbound-startup-save-changed",NO,observed);
 if([phase isEqual:@"OBSERVED"]&&credential)return status(@"credential-enrollment-mismatch",NO,observed);
 if(![phase isEqual:@"OBSERVED"]&&(!credential||![credential[@"ios_enrollment"]isEqual:enrollment]))return status(@"credential-enrollment-mismatch",NO,observed);
 if(![phase isEqual:@"OBSERVED"]&&![fingerprint(credential[@"credential"])isEqual:state[@"fingerprint"]])return status(@"credential-fingerprint-mismatch",NO,observed);
 SAOBackendClient *client=[[SAOBackendClient alloc]initWithVault:vault sender:sender journalDirectory:[directory URLByAppendingPathComponent:@"requests" isDirectory:YES]];
 if([@[@"ACCOUNT_BOUND",@"COMPLETE"]containsObject:phase]){
  NSDictionary *owner=[client existingPublicOwner:&error];
  if(!owner||error||![state[@"owner"]isEqual:owner[@"player_id"]]){[client close];return status(@"owner-enrollment-mismatch",NO,observed);}
 }
 if(!install(client,ledger)){[client close];return status(@"signed-hook-installation-failed",NO,observed);}
 return status(@"startup-hooks-installed",YES,observed);
}
