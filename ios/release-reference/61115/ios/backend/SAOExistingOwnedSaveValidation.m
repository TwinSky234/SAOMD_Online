#import "SAOExistingOwnedSaveValidation.h"
#import <CommonCrypto/CommonDigest.h>
static BOOL integer(id n,long long low,unsigned long long high){return [n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&
  [n doubleValue]>=(double)low&&[n doubleValue]<=(double)high&&[n doubleValue]==[n longLongValue];}
static BOOL signed32(id n){return integer(n,INT32_MIN,INT32_MAX);}
static BOOL ownedUnsigned32(id n){return integer(n,0,UINT32_MAX);}
static BOOL array(id a,NSUInteger max){return [a isKindOfClass:NSArray.class]&&[a count]<=max;}
static BOOL hashMatches(NSDictionary *body,NSString *key){
  if(![body[key]isKindOfClass:NSString.class]||[body[key]length]!=64)return NO;NSMutableDictionary *plain=[body mutableCopy];[plain removeObjectForKey:key];
  NSData *data=[NSJSONSerialization dataWithJSONObject:plain options:NSJSONWritingSortedKeys error:nil];if(!data)return NO;
  unsigned char out[CC_SHA256_DIGEST_LENGTH];CC_SHA256(data.bytes,(CC_LONG)data.length,out);NSMutableString *s=[NSMutableString string];
  for(unsigned i=0;i<sizeof(out);++i)[s appendFormat:@"%02x",out[i]];return [s isEqual:body[key]];
}
static BOOL sortie(id row,BOOL dungeon){
  if(![row isKindOfClass:NSDictionary.class]||[row count]!=4)return NO;
  return ownedUnsigned32(row[dungeon?@"master_event_id":@"quest_key"])&&signed32(row[@"used_count"])&&signed32(row[@"dead_count"])&&signed32(row[dungeon?@"limit_sortie_time":@"limit"]);
}
BOOL SAOExistingOwnedSaveValid(NSDictionary *characters,NSDictionary *inventory,NSDictionary *formation,NSDictionary *equipment){
  if(![formation isKindOfClass:NSDictionary.class]||![formation[@"native_owner"]isKindOfClass:NSString.class]||
     ![equipment isKindOfClass:NSDictionary.class]||!array(equipment[@"assignments"],10000))return NO;
  if(![characters isKindOfClass:NSDictionary.class]||characters.count!=6||![characters[@"schema"]isEqual:@2]||
     ![characters[@"scope"]isEqual:@"build609-native-character-save-witness"]||![characters[@"complete_character_export"]isEqual:@NO]||
     ![characters[@"native_owner"]isEqual:formation[@"native_owner"]]||!array(characters[@"records"],10000)||![characters[@"records"]count])return NO;
  NSMutableSet *ids=[NSMutableSet set],*masters=[NSMutableSet set];
  for(id row in characters[@"records"]){
    if(![row isKindOfClass:NSDictionary.class]||[row count]!=24||!integer(row[@"id"],1,INT32_MAX)||!integer(row[@"master_character_id"],1,INT32_MAX)||
       !integer(row[@"level"],1,1000)||[ids containsObject:row[@"id"]]||[masters containsObject:row[@"master_character_id"]])return NO;
    [ids addObject:row[@"id"]];[masters addObject:row[@"master_character_id"]];
    for(NSString *key in @[@"exp",@"max_exp",@"unlocked_limit_break_node_count",@"unlocked_ability_release_level",@"selected_illustration_number",@"selected_color_number"])
      if(!integer(row[key],0,INT32_MAX))return NO;
    for(NSString *key in @[@"evolution_master_character_id",@"condition_status_main",@"condition_status_assist"])
      if(!ownedUnsigned32(row[key]))return NO;
    if(![row[@"is_used_restricted_item"]isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)row[@"is_used_restricted_item"])!=CFBooleanGetTypeID())return NO;
    if(![row[@"disable_acceleration_skill"]isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)row[@"disable_acceleration_skill"])!=CFBooleanGetTypeID())return NO;
    for(NSString *key in @[@"native_active_skill_master_ids",@"native_passive_skill_master_ids"]){if(!array(row[key],3))return NO;for(id n in row[key])if(!ownedUnsigned32(n))return NO;}
    for(NSString *key in @[@"native_active_skill_levels",@"native_passive_skill_status",@"native_ability_values"]){
      id values=row[key];NSUInteger expected=[key isEqual:@"native_ability_values"]?10:3;if(!array(values,expected)||[values count]!=expected)return NO;
      for(id n in values)if([key isEqual:@"native_ability_values"]?!signed32(n):!ownedUnsigned32(n))return NO;
    }
    for(NSString *key in @[@"master_character_evolve_item_group_id",@"selectable_color_number"]){if(!array(row[key],4096))return NO;for(id n in row[key])if(!ownedUnsigned32(n))return NO;}
    if(!array(row[@"slot_skill"],4096)||!array(row[@"sortie_status"],4096)||!sortie(row[@"dungeon_status"],YES))return NO;
    for(id s in row[@"slot_skill"])if(![s isKindOfClass:NSDictionary.class]||[s count]!=4||!ownedUnsigned32(s[@"slot"])||!ownedUnsigned32(s[@"master_slot_skill_id"])||!signed32(s[@"level"])||!signed32(s[@"max_level"]))return NO;
    for(id s in row[@"sortie_status"])if(!sortie(s,NO))return NO;
  }
  NSMutableSet *equippedCharacters=[NSMutableSet set];for(id row in equipment[@"assignments"]){
    if(![row isKindOfClass:NSDictionary.class]||!integer(row[@"character"],1,INT32_MAX)||[equippedCharacters containsObject:row[@"character"]])return NO;
    [equippedCharacters addObject:row[@"character"]];}
  if(![ids isEqualToSet:equippedCharacters]||!hashMatches(characters,@"character_digest"))return NO;
  if(![inventory isKindOfClass:NSDictionary.class]||inventory.count!=6||![inventory[@"schema"]isEqual:@1]||
     ![inventory[@"scope"]isEqual:@"build609-native-item-wallet-witness"]||![inventory[@"native_owner"]isEqual:formation[@"native_owner"]]||
     !integer(inventory[@"diamonds"],0,INT32_MAX)||!array(inventory[@"items"],10000))return NO;
  [ids removeAllObjects];for(id row in inventory[@"items"]){if(![row isKindOfClass:NSDictionary.class]||[row count]!=2||!integer(row[@"master_item_id"],1,INT32_MAX)||
      !integer(row[@"amount"],0,INT32_MAX)||[ids containsObject:row[@"master_item_id"]])return NO;[ids addObject:row[@"master_item_id"]];}
  return hashMatches(inventory,@"inventory_digest");
}
