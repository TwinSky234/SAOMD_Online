#include "../native/OwnedCheckpointData.hpp"
#import "../backend/SAOProfileResumeCheckpoint.h"
#include <cstdio>
#include <cstdlib>
static unsigned checks;static void require(bool ok){if(!ok){fprintf(stderr,"FAIL checkpoint data %u\n",checks+1);abort();}++checks;}
static NSMutableDictionary *clone(NSDictionary *v){return [NSJSONSerialization JSONObjectWithData:[NSJSONSerialization dataWithJSONObject:v options:0 error:nil]options:NSJSONReadingMutableContainers error:nil];}
int main(){@autoreleasepool{
 NSString *uuid=@"11111111-1111-4111-8111-111111111111",*code=@"SAO-0123456789ABCDEF0123",*enrollment=@"22222222-2222-4222-8222-222222222222";
 NSDictionary *owner=@{@"player_id":uuid,@"player_code":code};
 NSDictionary *identity=@{@"version":@1,@"build":@555,@"scope":@"registered-multiplayer-identity",@"complete":@YES,@"player_id":uuid,@"player_code":code,@"native_user_id":@"123456789"};
 NSDictionary *profile=@{@"version":@1,@"build":@555,@"scope":@"registered-owned-profile",@"complete":@YES,@"formation_revision":@1,
  @"player":@{@"id":uuid,@"player_code":code,@"display_name":@"Hero",@"rank":@1,@"rank_exp":@0,@"diamonds":@0},
  @"favorite_character_id":@11001,@"inventory":@[@{@"character_id":@11001,@"backend_owned_id":@77,@"copies":@1,@"level":@1,@"rarity":@1}],
  @"party":@[@{@"slot":@1,@"character_id":@11001,@"backend_owned_id":@77}]};
 NSDictionary *formation=@{@"native_owner":@"123456789",@"selected_formation":@2,@"formations":@[@{@"id":@1,@"characters":@[@1,@0,@0]},@{@"id":@2,@"characters":@[@1,@0,@0]}]};
 NSDictionary *binding=@{@"identity":identity,@"native_mapping":SAOScoutNativeMapping(@[],profile),@"owned_profile":profile,@"backend_profile":profile};
 NSDictionary *native=@{@"payload":@{@"user":@{@"info":@{@"id":@123456789,@"name":@"Saved Hero",@"rank":@3,@"rank_point":@99,@"current_party_id":@2,@"guild_id":@(0x123456789abcdefULL)}},
  @"character":@[@{@"id":@1,@"master_character_id":@11001,@"user_id":@123456789,@"level":@4,@"active_skill":@[@{@"level":@2}]}],
  @"party":formation[@"formations"],@"equipment":@[@{@"id":@7,@"level":@9}],@"item":@[@{@"master_item_id":@30001,@"amount":@0}],@"title":@[@{@"id":@4}],@"function_lock":@[@3]},
  @"wallet":@0,@"preferences":@{@"OfflinePartyId":@2,@"register_user":@1,@"tutorial_step_1":@9},@"formation":formation};
 unsigned step=999;auto ready=SAOPrepareOwnedCheckpoint(native,binding,owner,&step);
 require(ready&&step==0);require([ready[@"payload"]isEqual:native[@"payload"]]);
 require([ready[@"formation"]isEqual:formation]&&[ready[@"preferences"]isEqual:native[@"preferences"]]);
 require([ready[@"backend_profile"]isEqual:profile]&&[ready[@"mapping"]isEqual:binding[@"native_mapping"]]);
 require([native count]==4&&native[@"identity"]==nil); // immutable input, no account/formation rewrite
 auto bad=clone(native);bad[@"payload"][@"user"][@"info"][@"id"]=@987654321;
 require(!SAOPrepareOwnedCheckpoint(bad,binding,owner,&step)&&step==962);
 for(NSString *field in @[@"OfflinePartyId",@"register_user"]){auto b=clone(native);b[@"preferences"][field]=@1;
  if([field isEqual:@"OfflinePartyId"])require(!SAOPrepareOwnedCheckpoint(b,binding,owner,&step)&&step==964);
  else require(SAOPrepareOwnedCheckpoint(b,binding,owner)!=nil);}
 bad=clone(native);bad[@"wallet"]=@YES;require(!SAOPrepareOwnedCheckpoint(bad,binding,owner,&step)&&step==964);
 bad=clone(native);bad[@"payload"][@"character"][0][@"user_id"]=@1;require(!SAOPrepareOwnedCheckpoint(bad,binding,owner,&step)&&step==965);
 bad=clone(native);[bad[@"payload"][@"character"]addObject:bad[@"payload"][@"character"][0]];require(!SAOPrepareOwnedCheckpoint(bad,binding,owner));
 bad=clone(native);bad[@"payload"][@"character"]=@[];require(!SAOPrepareOwnedCheckpoint(bad,binding,owner));
 auto foreign=clone(binding);foreign[@"identity"][@"native_user_id"]=@"987654321";require(!SAOPrepareOwnedCheckpoint(native,foreign,owner));
 NSURL *file=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:[NSUUID.UUID.UUIDString stringByAppendingString:@".json"]]];
 auto journal=[[SAOProfileResumeCheckpoint alloc]initWithURL:file];require([journal writeSnapshot:ready owner:owner enrollment:enrollment error:nil]);
 auto reopened=[[SAOProfileResumeCheckpoint alloc]initWithURL:file];require([[reopened readOwner:owner enrollment:enrollment error:nil]isEqual:ready]);
 require([reopened readOwner:owner enrollment:@"33333333-3333-4333-8333-333333333333" error:nil]==nil);
 require([SAOMergeProfileResume(ready,profile,identity,owner)[@"payload"]isEqual:native[@"payload"]]);
 printf("PASS: %u verified checkpoint DTO, stable mapping, formation2, native metadata, zero items, wallet, disk restart and foreign-owner rejection assertions.\n",checks);
}return 0;}
