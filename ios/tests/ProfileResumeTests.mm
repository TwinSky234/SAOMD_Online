#import "../backend/SAOProfileResumeCheckpoint.h"
#include "../native/ScoutDrawData.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;static void require(bool b){++checks;if(!b){fprintf(stderr,"FAIL profile resume %u\n",checks);abort();}}
static NSMutableDictionary *clone(NSDictionary *v){return [NSJSONSerialization JSONObjectWithData:[NSJSONSerialization dataWithJSONObject:v options:0 error:nil]options:NSJSONReadingMutableContainers error:nil];}
int main(){@autoreleasepool{
 NSString *uuid=@"11111111-1111-4111-8111-111111111111",*code=@"SAO-0123456789ABCDEF0123",*enrollment=@"22222222-2222-4222-8222-222222222222";
 NSDictionary *owner=@{@"player_id":uuid,@"player_code":code};
 NSDictionary *identity=@{@"version":@1,@"build":@555,@"scope":@"registered-multiplayer-identity",@"complete":@YES,@"player_id":uuid,@"player_code":code,@"native_user_id":@"123456789"};
 NSDictionary *server=@{@"version":@1,@"build":@555,@"scope":@"registered-owned-profile",@"complete":@YES,@"formation_revision":@1,
  @"player":@{@"id":uuid,@"player_code":code,@"display_name":@"Hero",@"rank":@1,@"rank_exp":@0,@"diamonds":@5},
  @"favorite_character_id":@11001,@"inventory":@[@{@"character_id":@11001,@"backend_owned_id":@77,@"copies":@1,@"level":@1,@"rarity":@1}],
  @"party":@[@{@"slot":@1,@"character_id":@11001,@"backend_owned_id":@77}]};
 NSDictionary *payload=@{@"user":@{@"info":@{@"id":@123456789,@"name":@"Hero",@"rank":@2,@"rank_point":@20,@"current_party_id":@2,@"guild_id":@(0x123456789abcdefULL)},@"data":@{}},
  @"character":@[@{@"id":@1,@"user_id":@123456789,@"master_character_id":@11001,@"level":@3,@"native_active_skill_levels":@[@2,@3,@4]}],
  @"party":@[@{@"party_id":@2,@"info":@[@{@"slot_id":@1,@"character_id":@1,@"assist_character_id":@0}]}],
  @"extra_party":@[],@"equipment":@[],@"title":@[],@"item":@[@{@"master_item_id":@30001,@"amount":@0}],@"function_lock":@[@3]};
 NSDictionary *snapshot=@{@"payload":payload,@"wallet":@5,@"mapping":SAOScoutNativeMapping(@[],server),@"identity":identity,@"backend_profile":server,@"preferences":@{@"OfflinePartyId":@2,@"tutorial_step_1":@9}};
 auto before=[NSJSONSerialization dataWithJSONObject:snapshot options:NSJSONWritingSortedKeys error:nil];
 auto resume=SAOMergeProfileResume(snapshot,server,identity,owner);require(resume!=nil);
 require([resume[@"payload"]isEqual:payload]&&[resume[@"preferences"]isEqual:snapshot[@"preferences"]]);
 require([resume[@"runtime_profile"][@"player"][@"rank"]isEqual:@2]&&[resume[@"runtime_profile"][@"inventory"][0][@"level"]isEqual:@3]);
 require([resume[@"backend_profile"]isEqual:server]&&[before isEqual:[NSJSONSerialization dataWithJSONObject:snapshot options:NSJSONWritingSortedKeys error:nil]]);
 auto topup=clone(server);topup[@"player"][@"diamonds"]=@10;
 require([SAOMergeProfileResume(snapshot,topup,identity,owner)[@"wallet"]isEqual:@10]);
 auto spent=clone(snapshot);spent[@"wallet"]=@3;
 require([SAOMergeProfileResume(spent,server,identity,owner)[@"wallet"]isEqual:@3]);
 require(SAOMergeProfileResume(spent,topup,identity,owner)==nil);
 auto renamed=clone(server);renamed[@"player"][@"display_name"]=@"Renamed";
 require([SAOMergeProfileResume(snapshot,renamed,identity,owner)[@"payload"][@"user"][@"info"][@"name"]isEqual:@"Renamed"]);
 auto changed=clone(server);changed[@"formation_revision"]=@2;require(SAOMergeProfileResume(snapshot,changed,identity,owner)==nil);
 auto rank=clone(server);rank[@"player"][@"rank"]=@5;require(SAOMergeProfileResume(snapshot,rank,identity,owner)==nil);
 auto other=clone(owner);other[@"player_id"]=@"33333333-3333-4333-8333-333333333333";require(SAOMergeProfileResume(snapshot,server,identity,other)==nil);
 auto wire=clone(identity);wire[@"native_user_id"]=@"123456790";require(SAOMergeProfileResume(snapshot,server,wire,owner)==nil);
 NSURL *directory=[[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES].URLByResolvingSymlinksInPath URLByAppendingPathComponent:NSUUID.UUID.UUIDString];
 NSURL *file=[directory URLByAppendingPathComponent:@"resume.json"];auto journal=[[SAOProfileResumeCheckpoint alloc]initWithURL:file];
 require([journal readOwner:owner enrollment:enrollment error:nil]==nil);
 require([journal writeSnapshot:snapshot owner:owner enrollment:enrollment error:nil]);
 require([[journal readOwner:owner enrollment:enrollment error:nil]isEqual:snapshot]);
 auto restarted=[[SAOProfileResumeCheckpoint alloc]initWithURL:file];require([[restarted readOwner:owner enrollment:enrollment error:nil]isEqual:snapshot]);
 require([restarted readOwner:other enrollment:enrollment error:nil]==nil);
 require([restarted readOwner:owner enrollment:@"another-enrollment" error:nil]==nil);
 require([journal invalidateOwner:owner enrollment:enrollment error:nil]);
 require([restarted readOwner:owner enrollment:enrollment error:nil]==nil);
 auto candidate=[restarted recoveryCandidateForOwner:owner enrollment:enrollment error:nil];
 require([candidate isEqual:snapshot]);
 require([restarted readOwner:owner enrollment:enrollment error:nil]==nil); // Reading never unquarantines.
 require([restarted recoveryCandidateForOwner:other enrollment:enrollment error:nil]==nil);
 require([restarted recoveryCandidateForOwner:owner enrollment:@"another-enrollment" error:nil]==nil);
 require([SAOMergeProfileResume(candidate,server,identity,owner)[@"payload"]isEqual:payload]);
 require(SAOMergeProfileResume(candidate,changed,identity,owner)==nil);
 require(SAOMergeProfileResume(candidate,server,wire,owner)==nil);
 require([journal writeSnapshot:snapshot owner:owner enrollment:enrollment error:nil]);
 require([[restarted readOwner:owner enrollment:enrollment error:nil]isEqual:snapshot]);
 require(![restarted writeSnapshot:snapshot owner:other enrollment:enrollment error:nil]);
 auto corrupt=clone([NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfURL:file]options:0 error:nil]);corrupt[@"snapshot"][@"wallet"]=@1000;
 [[NSJSONSerialization dataWithJSONObject:corrupt options:0 error:nil]writeToURL:file atomically:YES];
 require([restarted readOwner:owner enrollment:enrollment error:nil]==nil);
 require(![restarted writeSnapshot:snapshot owner:owner enrollment:enrollment error:nil]);
 require([restarted recoveryCandidateForOwner:owner enrollment:enrollment error:nil]==nil);
 printf("PASS: %u same-owner restart, formation2 preservation, local/cloud conflict, wallet no-regrant, integrity and quarantine recovery assertions.\n",checks);
}return 0;}
