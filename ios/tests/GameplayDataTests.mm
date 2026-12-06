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
 auto staleQuest=copy(quest);staleQuest[@"before"][@"diamond"]=@0;staleQuest[@"request"][@"before"][@"diamond"]=@0;
 need(SAOValidGameplayReceipt(staleQuest,f[@"owner"]));need(SAOGameplayMatchesBefore(witness,staleQuest));
 need([SAOGameplayProjectCheckpoint(snapshot,staleQuest,f[@"owner"])isEqual:after]);
 auto newerWallet=copy(snapshot);newerWallet[@"wallet"]=@126;need(!SAOGameplayProjectCheckpoint(newerWallet,staleQuest,f[@"owner"]));
 auto changedInventory=copy(snapshot);changedInventory[@"payload"][@"item"][0][@"amount"]=@1;
 need(!SAOGameplayProjectCheckpoint(changedInventory,staleQuest,f[@"owner"]));
 auto contaminated=copy(snapshot);
 NSDictionary *foreignKey=@{@"master_item_id":@50004,@"amount":@1000};
 [contaminated[@"payload"][@"item"]addObject:foreignKey];
 auto reconciledQuest=copy(quest);
 reconciledQuest[@"before"]=SAOGameplayWitness(contaminated);
 reconciledQuest[@"request"][@"before"]=reconciledQuest[@"before"];
 need(!SAOValidGameplayReceipt(reconciledQuest,f[@"owner"]));
 NSDictionary *savedPotion=@{@"master_item_id":@3001,@"amount":@1};
 reconciledQuest[@"reconciled_items"]=@[quest[@"before"][@"items"][0],savedPotion];
 [reconciledQuest[@"after"][@"items"]addObject:savedPotion];
 need(SAOValidGameplayReceipt(reconciledQuest,f[@"owner"]));
 auto repaired=SAOGameplayProjectCheckpoint(contaminated,reconciledQuest,f[@"owner"]);
 need([SAOGameplayWitness(repaired)isEqual:reconciledQuest[@"after"]]);
 need([repaired[@"formation"]isEqual:snapshot[@"formation"]]);
 need(![repaired[@"payload"][@"item"]containsObject:foreignKey]);
 need([SAOGameplayProjectCheckpoint(repaired,reconciledQuest,f[@"owner"])isEqual:repaired]);
 auto refreshed=copy(snapshot);[refreshed[@"payload"][@"item"]addObject:savedPotion];
 NSDictionary *emptyKey=@{@"master_item_id":@50004,@"amount":@0};
 [refreshed[@"payload"][@"item"]addObject:emptyKey];
 auto repairedRefreshed=SAOGameplayProjectCheckpoint(refreshed,reconciledQuest,f[@"owner"]);
 need([SAOGameplayWitness(repairedRefreshed)isEqual:reconciledQuest[@"after"]]);
 need([repairedRefreshed[@"payload"][@"item"]containsObject:emptyKey]);
 auto mixed=copy(contaminated);[mixed[@"payload"][@"item"]addObject:savedPotion];
 need(!SAOGameplayProjectCheckpoint(mixed,reconciledQuest,f[@"owner"]));
 auto corruptReconcile=copy(reconciledQuest);[corruptReconcile[@"after"][@"items"]removeLastObject];
 need(!SAOValidGameplayReceipt(corruptReconcile,f[@"owner"]));
 for(NSArray *invalidBaseline in @[@[savedPotion,savedPotion],@[savedPotion,quest[@"before"][@"items"][0]],@[emptyKey]]){
  corruptReconcile=copy(reconciledQuest);corruptReconcile[@"reconciled_items"]=invalidBaseline;
  need(!SAOValidGameplayReceipt(corruptReconcile,f[@"owner"]));
 }
 auto unnecessary=copy(quest);unnecessary[@"reconciled_items"]=quest[@"before"][@"items"];
 need(!SAOValidGameplayReceipt(unnecessary,f[@"owner"]));
 auto payload=SAOGameplayResourcePayload(quest);need(payload!=nil);need([payload[@"equipment"]count]==0);need([payload[@"gold"]isEqual:@1297]);need([payload[@"diamond"]isEqual:@125]);need([payload[@"received_gift_count"]isEqual:@0]);
  auto crystalSnapshot=copy(snapshot);
  [crystalSnapshot[@"payload"][@"item"]addObject:@{@"master_item_id":@30125,@"amount":@10}];
  auto weaponCrystal=copy(quest);
  weaponCrystal[@"operation"]=@"weapon-crystal";
  weaponCrystal[@"before"]=SAOGameplayWitness(crystalSnapshot);
  weaponCrystal[@"after"]=copy(weaponCrystal[@"before"]);
  [weaponCrystal[@"after"][@"items"]removeLastObject];
  [weaponCrystal[@"after"][@"equipment"]addObject:@{@"id":@30000,@"master_equipment_id":@1102134,@"level":@1,@"favorite":@NO}];
  weaponCrystal[@"request"]=@{@"version":@1,@"request_key":weaponCrystal[@"request_key"],@"operation":@"weapon-crystal",
   @"before":weaponCrystal[@"before"],@"selection":@{@"event_id":@423801,@"pack_id":@"ranking-423801",
    @"revision":@1,@"offer_id":@"weapon-crystal",@"master_equipment_id":@1102134}};
  weaponCrystal[@"awards"]=@{@"weapon_crystal":@{@"item_id":@30125,@"cost":@10,@"master_equipment_id":@1102134,@"native_id":@30000}};
  auto weaponProjected=SAOGameplayProjectCheckpoint(crystalSnapshot,weaponCrystal,f[@"owner"]);
  need([SAOGameplayWitness(weaponProjected)isEqual:weaponCrystal[@"after"]]);
  need([weaponProjected[@"formation"]isEqual:crystalSnapshot[@"formation"]]);
  need([SAOGameplayResourcePayload(weaponCrystal)[@"equipment"]count]==1);
  auto wrongCrystal=copy(weaponCrystal);
  wrongCrystal[@"request"][@"selection"][@"master_equipment_id"]=@1400804;
  need(!SAOValidGameplayReceipt(wrongCrystal,f[@"owner"]));
 auto run=quest[@"request_key"];
 NSArray *boxes=@[@{@"offset":@0,@"master_reward_group_id":@10103,@"content_id":@1010301,@"item_id":@1001,@"amount":@3},
                  @{@"offset":@1,@"master_reward_group_id":@10203,@"content_id":@1020301,@"item_id":@1002,@"amount":@3},
                  @{@"offset":@2,@"master_reward_group_id":@13103,@"content_id":@1310301,@"item_id":@3001,@"amount":@3}];
 auto offer=[@{@"version":@1,@"build":@555,@"scope":@"registered-quest-treasure",@"player_id":f[@"owner"],
   @"run_id":run,@"clear_rank":@1,@"free_open_count":@1,@"pay_open_count":@0,@"opened":NSNull.null,@"boxes":boxes}mutableCopy];
 need(SAOValidTreasureOffer(offer,f[@"owner"],run));need(!SAOValidTreasureOffer(offer,@"foreign",run));
 offer[@"opened"]=boxes[2];need(!SAOValidTreasureOffer(offer,f[@"owner"],run));
 offer[@"free_open_count"]=@0;need(SAOValidTreasureOffer(offer,f[@"owner"],run));
 auto treasure=copy(quest);treasure[@"operation"]=@"treasure";treasure[@"request_key"]=@"00000000-0000-4000-8000-000000000003";
 treasure[@"before"]=SAOGameplayWitness(after);treasure[@"after"]=copy(treasure[@"before"]);
 [treasure[@"after"][@"items"]addObject:@{@"master_item_id":@3001,@"amount":@3}];
 treasure[@"request"]=@{@"version":@1,@"request_key":treasure[@"request_key"],@"operation":@"treasure",
   @"before":treasure[@"before"],@"selection":@{@"run_id":run,@"offset":@2}};
 treasure[@"awards"]=@{@"treasure":boxes[2]};
 auto chest=SAOGameplayProjectCheckpoint(after,treasure,f[@"owner"]);need(chest!=nil);
 need([chest[@"formation"]isEqual:after[@"formation"]]);
 need([SAOGameplayProjectCheckpoint(chest,treasure,f[@"owner"])isEqual:chest]);
 auto invalidChest=copy(treasure);invalidChest[@"request"][@"selection"][@"offset"]=@1;
 need(!SAOValidGameplayReceipt(invalidChest,f[@"owner"]));
 invalidChest=copy(treasure);invalidChest[@"after"][@"gold"]=@1298;
 need(!SAOValidGameplayReceipt(invalidChest,f[@"owner"]));
 auto upgraded=SAOGameplayProjectCheckpoint(after,f[@"strengthen"],f[@"owner"]);need(upgraded!=nil);need([upgraded[@"payload"][@"equipment"][0][@"level"]isEqual:@2]);need([upgraded[@"payload"][@"equipment"][0][@"favorite"]isEqual:@YES]);need([upgraded[@"formation"]isEqual:snapshot[@"formation"]]);
 auto staleSpend=copy(after);staleSpend[@"wallet"]=@0;need(!SAOGameplayProjectCheckpoint(staleSpend,f[@"strengthen"],f[@"owner"]));
 need([upgraded[@"payload"][@"user"][@"info"][@"gold"]isEqual:@947]);need([upgraded[@"payload"][@"character"]isEqual:after[@"payload"][@"character"]]);
 auto saleSnapshot=copy(snapshot);auto extra=copy(saleSnapshot[@"payload"][@"equipment"][0]);extra[@"id"]=@900;extra[@"favorite"]=@NO;
 [saleSnapshot[@"payload"][@"equipment"]addObject:extra];
 auto saleBefore=SAOGameplayWitness(saleSnapshot);auto sale=copy(quest);sale[@"operation"]=@"sell-equipment";
 sale[@"before"]=saleBefore;sale[@"after"]=copy(witness);sale[@"after"][@"gold"]=@1146;
 sale[@"request"]=@{@"version":@1,@"request_key":sale[@"request_key"],@"operation":@"sell-equipment",@"before":saleBefore,@"selection":@{@"equipment_ids":@[@900]}};
 sale[@"native"]=@{@"sold":@[@"900"],@"totalGold":@146};
 auto sold=SAOGameplayProjectCheckpoint(saleSnapshot,sale,f[@"owner"]);
 need(sold!=nil);need([SAOGameplayWitness(sold)isEqual:sale[@"after"]]);need([sold[@"formation"]isEqual:saleSnapshot[@"formation"]]);
 need([SAOGameplayProjectCheckpoint(sold,sale,f[@"owner"])isEqual:sold]);
 auto wrongSale=copy(sale);wrongSale[@"native"][@"sold"]=@[@"901"];need(!SAOValidGameplayReceipt(wrongSale,f[@"owner"]));
 wrongSale=copy(sale);wrongSale[@"native"][@"totalGold"]=@147;need(!SAOValidGameplayReceipt(wrongSale,f[@"owner"]));
 auto evolutionSnapshot=copy(saleSnapshot);
 evolutionSnapshot[@"payload"][@"equipment"][0][@"level"]=@10;
 evolutionSnapshot[@"payload"][@"user"][@"info"][@"gold"]=@5000;
 auto evolutionBefore=SAOGameplayWitness(evolutionSnapshot);auto evolution=copy(sale);evolution[@"operation"]=@"evolve-equipment";
 evolution[@"before"]=evolutionBefore;evolution[@"after"]=copy(evolutionBefore);
 auto base=evolutionBefore[@"equipment"][0][@"id"];
 evolution[@"after"][@"equipment"][0][@"master_equipment_id"]=@1100022;evolution[@"after"][@"equipment"][0][@"level"]=@1;
 [evolution[@"after"][@"equipment"]removeLastObject];evolution[@"after"][@"gold"]=@680;
 evolution[@"request"]=@{@"version":@1,@"request_key":evolution[@"request_key"],@"operation":@"evolve-equipment",@"before":evolutionBefore,
  @"selection":@{@"equipment_id":base,@"material_equipment":@[@900],@"material_item":@[],@"use_diamond":@NO}};
 evolution[@"native"]=@{@"gold_cost":@4320};evolution[@"awards"]=@{@"equipment_id":base,@"master_equipment_id":@1100022};
 auto evolved=SAOGameplayProjectCheckpoint(evolutionSnapshot,evolution,f[@"owner"]);need(evolved!=nil);
 need([SAOGameplayWitness(evolved)isEqual:evolution[@"after"]]);need([evolved[@"formation"]isEqual:evolutionSnapshot[@"formation"]]);
 need([SAOGameplayProjectCheckpoint(evolved,evolution,f[@"owner"])isEqual:evolved]);
 auto badEvolution=copy(evolution);badEvolution[@"after"][@"equipment"][0][@"favorite"]=@NO;need(!SAOValidGameplayReceipt(badEvolution,f[@"owner"]));
 NSArray *savedMaterials=@[@{@"master_item_id":@1001,@"amount":@92},@{@"master_item_id":@50004,@"amount":@1000}];
 NSArray *incompleteMaterials=@[savedMaterials[1],@{@"master_item_id":@3001,@"amount":@0}];
 auto recoveredMaterials=SAOGameplayMaterialRecovery(incompleteMaterials,savedMaterials);
 need([recoveredMaterials isEqual:@[incompleteMaterials[0],incompleteMaterials[1],savedMaterials[0]]]);
 need([SAOGameplayMaterialRecovery(recoveredMaterials,savedMaterials)isEqual:recoveredMaterials]);
 need(!SAOGameplayMaterialRecovery(@[@{@"master_item_id":@1001,@"amount":@93}],savedMaterials));
 need(!SAOGameplayMaterialRecovery(@[savedMaterials[0],savedMaterials[0]],savedMaterials));
 for(NSString *key in @[@"player_id",@"scope",@"policy",@"request_key"]){auto bad=copy(quest);bad[key]=@"foreign";need(!SAOValidGameplayReceipt(bad,f[@"owner"]));}
 auto moved=copy(snapshot);moved[@"formation"][@"formation_digest"]=[@"b" stringByPaddingToLength:64 withString:@"b" startingAtIndex:0];need(!SAOGameplayProjectCheckpoint(moved,quest,f[@"owner"]));
 auto changed=copy(quest);changed[@"after"][@"characters"][0][@"master_character_id"]=@35001;need(!SAOValidGameplayReceipt(changed,f[@"owner"]));
 changed=copy(quest);changed[@"after"][@"assignments"][0][@"equipment"][0]=@0;need(!SAOValidGameplayReceipt(changed,f[@"owner"]));
 changed=copy(quest);changed[@"after"][@"equipment"][0][@"favorite"]=@NO;need(!SAOValidGameplayReceipt(changed,f[@"owner"]));
 changed=copy(quest);changed[@"after"][@"characters"][0][@"level"]=@YES;need(!SAOValidGameplayReceipt(changed,f[@"owner"]));
 auto skillSnapshot=copy(snapshot);id character=skillSnapshot[@"payload"][@"character"][0];character[@"native_active_skill_levels"]=@[@0,@0,@0];character[@"native_passive_skill_status"]=@[@0,@0,@0];character[@"native_ability_values"]=@[@0,@0,@0,@0,@0,@0,@0,@0,@0,@0];
 character[@"active_skill"]=[@[@{@"master_active_skill_id":@111011,@"level":@0},@{@"master_active_skill_id":@121011,@"level":@0}]mutableCopy];
 auto skillBefore=SAOGameplayWitness(skillSnapshot,YES);need(skillBefore!=nil);auto ability=copy(quest);ability[@"operation"]=@"ability";ability[@"before"]=skillBefore;ability[@"after"]=copy(skillBefore);ability[@"after"][@"attributes"][0][@"active"]=@[@1,@1,@1];
 ability[@"request"]=@{@"version":@1,@"request_key":ability[@"request_key"],@"operation":@"ability",@"before":skillBefore,@"selection":@{@"character_id":@96,@"node_ids":@[]}};
 need(SAOValidGameplayReceipt(ability,f[@"owner"]));auto unlocked=SAOGameplayProjectCheckpoint(skillSnapshot,ability,f[@"owner"]);need(unlocked!=nil);need([SAOGameplayWitness(unlocked,YES)isEqual:ability[@"after"]]);
 need([unlocked[@"formation"]isEqual:skillSnapshot[@"formation"]]);need([unlocked[@"payload"][@"character"][0][@"content"]isEqual:character[@"content"]]);need([unlocked[@"payload"][@"character"][0][@"active_skill"][0][@"level"]isEqual:@1]);
 need([SAOGameplayProjectCheckpoint(unlocked,ability,f[@"owner"])isEqual:unlocked]);auto invalid=copy(ability);invalid[@"after"][@"gold"]=@999;need(!SAOValidGameplayReceipt(invalid,f[@"owner"]));
 invalid=copy(ability);invalid[@"after"][@"characters"][0][@"level"]=@50;need(!SAOValidGameplayReceipt(invalid,f[@"owner"]));
 invalid=copy(ability);invalid[@"after"][@"attributes"][0][@"active"]=@[@1,@1,@YES];need(!SAOValidGameplayReceipt(invalid,f[@"owner"]));
 invalid=copy(ability);invalid[@"after"][@"attributes"][0][@"id"]=@100;need(!SAOValidGameplayReceipt(invalid,f[@"owner"]));
 auto potionSnapshot=copy(snapshot);[potionSnapshot[@"payload"][@"item"]addObject:@{@"master_item_id":@3001,@"amount":@1}];
 auto potion=copy(quest);potion[@"operation"]=@"potion";potion[@"before"]=SAOGameplayWitness(potionSnapshot);potion[@"after"]=copy(potion[@"before"]);
 [potion[@"after"][@"items"]removeLastObject];potion[@"after"][@"characters"][0][@"exp"]=@31;
 potion[@"native"]=@{@"characters":@[@{@"character_id":@96,@"level":@1,@"exp":@31,@"max_exp":potion[@"after"][@"characters"][0][@"max_exp"]}],
   @"item":@{@"master_item_id":@3001,@"amount":@0}};
 potion[@"request"]=@{@"version":@1,@"request_key":potion[@"request_key"],@"operation":@"potion",@"before":potion[@"before"],
   @"selection":@{@"item_id":@3001,@"consumption":@[@{@"character_id":@96,@"amount":@1}]}};
 auto enhanced=SAOGameplayProjectCheckpoint(potionSnapshot,potion,f[@"owner"]);need(enhanced!=nil);
 need([enhanced[@"formation"]isEqual:potionSnapshot[@"formation"]]);need([SAOGameplayReceiptWitness(enhanced,potion)isEqual:potion[@"after"]]);
 auto badPotion=copy(potion);badPotion[@"native"][@"item"][@"amount"]=@1;need(!SAOValidGameplayReceipt(badPotion,f[@"owner"]));

 auto slotSnapshot=copy(snapshot);slotSnapshot[@"payload"][@"character"][0][@"slot_skill"]=@[@{@"slot":@1,@"master_slot_skill_id":@11001,@"level":@0,@"max_level":@10}];
 auto slot=copy(quest);slot[@"operation"]=@"skill-slot";
 NSDictionary *selection=@{@"character_id":@96,@"slot":@1,@"choose_master_item_id":@0};
 slot[@"before"]=SAOGameplayWitness(slotSnapshot,NO,selection);slot[@"after"]=copy(slot[@"before"]);
 slot[@"after"][@"slot_skill"][@"level"]=@1;slot[@"after"][@"items"][0][@"amount"]=@1;
 slot[@"native"]=@{@"data":@{@"character_id":@96,@"slot":@1,@"level":@1,@"item":@[@{@"master_item_id":@1001,@"amount":@1}]}};
 slot[@"request"]=@{@"version":@1,@"request_key":slot[@"request_key"],@"operation":@"skill-slot",@"before":slot[@"before"],@"selection":selection};
 auto upgradedSlot=SAOGameplayProjectCheckpoint(slotSnapshot,slot,f[@"owner"]);need(upgradedSlot!=nil);
 need([SAOGameplayReceiptWitness(upgradedSlot,slot)isEqual:slot[@"after"]]);
 need([upgradedSlot[@"formation"]isEqual:slotSnapshot[@"formation"]]);
 need([SAOGameplayProjectCheckpoint(upgradedSlot,slot,f[@"owner"])isEqual:upgradedSlot]);
 auto preSeed=copy(slotSnapshot);preSeed[@"payload"][@"character"][0][@"slot_skill"]=@[];
 need([SAOGameplayProjectCheckpoint(preSeed,slot,f[@"owner"])isEqual:upgradedSlot]);
 auto badSlot=copy(slot);badSlot[@"after"][@"slot_skill"][@"master_slot_skill_id"]=@12001;need(!SAOValidGameplayReceipt(badSlot,f[@"owner"]));
 printf("PASS: %u gameplay owner, native receipt, restart projection and formation/metadata preservation assertions.\n",checks);
}return 0;}
