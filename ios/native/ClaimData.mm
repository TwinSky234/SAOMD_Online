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
  for(id key in source)if(![@[@"diamond",@"item",@"title"] containsObject:key])
    throw std::invalid_argument("Unsupported reward/profile field");
  number(source[@"diamond"],0,INT32_MAX);
  NSNumber *wallet=reply[@"ios_authoritative_diamonds"];number(wallet,0,INT32_MAX);
  number(reply[@"received_diamonds"],0,INT32_MAX);
  NSMutableDictionary *current=[@{@"diamond":wallet} mutableCopy];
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
    current[@"received_gift_count"]=reply[@"received_gift_count"];current[@"cannot_receive_gifts"]=failed;
    return current;
  }
  number(reply[@"unreceived_gift_count"],0,INT32_MAX);
  return @{@"id":received.firstObject?:@0,@"ids":received,@"rank_point":@{},@"received_rewards":current,
    @"new_added_gift_count":reply[@"unreceived_gift_count"]};
}
