#include "GameplayData.hpp"
#include "ItemExchangeOffer.hpp"
namespace {
bool number(id n,long long low=0,long long high=INT32_MAX){return [n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&[n doubleValue]==[n longLongValue]&&[n longLongValue]>=low&&[n longLongValue]<=high;}
bool exact(id r,NSString *keys){if(![r isKindOfClass:NSDictionary.class])return false;auto a=[[r allKeys]sortedArrayUsingSelector:@selector(compare:)];return [a isEqual:[[keys componentsSeparatedByString:@","]sortedArrayUsingSelector:@selector(compare:)]];}
bool pattern(id s,NSString *re){if(![s isKindOfClass:NSString.class])return false;auto r=[s rangeOfString:re options:NSRegularExpressionSearch];return r.location==0&&r.length==[s length];}
bool rows(id array,NSString *key,NSUInteger max){if(![array isKindOfClass:NSArray.class]||[array count]>max)return false;long long last=0;for(id r in array){if(![r isKindOfClass:NSDictionary.class]||!number(r[key],last+1))return false;last=[r[key]longLongValue];}return true;}
bool materialRows(id materials){
 if(!rows(materials,@"master_item_id",10000))return false;
 for(id row in materials)if(!exact(row,@"master_item_id,amount")||!number(row[@"amount"],1))return false;
 return true;
}
bool witness(id w){
 if((!exact(w,@"native_owner,formation_digest,gold,diamond,capacity,characters,items,equipment,assignments")&&!exact(w,@"native_owner,formation_digest,gold,diamond,capacity,characters,items,equipment,assignments,attributes")&&!exact(w,@"native_owner,formation_digest,gold,diamond,capacity,characters,items,equipment,assignments,slot_skill"))||!pattern(w[@"native_owner"],@"[1-9][0-9]{0,14}")||!pattern(w[@"formation_digest"],@"[a-f0-9]{64}")||!number(w[@"gold"])||!number(w[@"diamond"])||!number(w[@"capacity"],1,10000))return false;
 if(!rows(w[@"characters"],@"id",10000)||![w[@"characters"]count]||!materialRows(w[@"items"])||!rows(w[@"equipment"],@"id",10000)||!rows(w[@"assignments"],@"character_id",10000)||[w[@"assignments"]count]!=[w[@"characters"]count])return false;
 NSMutableSet *ids=[NSMutableSet set],*masters=[NSMutableSet set],*gear=[NSMutableSet set];
 for(id r in w[@"characters"]){if(!exact(r,@"id,master_character_id,level,exp,max_exp,limit_break")||!number(r[@"master_character_id"],1)||[masters containsObject:r[@"master_character_id"]]||!number(r[@"level"],1,100)||!number(r[@"exp"])||!number(r[@"max_exp"])||!number(r[@"limit_break"],0,100))return false;[masters addObject:r[@"master_character_id"]];[ids addObject:r[@"id"]];}
 for(id r in w[@"equipment"]){if(!exact(r,@"id,master_equipment_id,level,favorite")||!number(r[@"master_equipment_id"],1)||!number(r[@"level"],1,1000)||![r[@"favorite"]isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)r[@"favorite"])!=CFBooleanGetTypeID())return false;[gear addObject:r[@"id"]];}
 for(id r in w[@"assignments"]){if(!exact(r,@"character_id,equipment")||![ids containsObject:r[@"character_id"]]||![r[@"equipment"]isKindOfClass:NSArray.class]||[r[@"equipment"]count]!=3)return false;for(id n in r[@"equipment"])if(!number(n)||([n intValue]&&![gear containsObject:n]))return false;}
 if(w[@"attributes"]){if(!rows(w[@"attributes"],@"id",10000)||[w[@"attributes"]count]!=[w[@"characters"]count])return false;
  for(id r in w[@"attributes"]){if(!exact(r,@"id,active,passive,values")||![ids containsObject:r[@"id"]])return false;
   for(NSString *key in @[@"active",@"passive",@"values"]){if(![r[key]isKindOfClass:NSArray.class]||[r[key]count]!=([key isEqual:@"values"]?10:3))return false;
    for(id n in r[key])if(!number(n,0,[key isEqual:@"active"]?100:([key isEqual:@"passive"]?4294967295LL:INT32_MAX)))return false;}}}
 if(w[@"slot_skill"]){auto slot=w[@"slot_skill"];
  if(!exact(slot,@"character_id,slot,master_slot_skill_id,level,max_level")||![ids containsObject:slot[@"character_id"]]||!number(slot[@"slot"],1,100)||
     !number(slot[@"master_slot_skill_id"],1,UINT32_MAX)||!number(slot[@"max_level"],1,100)||!number(slot[@"level"],0,[slot[@"max_level"]intValue]))return false;}
 return true;
}
NSArray *sort(NSArray *rows,NSString *key){return [rows sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [a[key]compare:b[key]];}];}
NSMutableDictionary *copyJSON(id r){NSData *b=[NSJSONSerialization dataWithJSONObject:r options:0 error:nil];return b?[NSJSONSerialization JSONObjectWithData:b options:NSJSONReadingMutableContainers error:nil]:nil;}
NSDictionary *find(NSArray *rows,NSString *key,id id){for(NSDictionary *r in rows)if([r[key]isEqual:id])return r;return nil;}
NSArray *reconciledQuestMaterials(NSDictionary *receipt){
 NSArray *materials=receipt[@"reconciled_items"];
 if(!materials||![receipt[@"operation"]isEqual:@"quest"]||!materialRows(materials))return nil;
 for(NSDictionary *item in receipt[@"before"][@"items"]){
  NSDictionary *canonical=find(materials,@"master_item_id",item[@"master_item_id"]);
  if([item[@"amount"]longLongValue]>[canonical[@"amount"]longLongValue])return materials;
 }
 return nil;
}
bool treasureBox(id box){
 return exact(box,@"offset,master_reward_group_id,content_id,item_id,amount")&&
  number(box[@"offset"],0,2)&&number(box[@"master_reward_group_id"],1)&&
  number(box[@"content_id"],1)&&number(box[@"item_id"],1)&&number(box[@"amount"],1,3);
}
bool exactSpend(NSArray *before,NSArray *after,NSArray *spent){
 if(![spent isKindOfClass:NSArray.class])return false;
 NSMutableDictionary *expected=[NSMutableDictionary dictionary];NSMutableSet *seen=[NSMutableSet set];
 for(NSDictionary *item in before)expected[item[@"master_item_id"]]=item[@"amount"];
 for(NSDictionary *cost in spent){
  if(!exact(cost,@"master_item_id,amount")||!number(cost[@"master_item_id"],1)||!number(cost[@"amount"],1))return false;
  auto id=cost[@"master_item_id"];if([seen containsObject:id])return false;[seen addObject:id];
  long long remaining=[expected[id]longLongValue]-[cost[@"amount"]longLongValue];if(remaining<0)return false;
  if(remaining)expected[id]=@(remaining);else [expected removeObjectForKey:id];
 }
 if(expected.count!=after.count)return false;
 for(NSDictionary *item in after)if(![expected[item[@"master_item_id"]]isEqual:item[@"amount"]])return false;
 return true;
}
}
NSDictionary *SAOGameplayWitness(NSDictionary *snapshot,BOOL attributes,NSDictionary *slot){@try{
 auto payload=snapshot[@"payload"],info=payload[@"user"][@"info"],formation=snapshot[@"formation"];
 if(![payload isKindOfClass:NSDictionary.class]||!number(info[@"id"],1,9007199254740991LL))return nil;
 NSMutableArray *characters=[NSMutableArray array],*assignments=[NSMutableArray array],*items=[NSMutableArray array];
 for(NSDictionary *r in payload[@"character"]){NSMutableArray *equipment=[NSMutableArray arrayWithArray:@[@0,@0,@0]];NSMutableSet *slots=[NSMutableSet set];
  if(![r[@"content"]isKindOfClass:NSArray.class]||[r[@"content"]count]!=3)return nil;
  for(NSDictionary *slot in r[@"content"]){if(!number(slot[@"slot_id"],1,3)||!number(slot[@"equipment_id"])||[slots containsObject:slot[@"slot_id"]])return nil;[slots addObject:slot[@"slot_id"]];equipment[[slot[@"slot_id"]unsignedIntegerValue]-1]=slot[@"equipment_id"];}
  [assignments addObject:@{@"character_id":r[@"id"],@"equipment":equipment}];
  [characters addObject:@{@"id":r[@"id"],@"master_character_id":r[@"master_character_id"],@"level":r[@"level"],@"exp":r[@"exp"],@"max_exp":r[@"max_exp"],@"limit_break":r[@"unlocked_limit_break_node_count"]}];
 }
 for(NSDictionary *r in payload[@"item"]){if(!number(r[@"amount"]))return nil;if([r[@"amount"]intValue])[items addObject:r];}
 NSMutableDictionary *r=[@{@"native_owner":[info[@"id"]stringValue],@"formation_digest":formation[@"formation_digest"]?:@"",@"gold":info[@"gold"],@"diamond":snapshot[@"wallet"],@"capacity":info[@"max_equipment_count"],
  @"characters":sort(characters,@"id"),@"items":sort(items,@"master_item_id"),@"equipment":sort(payload[@"equipment"],@"id"),@"assignments":sort(assignments,@"character_id")} mutableCopy];
 if(attributes){NSMutableArray *values=[NSMutableArray array];for(NSDictionary *c in payload[@"character"]){if(!c[@"native_active_skill_levels"]||!c[@"native_passive_skill_status"]||!c[@"native_ability_values"])return nil;[values addObject:@{@"id":c[@"id"],@"active":c[@"native_active_skill_levels"],@"passive":c[@"native_passive_skill_status"],@"values":c[@"native_ability_values"]}];}r[@"attributes"]=sort(values,@"id");}
 if(slot){
  auto character=find(payload[@"character"],@"id",slot[@"character_id"]);
  auto row=find(character[@"slot_skill"],@"slot",slot[@"slot"]);if(!row)return nil;
  NSMutableDictionary *entry=[row mutableCopy];entry[@"character_id"]=character[@"id"];r[@"slot_skill"]=entry;
 }
 return witness(r)?r:nil;
 }@catch(NSException *){return nil;}}
NSDictionary *SAOGameplayReceiptWitness(NSDictionary *snapshot,NSDictionary *receipt){
 auto before=receipt[@"before"];return SAOGameplayWitness(snapshot,before[@"attributes"]!=nil,before[@"slot_skill"]);
}
BOOL SAOValidGameplayReceipt(NSDictionary *r,NSString *owner){@try{
 if(![r isKindOfClass:NSDictionary.class]||![r[@"version"]isEqual:@1]||![r[@"build"]isEqual:@555]||![r[@"scope"]isEqual:@"registered-gameplay-reply"]||![r[@"player_id"]isEqual:owner]||![r[@"formation_changes"]isEqual:@NO]||![r[@"policy"]isEqual:@"private-gameplay-v1"]||!pattern(r[@"request_key"],@"[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}")||!witness(r[@"before"])||!witness(r[@"after"]))return NO;
 auto a=r[@"before"],b=r[@"after"],req=r[@"request"],s=req[@"selection"];
 if(![req[@"before"]isEqual:a]||![req[@"request_key"]isEqual:r[@"request_key"]]||![req[@"operation"]isEqual:r[@"operation"]])return NO;
 NSArray *reconciled=reconciledQuestMaterials(r);
 if(r[@"reconciled_items"]&&!reconciled)return NO;
 for(NSString *key in @[@"native_owner",@"formation_digest",@"capacity",@"assignments"])if(![a[key]isEqual:b[key]])return NO;
 if([r[@"operation"]isEqual:@"quest"]){
  if(![s[@"run_id"]isEqual:r[@"request_key"]]||![s[@"party"]isKindOfClass:NSArray.class]||[s[@"party"]count]<1||[s[@"party"]count]>3||[b[@"gold"]longLongValue]<[a[@"gold"]longLongValue]||[b[@"diamond"]longLongValue]<[a[@"diamond"]longLongValue]||[a[@"characters"]count]!=[b[@"characters"]count])return NO;
  for(NSDictionary *old in a[@"characters"]){auto now=find(b[@"characters"],@"id",old[@"id"]);if(!now||![now[@"master_character_id"]isEqual:old[@"master_character_id"]]||![now[@"limit_break"]isEqual:old[@"limit_break"]]||[now[@"level"]intValue]<[old[@"level"]intValue]||(![s[@"party"]containsObject:old[@"id"]]&&![old isEqual:now]))return NO;}
  for(NSDictionary *old in a[@"equipment"])if(![old isEqual:find(b[@"equipment"],@"id",old[@"id"])])return NO;
  // The authenticated server baseline excludes stale local balances. The
  // quest itself must never spend items from that authoritative inventory.
  for(NSDictionary *old in (reconciled?:a[@"items"])){auto now=find(b[@"items"],@"master_item_id",old[@"master_item_id"]);if(!now||[now[@"amount"]longLongValue]<[old[@"amount"]longLongValue])return NO;}
 }else if([r[@"operation"]isEqual:@"treasure"]){
  auto reward=r[@"awards"][@"treasure"],item=reward[@"item_id"];
  if(!exact(s,@"run_id,offset")||!pattern(s[@"run_id"],@"[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}")||
     !treasureBox(reward)||!number(s[@"offset"],0,2)||![s[@"offset"]isEqual:reward[@"offset"]])return NO;
  for(NSString *key in @[@"characters",@"equipment",@"gold",@"diamond"])if(![a[key]isEqual:b[key]])return NO;
  auto old=find(a[@"items"],@"master_item_id",item),next=find(b[@"items"],@"master_item_id",item);
  if(!next||[next[@"amount"]longLongValue]-[old[@"amount"]longLongValue]!=[reward[@"amount"]longLongValue]||
     [b[@"items"]count]!=[a[@"items"]count]+(old?0:1))return NO;
  for(NSDictionary *row in a[@"items"])if(![row[@"master_item_id"]isEqual:item]&&
    ![row isEqual:find(b[@"items"],@"master_item_id",row[@"master_item_id"])])return NO;
 }else if([r[@"operation"]isEqual:@"strengthen"]){
  if(![a[@"characters"]isEqual:b[@"characters"]]||![a[@"diamond"]isEqual:b[@"diamond"]]||[a[@"equipment"]count]!=[b[@"equipment"]count]||![s[@"use_diamond"]isEqual:@NO])return NO;
  auto cost=r[@"native"][@"gold_cost"];if(!number(cost)||[a[@"gold"]longLongValue]-[b[@"gold"]longLongValue]!=[cost longLongValue])return NO;
  BOOL found=NO;for(NSDictionary *old in a[@"equipment"]){auto now=find(b[@"equipment"],@"id",old[@"id"]);if(!now)return NO;
   if([old[@"id"]isEqual:s[@"equipment_id"]]){if(![now[@"level"]isEqual:s[@"level"]]||[now[@"level"]intValue]<=[old[@"level"]intValue]||![now[@"master_equipment_id"]isEqual:old[@"master_equipment_id"]]||![now[@"favorite"]isEqual:old[@"favorite"]])return NO;found=YES;}
   else if(![old isEqual:now])return NO;}
  if(!found)return NO;for(NSDictionary *now in b[@"items"]){auto old=find(a[@"items"],@"master_item_id",now[@"master_item_id"]);if(!old||[old[@"amount"]longLongValue]<[now[@"amount"]longLongValue])return NO;}
 }else if([r[@"operation"]isEqual:@"sell-equipment"]){
  NSArray *ids=s[@"equipment_ids"],*sold=r[@"native"][@"sold"];auto gold=r[@"native"][@"totalGold"];
  if(!exact(s,@"equipment_ids")||![ids isKindOfClass:NSArray.class]||!ids.count||ids.count>200||![sold isKindOfClass:NSArray.class]||sold.count!=ids.count||
     [NSSet setWithArray:ids].count!=ids.count||!number(gold)||[b[@"gold"]longLongValue]-[a[@"gold"]longLongValue]!=[gold longLongValue]||
     [b[@"equipment"]count]+ids.count!=[a[@"equipment"]count])return NO;
  for(NSString *key in @[@"characters",@"items",@"diamond"])if(![a[key]isEqual:b[key]])return NO;
  for(NSUInteger i=0;i<ids.count;++i){
   NSNumber *id=ids[i];if(!number(id,1)||![[id stringValue]isEqual:sold[i]])return NO;
   auto gear=find(a[@"equipment"],@"id",id);if(!gear||[gear[@"favorite"]boolValue])return NO;
  }
  for(NSDictionary *gear in b[@"equipment"])
   if([ids containsObject:gear[@"id"]]||![gear isEqual:find(a[@"equipment"],@"id",gear[@"id"])])return NO;
 }else if([r[@"operation"]isEqual:@"evolve-equipment"]){
  auto base=s[@"equipment_id"],cost=r[@"native"][@"gold_cost"],remaining=r[@"native"][@"remain_items"];
  NSArray *copies=s[@"material_equipment"],*items=s[@"material_item"];
  if(!exact(s,@"equipment_id,material_equipment,material_item,use_diamond")||!number(base,1)||![s[@"use_diamond"]isEqual:@NO]||
     ![copies isKindOfClass:NSArray.class]||copies.count>4||[NSSet setWithArray:copies].count!=copies.count||[copies containsObject:base]||
     ![items isKindOfClass:NSArray.class]||items.count>1||!number(cost,1)||[a[@"gold"]longLongValue]-[b[@"gold"]longLongValue]!=[cost longLongValue]||
     [b[@"equipment"]count]+copies.count!=[a[@"equipment"]count])return NO;
  for(NSString *key in @[@"characters",@"diamond"])if(![a[key]isEqual:b[key]])return NO;
  auto old=find(a[@"equipment"],@"id",base),evolved=find(b[@"equipment"],@"id",base);
  if(!old||!evolved||[old[@"master_equipment_id"]isEqual:evolved[@"master_equipment_id"]]||![evolved[@"level"]isEqual:@1]||
     ![old[@"favorite"]isEqual:evolved[@"favorite"]]||![r[@"awards"][@"equipment_id"]isEqual:base]||
     ![r[@"awards"][@"master_equipment_id"]isEqual:evolved[@"master_equipment_id"]])return NO;
  for(id copy in copies){auto gear=find(a[@"equipment"],@"id",copy);
   if(!number(copy,1)||!gear||[gear[@"favorite"]boolValue]||![gear[@"master_equipment_id"]isEqual:old[@"master_equipment_id"]]||find(b[@"equipment"],@"id",copy))return NO;}
  for(NSDictionary *gear in b[@"equipment"])if(![gear[@"id"]isEqual:base]&&![gear isEqual:find(a[@"equipment"],@"id",gear[@"id"])])return NO;
  NSMutableArray *expected=[a[@"items"]mutableCopy];
  if(items.count){auto spent=items[0],item=spent[@"master_item_id"];auto original=find(expected,@"master_item_id",item);
   if(!exact(spent,@"master_item_id,amount")||!number(item,1)||!number(spent[@"amount"],1,4)||!original||!exact(remaining,@"master_item_id,amount"))return NO;
   long long amount=[original[@"amount"]longLongValue]-[spent[@"amount"]longLongValue];
   if(amount<0||![remaining[@"master_item_id"]isEqual:item]||!number(remaining[@"amount"])||![remaining[@"amount"]isEqual:@(amount)])return NO;
   NSUInteger index=[expected indexOfObject:original];if(amount)expected[index]=remaining;else [expected removeObjectAtIndex:index];
  }else if(remaining)return NO;
  if(![expected isEqual:b[@"items"]]||(!copies.count&&!items.count))return NO;
 }else if([r[@"operation"]isEqual:@"ability"]){
  if(!a[@"attributes"]||![a[@"characters"]isEqual:b[@"characters"]]||![a[@"equipment"]isEqual:b[@"equipment"]]||![a[@"gold"]isEqual:b[@"gold"]]||![a[@"diamond"]isEqual:b[@"diamond"]]||!number(s[@"character_id"],1)||![s[@"node_ids"]isKindOfClass:NSArray.class]||[s[@"node_ids"]count]>100)return NO;
  BOOL found=NO;for(NSDictionary *old in a[@"attributes"]){auto now=find(b[@"attributes"],@"id",old[@"id"]);if(!now)return NO;
   if([old[@"id"]isEqual:s[@"character_id"]]){found=YES;for(NSString *key in @[@"active",@"passive",@"values"])for(NSUInteger i=0;i<[old[key]count];++i)if([now[key][i]longLongValue]<[old[key][i]longLongValue])return NO;}
   else if(![old isEqual:now])return NO;}if(!found)return NO;
  for(NSDictionary *now in b[@"items"]){auto old=find(a[@"items"],@"master_item_id",now[@"master_item_id"]);if(!old||[old[@"amount"]longLongValue]<[now[@"amount"]longLongValue])return NO;}
 }else if([r[@"operation"]isEqual:@"weapon-crystal"]){
  NSDictionary *award=r[@"awards"][@"weapon_crystal"];
  if(!exact(s,@"event_id,pack_id,revision,offer_id,master_equipment_id")||
     !number(s[@"event_id"],1)||!number(s[@"revision"],1)||!number(s[@"master_equipment_id"])||
     !pattern(s[@"pack_id"],@"[a-z0-9][a-z0-9-]{0,119}")||
     !pattern(s[@"offer_id"],@"[a-z0-9][a-z0-9-]{0,119}")||
     !exact(award,@"item_id,cost,master_equipment_id,native_id")||
     !number(award[@"item_id"],1)||!number(award[@"cost"],1,1000)||
     !number(award[@"master_equipment_id"],1)||!number(award[@"native_id"],1))return NO;
  if([s[@"master_equipment_id"]longLongValue]&&![s[@"master_equipment_id"]isEqual:award[@"master_equipment_id"]])return NO;
  for(NSString *key in @[@"gold",@"diamond",@"characters"])if(![a[key]isEqual:b[key]])return NO;
  if([b[@"equipment"]count]!=[a[@"equipment"]count]+1||[b[@"equipment"]count]>[a[@"capacity"]unsignedIntegerValue])return NO;
  for(NSDictionary *old in a[@"equipment"])if(![old isEqual:find(b[@"equipment"],@"id",old[@"id"])])return NO;
  NSDictionary *added=find(b[@"equipment"],@"id",award[@"native_id"]);
  if(find(a[@"equipment"],@"id",award[@"native_id"])||
     ![added[@"master_equipment_id"]isEqual:award[@"master_equipment_id"]]||
     ![added[@"level"]isEqual:@1]||![added[@"favorite"]isEqual:@NO]||
     !exactSpend(a[@"items"],b[@"items"],@[@{@"master_item_id":award[@"item_id"],@"amount":award[@"cost"]}]))return NO;
 }else if([r[@"operation"]isEqual:@"potion"]){
  if(!exact(s,@"item_id,consumption")||!number(s[@"item_id"],3001,3003)||![s[@"consumption"]isKindOfClass:NSArray.class]||![s[@"consumption"]count]||
     ![a[@"gold"]isEqual:b[@"gold"]]||![a[@"diamond"]isEqual:b[@"diamond"]]||![a[@"equipment"]isEqual:b[@"equipment"]]||[a[@"characters"]count]!=[b[@"characters"]count])return NO;
  auto native=r[@"native"];if(!exact(native,@"characters,item")||![native[@"characters"]isKindOfClass:NSArray.class]||
    [native[@"characters"]count]!=[s[@"consumption"]count])return NO;
  NSMutableSet *targets=[NSMutableSet set];long long quantity=0;
  for(NSDictionary *row in s[@"consumption"]){
   auto id=row[@"character_id"];if(!exact(row,@"character_id,amount")||!number(id,1)||!number(row[@"amount"],1)||[targets containsObject:id])return NO;
   [targets addObject:id];quantity+=[row[@"amount"]longLongValue];if(quantity>INT32_MAX)return NO;
   auto old=find(a[@"characters"],@"id",id),now=find(b[@"characters"],@"id",id),update=find(native[@"characters"],@"character_id",id);
   if(!old||!now||!exact(update,@"character_id,level,exp,max_exp")||![now[@"master_character_id"]isEqual:old[@"master_character_id"]]||
      ![now[@"limit_break"]isEqual:old[@"limit_break"]]||[now[@"level"]intValue]<[old[@"level"]intValue]||
      ([now[@"level"]isEqual:old[@"level"]]&&[now[@"exp"]intValue]<=[old[@"exp"]intValue]))return NO;
   for(NSString *key in @[@"level",@"exp",@"max_exp"])if(![update[key]isEqual:now[key]])return NO;
  }
  for(NSDictionary *old in a[@"characters"])if(![targets containsObject:old[@"id"]]&&![old isEqual:find(b[@"characters"],@"id",old[@"id"])])return NO;
  auto item=native[@"item"],id=s[@"item_id"];
  if(!exact(item,@"master_item_id,amount")||![item[@"master_item_id"]isEqual:id]||!number(item[@"amount"])||
     ![item[@"amount"]isEqual:find(b[@"items"],@"master_item_id",id)[@"amount"]?:@0]||
     !exactSpend(a[@"items"],b[@"items"],@[@{@"master_item_id":id,@"amount":@(quantity)}]))return NO;
 }else if([r[@"operation"]isEqual:@"skill-slot"]){
  if(!exact(s,@"character_id,slot,choose_master_item_id")||!number(s[@"choose_master_item_id"])||
     ![a[@"characters"]isEqual:b[@"characters"]]||![a[@"equipment"]isEqual:b[@"equipment"]]||
     ![a[@"gold"]isEqual:b[@"gold"]]||![a[@"diamond"]isEqual:b[@"diamond"]])return NO;
  auto old=a[@"slot_skill"],next=b[@"slot_skill"],native=r[@"native"][@"data"];
  if(![old[@"character_id"]isEqual:s[@"character_id"]]||![old[@"slot"]isEqual:s[@"slot"]]||!exact(native,@"character_id,slot,level,item")||
     ![native[@"character_id"]isEqual:s[@"character_id"]]||![native[@"slot"]isEqual:s[@"slot"]]||![native[@"level"]isEqual:next[@"level"]]||
     ![next[@"level"]isEqual:@([old[@"level"]intValue]+1)]||!exactSpend(a[@"items"],b[@"items"],native[@"item"]))return NO;
  for(NSString *key in @[@"character_id",@"slot",@"master_slot_skill_id",@"max_level"])if(![next[key]isEqual:old[key]])return NO;
 }else if([r[@"operation"]isEqual:@"exchange"]){
  auto id=s[@"offer_id"],offer=r[@"awards"][@"offer"];
  const auto spec=saomd::itemExchangeOffer(id);
  const int quantity=spec.quantity,cost=spec.cost;
  if(!quantity||![offer[@"id"]isEqual:id]||![offer[@"reward"][@"id"]isEqual:id]||
     ![offer[@"reward"][@"amount"]isEqual:@(quantity)]||![offer[@"cost"][@"id"]isEqual:@13002]||![offer[@"cost"][@"amount"]isEqual:@(cost)])return NO;
  for(NSString *key in @[@"characters",@"equipment",@"gold",@"diamond"])if(![a[key]isEqual:b[key]])return NO;
  NSMutableDictionary *expected=[NSMutableDictionary dictionary];
  for(NSDictionary *item in a[@"items"])expected[item[@"master_item_id"]]=item[@"amount"];
  long long dust=[expected[@13002]longLongValue]-cost,quantityAfter=[expected[id]longLongValue]+quantity;
  if(dust<0||quantityAfter>INT32_MAX)return NO;
  if(dust)expected[@13002]=@(dust);else [expected removeObjectForKey:@13002];
  expected[id]=@(quantityAfter);
  if(expected.count!=[b[@"items"]count])return NO;
  for(NSDictionary *item in b[@"items"])if(![expected[item[@"master_item_id"]]isEqual:item[@"amount"]])return NO;
 }else return NO;
 if(![r[@"operation"]isEqual:@"skill-slot"]&&(a[@"slot_skill"]||b[@"slot_skill"]))return NO;
 if(![r[@"operation"]isEqual:@"ability"]&&![a[@"attributes"]isEqual:b[@"attributes"]]&&(a[@"attributes"]||b[@"attributes"]))return NO;
 return YES;
 }@catch(NSException *){return NO;}}
BOOL SAOValidTreasureOffer(NSDictionary *offer,NSString *owner,NSString *run){@try{
 if(!exact(offer,@"version,build,scope,player_id,run_id,clear_rank,free_open_count,pay_open_count,opened,boxes")||
    !number(offer[@"version"],1,1)||!number(offer[@"build"],555,555)||
    ![offer[@"scope"]isEqual:@"registered-quest-treasure"]||!owner||![offer[@"player_id"]isEqual:owner]||
    !run||![offer[@"run_id"]isEqual:run]||!number(offer[@"clear_rank"],1,4)||
    !number(offer[@"free_open_count"],0,1)||!number(offer[@"pay_open_count"],0,0))return NO;
 NSArray *boxes=offer[@"boxes"];if(![boxes isKindOfClass:NSArray.class]||boxes.count!=3)return NO;
 NSMutableSet *groups=[NSMutableSet set];
 int rank=[offer[@"clear_rank"]intValue],amount=rank==1?3:rank==2?2:1;
 for(NSUInteger i=0;i<boxes.count;++i){
  auto box=boxes[i];if(!treasureBox(box)||![box[@"offset"]isEqual:@(i)]||![box[@"amount"]isEqual:@(amount)])return NO;
  [groups addObject:box[@"master_reward_group_id"]];
 }
 if(groups.count!=boxes.count)return NO;
 auto opened=offer[@"opened"];
 if(opened==NSNull.null)return [offer[@"free_open_count"]isEqual:@1];
 return [offer[@"free_open_count"]isEqual:@0]&&treasureBox(opened)&&[boxes[[opened[@"offset"]unsignedIntegerValue]]isEqual:opened];
 }@catch(NSException *){return NO;}}
BOOL SAOGameplayMatchesBefore(NSDictionary *current,NSDictionary *r){
 NSDictionary *before=r[@"before"];
 if([current isEqual:before])return YES;
 // A quest only adds diamonds. Its frozen request can predate a wallet
 // refresh, while the rest of the exact native witness is still current.
 if(![r[@"operation"]isEqual:@"quest"]||!number(current[@"diamond"],[before[@"diamond"]longLongValue],[r[@"after"][@"diamond"]longLongValue]))return NO;
 NSMutableDictionary *comparison=[current mutableCopy];comparison[@"diamond"]=before[@"diamond"];
 NSArray *reconciled=reconciledQuestMaterials(r);
 if(reconciled&&[comparison[@"items"]isEqual:reconciled])comparison[@"items"]=before[@"items"];
 return [comparison isEqual:before];
}
NSDictionary *SAOGameplayProjectCheckpoint(NSDictionary *snapshot,NSDictionary *r,NSString *owner){@try{
 if(!SAOValidGameplayReceipt(r,owner))return nil;
 auto current=SAOGameplayReceiptWitness(snapshot,r);if([current isEqual:r[@"after"]])return snapshot;
 NSMutableDictionary *copy=copyJSON(snapshot);
 auto seed=r[@"before"][@"slot_skill"];
 // A crash before the first slot claim can leave an older checkpoint
 // without its default descriptors. Restore only the verified level-zero slot.
 if(!current&&seed&&[seed[@"level"]isEqual:@0]){
  NSMutableDictionary *character=(NSMutableDictionary *)find(copy[@"payload"][@"character"],@"id",seed[@"character_id"]);
  NSMutableArray *slots=character[@"slot_skill"];
  if(![slots isKindOfClass:NSMutableArray.class]||find(slots,@"slot",seed[@"slot"]))return nil;
  NSMutableDictionary *entry=[seed mutableCopy];[entry removeObjectForKey:@"character_id"];[slots addObject:entry];
  current=SAOGameplayReceiptWitness(copy,r);
 }
 if(!SAOGameplayMatchesBefore(current,r))return nil;
 id payload=copy[@"payload"],after=r[@"after"];
 for(NSMutableDictionary *row in payload[@"character"]){auto next=find(after[@"characters"],@"id",row[@"id"]);if(!next)return nil;for(NSString *key in @[@"level",@"exp",@"max_exp"])row[key]=next[key];if(after[@"attributes"]){auto a=find(after[@"attributes"],@"id",row[@"id"]);if(!a)return nil;row[@"native_active_skill_levels"]=a[@"active"];row[@"native_passive_skill_status"]=a[@"passive"];row[@"native_ability_values"]=a[@"values"];
 for(NSArray *spec in @[@[@"active_skill",@"level",@"active"],@[@"passive_skill",@"status",@"passive"]]){id records=row[spec[0]];if(records){if(![records isKindOfClass:NSArray.class]||[records count]>3)return nil;for(NSUInteger i=0;i<[records count];++i)records[i][spec[1]]=a[spec[2]][i];}}
 }
  auto slot=after[@"slot_skill"];if([row[@"id"]isEqual:slot[@"character_id"]]){
   NSMutableDictionary *entry=(NSMutableDictionary *)find(row[@"slot_skill"],@"slot",slot[@"slot"]);if(!entry)return nil;
   entry[@"level"]=slot[@"level"];
  }
 }
 NSMutableArray *items=[NSMutableArray array];for(NSDictionary *row in payload[@"item"]){auto next=find(after[@"items"],@"master_item_id",row[@"master_item_id"]);if(next)[items addObject:next];else if(![row[@"amount"]intValue])[items addObject:row];}
 for(NSDictionary *row in after[@"items"])if(!find(items,@"master_item_id",row[@"master_item_id"]))[items addObject:row];
 payload[@"item"]=items;payload[@"equipment"]=after[@"equipment"];payload[@"user"][@"info"][@"gold"]=after[@"gold"];copy[@"wallet"]=after[@"diamond"];
 return [SAOGameplayReceiptWitness(copy,r)isEqual:after]?copy:nil;
 }@catch(NSException *){return nil;}}
NSDictionary *SAOGameplayResourcePayload(NSDictionary *r){@try{
 if(!SAOValidGameplayReceipt(r,r[@"player_id"]))return nil;NSMutableArray *gear=[NSMutableArray array],*items=[NSMutableArray array];
 for(NSDictionary *row in r[@"after"][@"equipment"])if(!find(r[@"before"][@"equipment"],@"id",row[@"id"]))[gear addObject:row];
 for(NSDictionary *row in r[@"after"][@"items"])[items addObject:@{@"id":row[@"master_item_id"],@"master_item_id":row[@"master_item_id"],@"amount":row[@"amount"]}];
 return @{@"gold":r[@"after"][@"gold"],@"diamond":r[@"after"][@"diamond"],@"item":items,@"equipment":gear,@"title":@[],@"received_gift_count":@0,@"cannot_receive_gifts":@[]};
 }@catch(NSException *){return nil;}}

NSArray *SAOGameplayMaterialRecovery(NSArray *local,NSArray *saved){@try{
 if(![local isKindOfClass:NSArray.class]||local.count>10000||!rows(saved,@"master_item_id",10000))return nil;
 NSMutableDictionary *remote=[NSMutableDictionary dictionary];NSMutableSet *seen=[NSMutableSet set];NSMutableArray *merged=[NSMutableArray array];
 for(NSDictionary *item in saved){if(!exact(item,@"master_item_id,amount")||!number(item[@"amount"],1))return nil;remote[item[@"master_item_id"]]=item;}
 for(NSDictionary *item in local){
  if(!exact(item,@"master_item_id,amount")||!number(item[@"master_item_id"],1)||!number(item[@"amount"]))return nil;
  id key=item[@"master_item_id"],verified=remote[key];
  if([seen containsObject:key]||[item[@"amount"]longLongValue]>[verified[@"amount"]longLongValue])return nil;
  [seen addObject:key];[merged addObject:verified?:item]; // Keep order and zero-balance guide objects.
 }
 for(NSDictionary *item in saved)if(![seen containsObject:item[@"master_item_id"]])[merged addObject:item];
 return merged.count<=10000?merged:nil;
 }@catch(NSException *){return nil;}}
