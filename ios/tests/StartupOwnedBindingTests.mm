#import "../native/StartupOwnedBinding.h"
#include <cstdio>
#include <cstdlib>
static unsigned checks;static void checked(bool ok,int line){if(!ok){fprintf(stderr,"Startup binding assertion at line %d, check %u\n",line,checks+1);std::abort();}++checks;}
#define require(condition) checked((condition),__LINE__)
int main(){@autoreleasepool{
 NSString *id=@"11111111-1111-4111-8111-111111111111",*code=@"SAO-0123456789ABCDEF0123",*enrollment=@"22222222-2222-4222-8222-222222222222",*uid=@"123456789";
 NSDictionary *owner=@{@"player_id":id,@"player_code":code};
 NSDictionary *identity=@{@"version":@1,@"build":@555,@"scope":@"registered-multiplayer-identity",@"complete":@YES,@"player_id":id,@"player_code":code,@"native_user_id":uid};
 NSDictionary *profile=@{@"version":@1,@"build":@555,@"scope":@"registered-owned-profile",@"complete":@YES,@"formation_revision":@1,
  @"player":@{@"id":id,@"player_code":code,@"diamonds":@0},@"favorite_character_id":@35001,
  @"party":@[@{@"slot":@1,@"character_id":@35001,@"backend_owned_id":@44}],
  @"inventory":@[@{@"character_id":@35001,@"backend_owned_id":@44,@"copies":@1,@"level":@1,@"rarity":@1}]};
 NSArray *roster=@[@{@"id":@1,@"master":@35001,@"level":@1,@"owner":uid}];
 NSDictionary *formation=@{@"native_owner":uid,@"selected_formation":@2,@"formation_digest":[@"" stringByPaddingToLength:64 withString:@"a" startingAtIndex:0]};
 NSURL *dir=[[[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES]URLByResolvingSymlinksInPath]URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
 NSURL *file=[dir URLByAppendingPathComponent:@"binding.json"];auto journal=[[SAOStartupOwnedBinding alloc]initWithURL:file];
 auto confirm=[&](NSDictionary *p,NSArray *r,NSDictionary *f){return [journal confirmProfile:p identity:identity owner:owner enrollment:enrollment nativeRoster:r formation:f error:nil];};
 require(!confirm(profile,@[@{@"id":@1,@"master":@35001,@"level":@1,@"owner":@"1"}],formation));
 require(![NSFileManager.defaultManager fileExistsAtPath:file.path]);
 NSDictionary *result=confirm(profile,roster,formation);require(result&&[result[@"native_ownership_bound"]boolValue]&&[result[@"numeric_uid_bound"]boolValue]);
 require([result[@"formation"]isEqual:formation]&&[formation[@"selected_formation"]isEqual:@2]);
 NSData *saved=[NSData dataWithContentsOfURL:file];require(saved!=nil);
 NSURL *transferFile=[dir URLByAppendingPathComponent:@"transfer-binding.json"];
 auto transferJournal=[[SAOStartupOwnedBinding alloc]initWithURL:transferFile];
 NSArray *transferred=@[@{@"character_id":@35001,@"backend_owned_id":@44,@"native_user_id":@37}];
 NSArray *transferredRoster=@[@{@"id":@37,@"master":@35001,@"level":@1,@"owner":uid}];
 auto bindTransfer=[&](SAOStartupOwnedBinding *target,NSArray *mapping,NSArray *rows){
  return [target confirmProfile:profile identity:identity owner:owner enrollment:enrollment nativeRoster:rows
    formation:formation transferMapping:mapping error:nil];
 };
 require(!bindTransfer(transferJournal,transferred,roster));
 require(![NSFileManager.defaultManager fileExistsAtPath:transferFile.path]);
 require(!bindTransfer(journal,transferred,transferredRoster));
 require([bindTransfer(transferJournal,transferred,transferredRoster)[@"native_mapping"]isEqual:transferred]);
 require([bindTransfer(transferJournal,transferred,transferredRoster)[@"native_mapping"]isEqual:transferred]);
 journal=[[SAOStartupOwnedBinding alloc]initWithURL:file];require(confirm(profile,roster,formation)!=nil);
 NSMutableDictionary *next=[formation mutableCopy];next[@"selected_formation"]=@3;require(confirm(profile,roster,next)!=nil);
 require([[NSData dataWithContentsOfURL:file]isEqual:saved]); // Selection is witnessed, never restored from this journal.
 for(NSDictionary *bad in @[@{@"id":@1,@"master":@35001,@"level":@2,@"owner":uid},@{@"id":@44,@"master":@35001,@"level":@1,@"owner":uid}])require(!confirm(profile,@[bad],formation));
 require(!confirm(profile,[roster arrayByAddingObject:@{@"id":@2,@"master":@35002,@"level":@1,@"owner":uid}],formation));
 require(![journal confirmProfile:profile identity:identity owner:owner enrollment:id nativeRoster:roster formation:formation error:nil]);
 require([[NSData dataWithContentsOfURL:file]isEqual:saved]);
 [@"corrupt" writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:nil];require(!confirm(profile,roster,formation));
 require([[[NSString alloc]initWithContentsOfURL:file encoding:NSUTF8StringEncoding error:nil]isEqual:@"corrupt"]);
 [NSFileManager.defaultManager removeItemAtURL:dir error:nil];
 printf("PASS: %u native owned startup binding, restart, foreign/extra rejection and formation preservation assertions.\n",checks);
}return 0;}
