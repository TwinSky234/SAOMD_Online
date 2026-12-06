#include "ClaimData.hpp"
#include <stdexcept>
static long long number(id n,long long low,long long high) {
  if(![n isKindOfClass:NSNumber.class] || CFGetTypeID((__bridge CFTypeRef)n)==CFBooleanGetTypeID() ||
     [n doubleValue]<low || [n doubleValue]>high || [n doubleValue]!=[n longLongValue])
    throw std::invalid_argument("Invalid claim receipt integer");
  return [n longLongValue];
}
static NSArray *IDs(id input) {
  if(![input isKindOfClass:NSArray.class] || [input count]>100)throw std::invalid_argument("Invalid claim IDs");
  NSMutableSet *seen=[NSMutableSet set];
  for(id n in input){number(n,1,UINT32_MAX);if([seen containsObject:n])throw std::invalid_argument("Duplicate claim ID");[seen addObject:n];}
  return input;
}
NSDictionary *SAOClaimNativeData(NSDictionary *reply,NSString *kind,NSArray *selection,BOOL all) {
  if(![reply isKindOfClass:NSDictionary.class] || ![reply[@"operation"] isEqual:@"claim"] || ![reply[@"kind"] isEqual:kind] ||
     ![@[@"normal",@"daily",@"gifts"] containsObject:kind])throw std::invalid_argument("Wrong claim receipt kind");
  IDs(selection);NSArray *received=IDs(reply[@"ids"]);
  for(id n in received)if((selection.count || [kind isEqual:@"gifts"]) && ![selection containsObject:n])
    throw std::invalid_argument("Claim receipt contains unrequested ID");
  if(!all && selection.count!=1)throw std::invalid_argument("Single claim selection missing");
  NSDictionary *source=reply[@"current"];
  if(![source isKindOfClass:NSDictionary.class])throw std::invalid_argument("Missing current claim rewards");
  for(id key in source)if(![@[@"diamond",@"item",@"title",@"gold",@"equipment"] containsObject:key])
    throw std::invalid_argument("Unsupported reward/profile field");
  number(source[@"diamond"],0,INT32_MAX);
  NSNumber *wallet=reply[@"ios_authoritative_diamonds"];number(wallet,0,INT32_MAX);
  number(reply[@"received_diamonds"],0,INT32_MAX);
  NSMutableDictionary *current=[@{@"diamond":wallet} mutableCopy];
  if(source[@"gold"]){
    if(![kind isEqual:@"gifts"]||!received.count)throw std::invalid_argument("Unexpected Col claim");
    number(source[@"gold"],1,INT32_MAX);current[@"gold"]=source[@"gold"];
  }
  if(source[@"equipment"]){
    if(![kind isEqual:@"gifts"]||!received.count||![source[@"equipment"]isKindOfClass:NSArray.class]||
       ![source[@"equipment"]count]||[source[@"equipment"]count]>100)
      throw std::invalid_argument("Invalid Gift Box equipment");
    NSMutableArray *gear=[NSMutableArray array];NSMutableSet *seen=[NSMutableSet set];
    for(id row in source[@"equipment"]){
      if(![row isKindOfClass:NSDictionary.class]||[seen containsObject:row[@"id"]]||
         ![row[@"favorite"]isEqual:@NO])throw std::invalid_argument("Invalid gift equipment record");
      number(row[@"id"],1,INT32_MAX);number(row[@"master_equipment_id"],1,INT32_MAX);number(row[@"level"],1,1);
      [seen addObject:row[@"id"]];
      [gear addObject:@{@"id":row[@"id"],@"master_equipment_id":row[@"master_equipment_id"],@"level":@1,@"favorite":@NO}];
    }
    current[@"equipment"]=gear;
  }
  id freshItems=reply[@"ios_authoritative_items"];
  if(![freshItems isKindOfClass:NSArray.class] || [freshItems count]>512)
    throw std::invalid_argument("Missing authoritative item quantities");
  NSMutableDictionary *quantities=[NSMutableDictionary dictionary];
  for(id r in freshItems){
    if(![r isKindOfClass:NSDictionary.class])throw std::invalid_argument("Invalid refreshed item");
    number(r[@"master_item_id"],1,INT32_MAX);number(r[@"amount"],0,INT32_MAX);
    if(quantities[r[@"master_item_id"]])throw std::invalid_argument("Duplicate refreshed item");
    quantities[r[@"master_item_id"]]=r[@"amount"];
  }
  for(NSString *key in @[@"item",@"title"]) {
    id rows=source[key];
    if(![rows isKindOfClass:NSArray.class] || [rows count]>512)throw std::invalid_argument("Invalid claimed item/title list");
    NSMutableArray *output=[NSMutableArray array];NSMutableSet *seen=[NSMutableSet set];
    for(id row in rows) {
      if(![row isKindOfClass:NSDictionary.class])throw std::invalid_argument("Invalid claimed item/title record");
      NSNumber *recordID=row[@"id"];number(recordID,1,INT32_MAX);
      if([seen containsObject:recordID])throw std::invalid_argument("Duplicate claimed record");[seen addObject:recordID];
      if([key isEqual:@"item"]) {
        number(row[@"master_item_id"],1,INT32_MAX);number(row[@"amount"],0,INT32_MAX);
        NSNumber *fresh=quantities[row[@"master_item_id"]];
        if(!fresh)throw std::invalid_argument("Missing refreshed item quantity");
        [output addObject:@{@"id":recordID,@"master_item_id":row[@"master_item_id"],@"amount":fresh}];
      }else {
        number(row[@"master_title_id"],1,INT32_MAX);
        [output addObject:@{@"id":recordID,@"master_title_id":row[@"master_title_id"],@"slot_id":@0}];
      }
    }
    current[key]=output;
  }
  if([current[@"item"] count]!=quantities.count)throw std::invalid_argument("Unrequested refreshed item");
  if([kind isEqual:@"gifts"]) {
    number(reply[@"received_gift_count"],0,100);NSArray *failed=IDs(reply[@"cannot_receive_gifts"]);
    if([reply[@"received_gift_count"] unsignedIntegerValue]!=received.count)throw std::invalid_argument("Gift receipt count mismatch");
    for(id n in failed)if(![selection containsObject:n] || [received containsObject:n])throw std::invalid_argument("Invalid failed Gift IDs");
    // Original42d06c subtracts requested IDs minus failed IDs, rather than
    // trusting received_gift_count. Require the same complete partition.
    if(selection.count!=received.count+failed.count)throw std::invalid_argument("Gift receipt omits selected IDs");
    for(id n in selection)if(![received containsObject:n]&&![failed containsObject:n])throw std::invalid_argument("Gift receipt partition mismatch");
    current[@"received_gift_count"]=reply[@"received_gift_count"];current[@"cannot_receive_gifts"]=failed;
    return current;
  }
  number(reply[@"unreceived_gift_count"],0,INT32_MAX);
  return @{@"id":received.firstObject?:@0,@"ids":received,@"rank_point":@{},@"received_rewards":current,
    @"new_added_gift_count":reply[@"unreceived_gift_count"]};
}

static void claimNeed(bool value){if(!value)throw std::invalid_argument("Native claim requires reconciliation");}
static void claimKeys(id value,NSArray *keys){claimNeed([value isKindOfClass:NSDictionary.class]&&[value count]==keys.count);for(id key in value)claimNeed([keys containsObject:key]);}
static NSArray *claimSorted(NSArray *rows,NSString *key){return [rows sortedArrayUsingDescriptors:@[[NSSortDescriptor sortDescriptorWithKey:key ascending:YES]]];}
NSDictionary *SAOClaimWitness(NSDictionary *s){
 NSArray *fields=@[@"native_owner",@"formation_digest",@"wallet",@"items",@"titles",@"normal_missions",@"daily_missions",@"gift_count"];
 claimNeed([s isKindOfClass:NSDictionary.class]);
 if(s[@"gold"])fields=[fields arrayByAddingObject:@"gold"];
 if(s[@"equipment"])fields=[fields arrayByAddingObject:@"equipment"];
 claimKeys(s,fields);
 NSString *owner=s[@"native_owner"],*formation=s[@"formation_digest"];
 claimNeed([owner isKindOfClass:NSString.class]&&[owner rangeOfString:@"^(0|[1-9][0-9]{0,19})$" options:NSRegularExpressionSearch].location!=NSNotFound);
 claimNeed(owner.length<20||[owner compare:@"18446744073709551615"]!=NSOrderedDescending);
 claimNeed([formation isKindOfClass:NSString.class]&&[formation rangeOfString:@"^[a-f0-9]{64}$" options:NSRegularExpressionSearch].location!=NSNotFound);
 number(s[@"wallet"],0,INT32_MAX);number(s[@"gift_count"],0,INT32_MAX);
 NSMutableDictionary *out=[@{@"native_owner":[owner copy],@"formation_digest":[formation copy],@"wallet":s[@"wallet"],@"gift_count":s[@"gift_count"]}mutableCopy];
 if(s[@"gold"]){number(s[@"gold"],0,INT32_MAX);out[@"gold"]=s[@"gold"];}
 for(NSString *group in @[@"items",@"titles",@"normal_missions",@"daily_missions"]){
  NSArray *rows=s[group];claimNeed([rows isKindOfClass:NSArray.class]&&rows.count<=10000);NSMutableArray *copy=[NSMutableArray array];NSMutableSet *seen=[NSMutableSet set];
  NSString *idKey=[group isEqual:@"items"]?@"master_item_id":@"id";
  for(NSDictionary *row in rows){claimNeed([row isKindOfClass:NSDictionary.class]);number(row[idKey],1,UINT32_MAX);claimNeed(![seen containsObject:row[idKey]]);[seen addObject:row[idKey]];
   if([group isEqual:@"items"]){claimKeys(row,@[@"master_item_id",@"amount"]);number(row[@"amount"],0,INT32_MAX);[copy addObject:@{@"master_item_id":row[idKey],@"amount":row[@"amount"]}];}
   else if([group isEqual:@"titles"]){claimKeys(row,@[@"id",@"master_title_id",@"slot_id",@"received_time",@"party_ids"]);
    number(row[@"master_title_id"],1,UINT32_MAX);number(row[@"slot_id"],0,UINT32_MAX);number(row[@"received_time"],INT32_MIN,INT32_MAX);
    NSArray *parties=row[@"party_ids"];claimNeed([parties isKindOfClass:NSArray.class]&&parties.count<=128);for(id n in parties)number(n,0,UINT32_MAX);
    [copy addObject:@{@"id":row[idKey],@"master_title_id":row[@"master_title_id"],@"slot_id":row[@"slot_id"],@"received_time":row[@"received_time"],@"party_ids":[parties copy]}];
   }else{claimKeys(row,@[@"id",@"status"]);number(row[@"status"],0,UINT32_MAX);[copy addObject:@{@"id":row[idKey],@"status":row[@"status"]}];}
  }
  out[group]=claimSorted(copy,idKey);
 }
 if(s[@"equipment"]){
  NSArray *rows=s[@"equipment"];claimNeed([rows isKindOfClass:NSArray.class]&&rows.count<=10000);
  NSMutableSet *seen=[NSMutableSet set];
  for(NSDictionary *row in rows){
   claimKeys(row,@[@"id",@"master_equipment_id",@"level",@"favorite"]);
   number(row[@"id"],1,INT32_MAX);number(row[@"master_equipment_id"],1,INT32_MAX);number(row[@"level"],1,1000);
   claimNeed([row[@"favorite"]isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)row[@"favorite"])==CFBooleanGetTypeID());
   claimNeed(![seen containsObject:row[@"id"]]);[seen addObject:row[@"id"]];
  }
  out[@"equipment"]=claimSorted(rows,@"id");
 }
 return [out copy];
}
NSDictionary *SAOClaimExpectedWitness(NSDictionary *reply,NSString *kind,NSArray *selection,BOOL all,NSDictionary *source){
 NSDictionary *before=SAOClaimWitness(source),*native=SAOClaimNativeData(reply,kind,selection,all);
 NSDictionary *rewards=[kind isEqual:@"gifts"]?native:native[@"received_rewards"];
 NSMutableDictionary *after=[before mutableCopy];after[@"wallet"]=rewards[@"diamond"];
 if(rewards[@"gold"]){claimNeed(before[@"gold"]!=nil);after[@"gold"]=rewards[@"gold"];}
 NSMutableDictionary *items=[NSMutableDictionary dictionary];for(NSDictionary *row in before[@"items"])items[row[@"master_item_id"]]=row;
 for(NSDictionary *row in rewards[@"item"])items[row[@"master_item_id"]]=@{@"master_item_id":row[@"master_item_id"],@"amount":row[@"amount"]};
 after[@"items"]=items.allValues;
 NSMutableDictionary *titles=[NSMutableDictionary dictionary];for(NSDictionary *row in before[@"titles"])titles[row[@"id"]]=row;
 for(NSDictionary *row in rewards[@"title"]){claimNeed(!titles[row[@"id"]]);titles[row[@"id"]]=@{@"id":row[@"id"],@"master_title_id":row[@"master_title_id"],@"slot_id":@0,@"received_time":@0,@"party_ids":@[]};}
 after[@"titles"]=titles.allValues;
 if(rewards[@"equipment"]){
  claimNeed(before[@"equipment"]!=nil);
  after[@"equipment"]=[before[@"equipment"] arrayByAddingObjectsFromArray:rewards[@"equipment"]];
 }
 NSArray *received=IDs(reply[@"ids"]);
 if([kind isEqual:@"gifts"]){auto remaining=[before[@"gift_count"]longLongValue]-(long long)received.count;claimNeed(remaining>=0);after[@"gift_count"]=@(remaining);}
 else{NSString *group=[kind isEqual:@"daily"]?@"daily_missions":@"normal_missions";NSMutableArray *rows=[NSMutableArray array];
  NSArray *targets=all?received:selection;
  for(NSDictionary *row in before[group])[rows addObject:[targets containsObject:row[@"id"]]?@{@"id":row[@"id"],@"status":@2}:row];after[group]=rows;}
 return SAOClaimWitness(after);
}
