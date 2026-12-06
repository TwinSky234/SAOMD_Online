#include "../native/FreshOwnedProfileData.hpp"
#include "../native/StartupIntroRoute.hpp"
#include "../native/CompletedScoutGuide.hpp"
#include "../native/CompletedNativeGuides.hpp"
#import "../backend/SAOFreshOwnedImportJournal.h"
#include <cstdio>
#include <cstdlib>
#include <stdexcept>
static unsigned checks;static void require(bool ok){if(!ok)std::abort();++checks;}
template<class F>void reject(F f){bool rejected=false;try{f();}catch(...){rejected=true;}require(rejected);}
int main(){@autoreleasepool{
 NSString *uuid=@"11111111-1111-4111-8111-111111111111",*code=@"SAO-0123456789ABCDEF0123",*enrollment=@"22222222-2222-4222-8222-222222222222";
 NSDictionary *owner=@{@"player_id":uuid,@"player_code":code};
 NSDictionary *nativeGuideState=@{@"owner":uuid,@"phase":@"ACCOUNT_BOUND",@"original_flow_revision":@1,@"original_registration":owner,@"tutorial_ids":@[],@"tutorial_progress":@[]};
 NSMutableArray *pendingGuides=[NSMutableArray array];NSMutableDictionary *clearedFlags=[NSMutableDictionary dictionary];
 for(unsigned type=1;type<=19;++type){
  [pendingGuides addObject:@{@"tutorial_type":@(type),@"tutorial_version":@1,@"step":@0,@"clear_state":@0}];
  clearedFlags[[NSString stringWithFormat:@"tutorial_clear_state_%u",type]]=@YES;
 }
 NSMutableDictionary *nativeGuides=[nativeGuideState mutableCopy];nativeGuides[@"tutorial_progress"]=pendingGuides;
 NSArray *repairs=SAOCompletedNativeGuides(nativeGuides,uuid,clearedFlags);require(repairs.count==17);
 for(NSDictionary *row in repairs){require(![row[@"tutorial_type"]isEqual:@3]&&![row[@"tutorial_type"]isEqual:@15]);
  require([row[@"step"]isEqual:SAOOriginalGuideFinalStep([row[@"tutorial_type"]unsignedIntValue])]);}
 require(SAOCompletedNativeGuides(nativeGuideState,uuid,clearedFlags).count==0); // flags cannot invent starts
 require(SAOCompletedNativeGuides(nativeGuides,@"foreign",clearedFlags).count==0);
 require(SAOCompletedNativeGuides(nativeGuides,uuid,@{}).count==0);
 auto pendingNine=@{@"tutorial_type":@9,@"tutorial_version":@1,@"step":@0,@"clear_state":@0};
 nativeGuides[@"tutorial_progress"]=@[pendingNine];
 require(SAOCompletedNativeGuides(nativeGuides,uuid,@{@"tutorial_clear_state_9":@NO}).count==0);
 require(SAOCompletedNativeGuides(nativeGuides,uuid,@{@"tutorial_clear_state_9":@1}).count==0);
 require(SAOCompletedNativeGuides(nativeGuides,uuid,clearedFlags).count==1);
 nativeGuides[@"tutorial_progress"]=@[pendingNine,pendingNine];require(SAOCompletedNativeGuides(nativeGuides,uuid,clearedFlags).count==0);
 for(NSDictionary *change in @[@{@"tutorial_version":@2},@{@"step":@5},@{@"step":@YES},@{@"clear_state":@1},@{@"tutorial_type":@20}]){
  auto row=[pendingNine mutableCopy];[row addEntriesFromDictionary:change];nativeGuides[@"tutorial_progress"]=@[row];
  require(SAOCompletedNativeGuides(nativeGuides,uuid,clearedFlags).count==0);
 }
 NSDictionary *unbound=@{@"phase":@"OBSERVED",@"original_flow_revision":@1,@"enrollment":enrollment};
 require(SAOOriginalIntroBeforeRegistration(unbound,nil,enrollment,true));
 require(!SAOOriginalIntroBeforeRegistration(unbound,owner,enrollment,true));
 require(!SAOOriginalIntroBeforeRegistration(unbound,nil,@"foreign",true));
 require(!SAOOriginalIntroBeforeRegistration(unbound,nil,enrollment,false));
 for(NSDictionary *change in @[@{@"original_flow_revision":@0},@{@"owner":uuid},@{@"original_registration":owner},@{@"phase":@"ACCOUNT_BOUND"},@{@"phase":@"COMPLETE"}]){
  auto rejected=[unbound mutableCopy];[rejected addEntriesFromDictionary:change];
  require(!SAOOriginalIntroBeforeRegistration(rejected,nil,enrollment,true));
 }
 auto requested=[unbound mutableCopy];requested[@"phase"]=@"CREDENTIAL_WRITTEN";
 require(SAOOriginalIntroBeforeRegistration(requested,nil,enrollment,true));
 NSDictionary *introEnrollment=@{@"owner":uuid,@"enrollment":enrollment,@"phase":@"ACCOUNT_BOUND",@"original_flow_revision":@1,@"original_registration":owner};
 require(SAOOriginalIntroAdmission(introEnrollment,owner,enrollment,@{},true));
 require(SAOOriginalNameResourcesRequired(introEnrollment,owner,enrollment,12,true));
 for(unsigned phase=0;phase<32;++phase)if(phase!=12)require(!SAOOriginalNameResourcesRequired(introEnrollment,owner,enrollment,phase,true));
 require(!SAOOriginalNameResourcesRequired(introEnrollment,owner,enrollment,12,false));
 require(!SAOOriginalNameResourcesRequired(introEnrollment,owner,@"foreign",12,true));
 require(!SAOOriginalNameResourcesRequired(introEnrollment,@{@"player_id":uuid,@"player_code":@"different"},enrollment,12,true));
 auto completeIntro=[introEnrollment mutableCopy];completeIntro[@"phase"]=@"COMPLETE";
 require(!SAOOriginalNameResourcesRequired(completeIntro,owner,enrollment,12,true));
 require(!SAOOriginalIntroAdmission(introEnrollment,owner,enrollment,@{},false));
 require(!SAOOriginalIntroAdmission(introEnrollment,owner,@"foreign",@{},true));
 require(!SAOOriginalIntroAdmission(introEnrollment,@{@"player_id":uuid,@"player_code":@"different"},enrollment,@{},true));
 require(!SAOOriginalIntroAdmission(introEnrollment,owner,enrollment,@{@"tutorial_clear_state_1":@YES,@"tutorial_clear_state_2":@YES},true));
 NSDictionary *guideState=@{@"owner":uuid,@"phase":@"ACCOUNT_BOUND",@"original_flow_revision":@1,@"original_registration":owner,
  @"tutorial_progress":@[@{@"tutorial_type":@3,@"tutorial_version":@1,@"step":@0,@"clear_state":@0}]};
 NSDictionary *guidePreferences=@{@"tutorial_clear_state_3":@YES,@"tutorial_step_3":@1};
 NSDictionary *guideReceipt=@{@"player_id":uuid,@"master_id":@25001,@"backend_owned_id":@42};
 NSDictionary *deliveredGuide=@{@"owner":uuid,@"phase":@"DELIVERED",@"receipt":guideReceipt,
  @"formation_digest":@"old-formation-before-the-party-guide",@"native_after":@[@{@"native_user_id":@2,@"character_id":@25001,@"backend_owned_id":@42}]};
 NSArray *guideRoster=@[@{@"native_user_id":@1,@"character_id":@11001},@{@"native_user_id":@2,@"character_id":@25001}];
 require([SAOCompletedScoutGuide(guideState,uuid,guidePreferences,deliveredGuide,guideRoster)isEqual:
  @{@"tutorial_type":@3,@"tutorial_version":@1,@"step":@1,@"clear_state":@1}]);
 require(!SAOCompletedScoutGuide(guideState,uuid,@{@"tutorial_clear_state_3":@NO,@"tutorial_step_3":@1},deliveredGuide,guideRoster));
 require(!SAOCompletedScoutGuide(guideState,uuid,@{@"tutorial_clear_state_3":@1,@"tutorial_step_3":@1},deliveredGuide,guideRoster));
 require(!SAOCompletedScoutGuide(guideState,uuid,@{@"tutorial_clear_state_3":@YES,@"tutorial_step_3":@0},deliveredGuide,guideRoster));
 require(!SAOCompletedScoutGuide(guideState,@"foreign",guidePreferences,deliveredGuide,guideRoster));
 require(!SAOCompletedScoutGuide(guideState,uuid,guidePreferences,deliveredGuide,@[]));
 auto wrongGuide=[deliveredGuide mutableCopy];wrongGuide[@"phase"]=@"RECEIPT";
 require(!SAOCompletedScoutGuide(guideState,uuid,guidePreferences,wrongGuide,guideRoster));
 wrongGuide=[deliveredGuide mutableCopy];wrongGuide[@"owner"]=@"foreign";
 require(!SAOCompletedScoutGuide(guideState,uuid,guidePreferences,wrongGuide,guideRoster));
 auto completedGuide=[guideState mutableCopy];completedGuide[@"tutorial_progress"]=@[@{@"tutorial_type":@3,@"tutorial_version":@1,@"step":@1,@"clear_state":@1}];
 require(!SAOCompletedScoutGuide(completedGuide,uuid,guidePreferences,deliveredGuide,guideRoster));
 NSDictionary *startup=@{@"phase":@"ACCOUNT_BOUND",@"original_flow_revision":@1,@"original_registration":owner};
 require(SAOOriginalIntroPending(startup,uuid,@{}));
 require(SAOOriginalIntroPending(startup,uuid,@{@"tutorial_clear_state_1":@YES,@"tutorial_clear_state_2":@NO}));
 require(!SAOOriginalIntroPending(startup,uuid,@{@"tutorial_clear_state_1":@YES,@"tutorial_clear_state_2":@YES}));
 require(!SAOOriginalIntroPending(startup,@"foreign",@{}));
 require(!SAOOriginalIntroPending(@{@"phase":@"COMPLETE",@"original_flow_revision":@1,@"original_registration":owner},uuid,@{}));
 require(!SAOOriginalIntroPending(startup,uuid,@{@"tutorial_clear_state_1":@1}));
 auto named=[startup mutableCopy];named[@"verified_name"]=@"New Hero";
 require(!SAOOriginalIntroPending(named,uuid,@{@"tutorial_clear_state_2":@YES}));
 require(SAOOriginalIntroPending(named,uuid,@{@"tutorial_clear_state_2":@NO}));
 NSDictionary *identity=@{@"version":@1,@"build":@555,@"scope":@"registered-multiplayer-identity",@"complete":@YES,@"player_id":uuid,@"player_code":code,@"native_user_id":@"123456789"};
 NSDictionary *profile=@{@"version":@1,@"build":@555,@"scope":@"registered-owned-profile",@"complete":@YES,@"formation_revision":@1,
  @"player":@{@"id":uuid,@"player_code":code,@"display_name":@"New Hero",@"rank":@1,@"rank_exp":@0,@"diamonds":@0},
  @"favorite_character_id":@11001,@"inventory":@[@{@"character_id":@11001,@"backend_owned_id":@77,@"copies":@1,@"level":@1,@"rarity":@1}],
  @"party":@[@{@"slot":@1,@"character_id":@11001,@"backend_owned_id":@77}]};
 NSData *original=[NSJSONSerialization dataWithJSONObject:profile options:NSJSONWritingSortedKeys error:nil];
 auto payload=SAOFreshOwnedProfileData(profile,identity,owner);require(payload.count==8&&[payload[@"character"][0][@"master_character_id"]isEqual:@11001]);
 require([payload[@"user"][@"info"][@"id"]isEqual:@123456789]&&[payload[@"party"][0][@"party_id"]isEqual:@1]);
 require([payload[@"user"][@"info"][@"max_equipment_count"]isEqual:@200]);
 for(NSString *key in @[@"extra_party",@"title",@"equipment",@"item",@"function_lock"])require([payload[key]count]==0);
 for(NSString *field in @[@"rank",@"rank_exp",@"diamonds"]){
  auto bad=[profile mutableCopy];auto player=[profile[@"player"]mutableCopy];player[field]=@5;bad[@"player"]=player;
  reject([&]{SAOFreshOwnedProfileData(bad,identity,owner);});
 }
 for(NSString *field in @[@"level",@"copies",@"character_id",@"rarity"]){
  auto bad=[profile mutableCopy];auto row=[profile[@"inventory"][0]mutableCopy];row[field]=@5;bad[@"inventory"]=@[row];
  reject([&]{SAOFreshOwnedProfileData(bad,identity,owner);});
 }
 auto changed=[profile mutableCopy];changed[@"formation_revision"]=@2;reject([&]{SAOFreshOwnedProfileData(changed,identity,owner);});
 require([original isEqual:[NSJSONSerialization dataWithJSONObject:profile options:NSJSONWritingSortedKeys error:nil]]);
 NSURL *directory=[[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES].URLByResolvingSymlinksInPath URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
 NSURL *file=[directory URLByAppendingPathComponent:@"first-import.json"];
 auto journal=[[SAOFreshOwnedImportJournal alloc]initWithURL:file error:nil];require(journal&&journal.phase==nil);
 require([journal prepareOwner:owner enrollment:enrollment identity:identity payload:payload error:nil]);
 require([journal prepareOwner:owner enrollment:enrollment identity:identity payload:payload error:nil]);
 auto stale=[[SAOFreshOwnedImportJournal alloc]initWithURL:file error:nil];
 require([journal beginDeliveryForOwner:owner enrollment:enrollment error:nil]);
 require(![stale beginDeliveryForOwner:owner enrollment:enrollment error:nil]);
 NSData *importing=[NSData dataWithContentsOfURL:file];
 auto restart=[[SAOFreshOwnedImportJournal alloc]initWithURL:file error:nil];require([restart.phase isEqual:@"IMPORTING"]);
 require(![restart prepareOwner:owner enrollment:enrollment identity:identity payload:payload error:nil]);
 require([importing isEqual:[NSData dataWithContentsOfURL:file]]);
 require(![restart deliveredForOwner:owner enrollment:@"33333333-3333-4333-8333-333333333333" error:nil]);
 require([restart deliveredForOwner:owner enrollment:enrollment error:nil]);
 auto consumed=[[SAOFreshOwnedImportJournal alloc]initWithURL:file error:nil];require([consumed.phase isEqual:@"DELIVERED"]);
 require(![consumed prepareOwner:owner enrollment:enrollment identity:identity payload:payload error:nil]);
 require(![consumed beginDeliveryForOwner:owner enrollment:enrollment error:nil]);
 auto unsafe=[payload mutableCopy];[unsafe removeObjectForKey:@"item"];
 auto another=[[SAOFreshOwnedImportJournal alloc]initWithURL:[directory URLByAppendingPathComponent:@"invalid.json"] error:nil];
 require(![another prepareOwner:owner enrollment:enrollment identity:identity payload:unsafe error:nil]);
 [@"corrupt" writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:nil];
 require([[SAOFreshOwnedImportJournal alloc]initWithURL:file error:nil]==nil);
 require([[NSString stringWithContentsOfURL:file encoding:NSUTF8StringEncoding error:nil]isEqual:@"corrupt"]);
 std::printf("PASS: %u pristine starter, consumed-import replay rejection, durable ordering, stale writer and existing-profile isolation assertions.\n",checks);
}return 0;}
