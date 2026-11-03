#include "../native/GameplayData.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;static void need(bool b){if(!b){fprintf(stderr,"Gameplay check %u failed\n",checks+1);abort();}++checks;}
static NSMutableDictionary *copy(id r){return [NSJSONSerialization JSONObjectWithData:[NSJSONSerialization dataWithJSONObject:r options:0 error:nil]options:NSJSONReadingMutableContainers error:nil];}
int main(){@autoreleasepool{
 auto data=[NSData dataWithContentsOfFile:@"ios/tests/fixtures/gameplay-receipts.json"];need(data!=nil);
 NSDictionary *f=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil],*quest=f[@"quest"],*snapshot=f[@"snapshot"];
 need([f[@"synthetic"]isEqual:@YES]);need(SAOValidGameplayReceipt(quest,f[@"owner"]));need(!SAOValidGameplayReceipt(quest,@"foreign"));
 auto witness=SAOGameplayWitness(snapshot);need([witness isEqual:quest[@"before"]]);
 auto saved=copy(snapshot);auto after=SAOGameplayProjectCheckpoint(snapshot,quest,f[@"owner"]);need(after!=nil);need([snapshot isEqual:saved]);need([SAOGameplayWitness(after)isEqual:quest[@"after"]]);
 need([after[@"payload"][@"character"][0][@"level"]isEqual:@2]);need([after[@"payload"][@"user"][@"info"][@"gold"]isEqual:@1297]);
 for(NSString *key in @[@"preferences",@"formation"])need([after[key]isEqual:snapshot[key]]);
 for(NSString *key in @[@"party",@"extra_party",@"equipment",@"function_lock",@"title"])need([after[@"payload"][key]isEqual:snapshot[@"payload"][key]]);
 for(NSString *key in @[@"native_ability_values",@"native_active_skill_levels",@"sortie_status",@"slot_skill",@"content"])
  need([after[@"payload"][@"character"][0][key]isEqual:snapshot[@"payload"][@"character"][0][key]]);
 need([after[@"payload"][@"item"][0]isEqual:@{@"master_item_id":@1002,@"amount":@0}]);
 need([SAOGameplayProjectCheckpoint(after,quest,f[@"owner"])isEqual:after]);
 auto payload=SAOGameplayResourcePayload(quest);need(payload!=nil);need([payload[@"equipment"]count]==0);need([payload[@"gold"]isEqual:@1297]);need([payload[@"diamond"]isEqual:@125]);need([payload[@"received_gift_count"]isEqual:@0]);
 auto upgraded=SAOGameplayProjectCheckpoint(after,f[@"strengthen"],f[@"owner"]);need(upgraded!=nil);need([upgraded[@"payload"][@"equipment"][0][@"level"]isEqual:@2]);need([upgraded[@"payload"][@"equipment"][0][@"favorite"]isEqual:@YES]);need([upgraded[@"formation"]isEqual:snapshot[@"formation"]]);
 need([upgraded[@"payload"][@"user"][@"info"][@"gold"]isEqual:@947]);need([upgraded[@"payload"][@"character"]isEqual:after[@"payload"][@"character"]]);
 for(NSString *key in @[@"player_id",@"scope",@"policy",@"request_key"]){auto bad=copy(quest);bad[key]=@"foreign";need(!SAOValidGameplayReceipt(bad,f[@"owner"]));}
 auto moved=copy(snapshot);moved[@"formation"][@"formation_digest"]=[@"b" stringByPaddingToLength:64 withString:@"b" startingAtIndex:0];need(!SAOGameplayProjectCheckpoint(moved,quest,f[@"owner"]));
 auto changed=copy(quest);changed[@"after"][@"characters"][0][@"master_character_id"]=@35001;need(!SAOValidGameplayReceipt(changed,f[@"owner"]));
 changed=copy(quest);changed[@"after"][@"assignments"][0][@"equipment"][0]=@0;need(!SAOValidGameplayReceipt(changed,f[@"owner"]));
 changed=copy(quest);changed[@"after"][@"equipment"][0][@"favorite"]=@NO;need(!SAOValidGameplayReceipt(changed,f[@"owner"]));
 changed=copy(quest);changed[@"after"][@"characters"][0][@"level"]=@YES;need(!SAOValidGameplayReceipt(changed,f[@"owner"]));
 printf("PASS: %u gameplay owner, native receipt, restart projection and formation/metadata preservation assertions.\n",checks);
}return 0;}
