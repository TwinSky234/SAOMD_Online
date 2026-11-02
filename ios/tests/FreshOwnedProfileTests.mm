#include "../native/FreshOwnedProfileData.hpp"
#include "../native/StartupIntroRoute.hpp"
#import "../backend/SAOFreshOwnedImportJournal.h"
#include <cstdio>
#include <cstdlib>
#include <stdexcept>
static unsigned checks;static void require(bool ok){if(!ok)std::abort();++checks;}
template<class F>void reject(F f){bool rejected=false;try{f();}catch(...){rejected=true;}require(rejected);}
int main(){@autoreleasepool{
 NSString *uuid=@"11111111-1111-4111-8111-111111111111",*code=@"SAO-0123456789ABCDEF0123",*enrollment=@"22222222-2222-4222-8222-222222222222";
 NSDictionary *owner=@{@"player_id":uuid,@"player_code":code};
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
