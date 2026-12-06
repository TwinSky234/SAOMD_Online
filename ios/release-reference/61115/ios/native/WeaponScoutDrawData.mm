#include "WeaponScoutDrawData.hpp"
#import "../backend/SAOWeaponScoutJournal.h"
#include <stdexcept>
NSDictionary *SAOWeaponScoutDrawData(NSDictionary *request,NSDictionary *receipt,
                                   NSString *owner,NSDictionary *liveBefore){
  NSDictionary *after=SAOWeaponScoutExpectedWitness(request,receipt,owner);
  if(!after||![liveBefore isKindOfClass:NSDictionary.class])
    throw std::invalid_argument("Weapon receipt is unavailable");
  NSMutableDictionary *expected=[after mutableCopy];
  expected[@"wallet"]=request[@"expected_balance"];
  expected[@"equipment"]=request[@"equipment"];
  if(![expected isEqual:liveBefore])
    throw std::invalid_argument("Weapon Scout owner or saved inventory changed");
  NSMutableSet *masters=[NSMutableSet set];
  for(NSDictionary *row in request[@"equipment"])[masters addObject:row[@"master_equipment_id"]];
  NSMutableArray *items=[NSMutableArray array];
  for(NSDictionary *row in receipt[@"results"]){
    NSNumber *master=row[@"master_equipment_id"],*native=row[@"native_id"];
    BOOL isNew=![masters containsObject:master];[masters addObject:master];
    // Lottery type (1 paid / 5 tutorial) selects the grant consumer. Result
    // item_type is a separate enum: 2 selects Equipment in both the original
    // animation (345bb0) and result UI (729e0c). Type 1 looks in Item masters.
    [items addObject:@{@"master_data_id":master,@"user_data_id":native,@"id":native,
      @"character_replace_item_id":@0,@"replace_item_amount":@0,
      @"item_type":@2,@"amount":@1,@"total":@1,@"animation_rarity":row[@"rarity"],
      @"level":@1,@"is_new":@(isNew),@"is_evolution":@NO}];
  }
  return @{@"data":@{@"items":items,@"remain_resource":receipt[@"balance"]}};
}
