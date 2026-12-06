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
 auto staleWallet=clone(snapshot);staleWallet[@"wallet"]=@0;
 auto recoveredWallet=SAOMergeProfileResume(staleWallet,topup,identity,owner);
 require([recoveredWallet[@"wallet"]isEqual:@10]&&[recoveredWallet[@"payload"]isEqual:payload]);
 require([SAOMergeProfileResume(staleWallet,server,identity,owner)[@"wallet"]isEqual:@0]);
 auto invalidWallet=clone(topup);invalidWallet[@"player"][@"diamonds"]=@YES;
 require(SAOMergeProfileResume(staleWallet,invalidWallet,identity,owner)==nil);
 auto renamed=clone(server);renamed[@"player"][@"display_name"]=@"Renamed";
 require([SAOMergeProfileResume(snapshot,renamed,identity,owner)[@"payload"][@"user"][@"info"][@"name"]isEqual:@"Renamed"]);
 auto changed=clone(server);changed[@"formation_revision"]=@2;require(SAOMergeProfileResume(snapshot,changed,identity,owner)==nil);
 auto rank=clone(server);rank[@"player"][@"rank"]=@5;require(SAOMergeProfileResume(snapshot,rank,identity,owner)==nil);
 auto damaged=clone(snapshot);
 [damaged[@"payload"][@"user"][@"info"]addEntriesFromDictionary:@{
  @"name":@"Kirito",@"rank":@255,@"rank_point":@1,@"level_rank_point":@1,@"necessary_rank_point":@1,
  @"max_equipment_count":@1,@"gold":@100,@"main_title_id":@0,@"guild_id":@0}];
 damaged[@"payload"][@"title"]=@[@{@"id":@3,@"master_title_id":@402711,@"slot_id":@0}];
 auto saved=clone(server);
 [saved[@"player"]addEntriesFromDictionary:@{@"rank":@7,@"rank_exp":@2115,@"display_title_id":@402711}];
 saved[@"profile_recovery"]=@{@"guild_id":@1,@"gold":@4000,@"level_rank_point":@1980,@"necessary_rank_point":@2610};
 auto repaired=SAOMergeProfileResume(damaged,saved,identity,owner);
 NSDictionary *info=repaired[@"payload"][@"user"][@"info"];
 require([info[@"name"]isEqual:@"Hero"]&&[info[@"rank"]isEqual:@7]&&[info[@"rank_point"]isEqual:@2115]);
 require([info[@"main_title_id"]isEqual:@402711]&&[repaired[@"payload"][@"title"][0][@"slot_id"]isEqual:@1]);
 require([info[@"guild_id"]isEqual:@1]&&[info[@"gold"]isEqual:@4000]&&[info[@"max_equipment_count"]isEqual:@200]);
 require([info[@"level_rank_point"]isEqual:@1980]&&[info[@"necessary_rank_point"]isEqual:@2610]);
 require([repaired[@"wallet"]isEqual:damaged[@"wallet"]]&&[repaired[@"payload"][@"party"]isEqual:payload[@"party"]]&&
  [repaired[@"payload"][@"character"]isEqual:payload[@"character"]]&&[repaired[@"payload"][@"item"]isEqual:payload[@"item"]]);
 damaged[@"payload"][@"user"][@"info"][@"max_equipment_count"]=@200;
 require(SAOMergeProfileResume(damaged,saved,identity,owner)==nil);
 auto other=clone(owner);other[@"player_id"]=@"33333333-3333-4333-8333-333333333333";require(SAOMergeProfileResume(snapshot,server,identity,other)==nil);
 auto wire=clone(identity);wire[@"native_user_id"]=@"123456790";require(SAOMergeProfileResume(snapshot,server,wire,owner)==nil);
 // Regression: the failed Scout refreshed the native wallet before login.
 // Its checkpoint's previous backend snapshot was still at zero.
 NSString *formation=[@"a" stringByPaddingToLength:64 withString:@"a" startingAtIndex:0];
 auto checkpoint=clone(snapshot);checkpoint[@"wallet"]=@622;checkpoint[@"backend_profile"][@"player"][@"diamonds"]=@0;
 checkpoint[@"formation"]=@{@"formation_digest":formation};
 auto prior=clone(server);prior[@"player"][@"diamonds"]=@747;
 auto settled=clone(prior);settled[@"player"][@"diamonds"]=@622;
 [settled[@"inventory"]addObject:@{@"character_id":@16005,@"backend_owned_id":@90,@"copies":@11,@"level":@1,@"rarity":@6}];
 NSMutableArray *results=[NSMutableArray array];
 for(int copy=1;copy<=11;++copy)
  [results addObject:@{@"character_id":@16005,@"rarity":@6,@"copies":@(copy),@"is_new":@(copy==1),
    @"replace_item_id":copy==1?@0:@2501,@"replace_item_amount":copy==1?@0:@100}];
 NSDictionary *transaction=@{@"owner":uuid,@"phase":@"RECEIPT",@"formation_digest":formation,
  @"before":prior,@"native_before":checkpoint[@"mapping"],
  @"selection":@{@"owner":uuid,@"client_id":@1600000001,@"catalog_digest":formation,@"count":@11,@"cost":@125,
    @"pool":@[@{@"characterId":@16005,@"rarity":@6}]},
  @"receipt":@{@"draw_id":enrollment,@"banner_id":@"personal-client555",@"expected_catalog_digest":formation,
    @"scheduled_source_banner_id":@"personal-stepup-archive-21181-v3",@"scheduled_source_target_id":@21181,
    @"step_up":@{@"request":NSNull.null,@"step":@1,@"sequence":@1,@"revision":@1},@"cost":@125,@"balance":@622,@"results":results}};
 require(SAOMergeProfileResume(checkpoint,prior,identity,owner)==nil);
 require(SAOMergeProfileResume(checkpoint,settled,identity,owner)==nil);
 auto recovery=SAOMergeProfileResumeBeforeStepUp(checkpoint,settled,identity,owner,transaction);
 require([recovery[@"wallet"]isEqual:@622]&&[recovery[@"payload"]isEqual:payload]);
 require([recovery[@"backend_profile"][@"inventory"]isEqual:prior[@"inventory"]]);
 require([recovery[@"backend_profile"][@"party"]isEqual:settled[@"party"]]);
 checkpoint[@"wallet"]=@747;
 require([SAOMergeProfileResumeBeforeStepUp(checkpoint,settled,identity,owner,transaction)[@"wallet"]isEqual:@622]);
 checkpoint[@"wallet"]=@999;
 require(SAOMergeProfileResumeBeforeStepUp(checkpoint,settled,identity,owner,transaction)==nil);
 checkpoint[@"wallet"]=@622;
 auto tampered=clone(transaction);tampered[@"formation_digest"]=@"wrong";
 require(SAOMergeProfileResumeBeforeStepUp(checkpoint,settled,identity,owner,tampered)==nil);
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
