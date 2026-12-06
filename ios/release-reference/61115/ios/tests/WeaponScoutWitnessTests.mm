#include "../native/WeaponScoutWitness.hpp"
#include "../native/NativeCapacityDefaults.hpp"
#include "../native/CompletedEquipmentGuide.hpp"
#import "../backend/SAOWeaponScoutJournal.h"
#include <cassert>
#include <cstdio>
static NSDictionary *copy(NSDictionary *d){return [NSJSONSerialization JSONObjectWithData:[NSJSONSerialization dataWithJSONObject:d options:0 error:nil] options:NSJSONReadingMutableContainers error:nil];}
static bool rejects(NSDictionary *s,NSDictionary *t){try{SAOWeaponScoutProjectCheckpoint(s,t);return false;}catch(...){return true;}}
int main(){@autoreleasepool{
 NSDictionary *free=[NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:@"ios/tests/fixtures/equipment-tutorial-recovery.json"] options:0 error:nil];assert(free);
 NSString *owner=free[@"owner"],*native=free[@"request"][@"native_owner"];
 NSDictionary *state=@{@"owner":owner,@"phase":@"ACCOUNT_BOUND",@"original_flow_revision":@1,@"original_registration":@{@"player_id":owner},
  @"tutorial_progress":@[@{@"tutorial_type":@15,@"tutorial_version":@1,@"step":@0,@"clear_state":@0}]};
 NSDictionary *transaction=@{@"owner":owner,@"phase":@"DELIVERED",@"request":free[@"request"],@"receipt":free[@"receipt"]};
 NSDictionary *prefs=@{@"tutorial_clear_state_15":@YES,@"tutorial_step_15":@0};
 NSArray *equipment=free[@"after"][@"equipment"];
 NSDictionary *stateBefore=copy(state),*prefsBefore=copy(prefs),*transactionBefore=copy(transaction);NSArray *equipmentBefore=[equipment copy];
 assert(([SAOCompletedEquipmentGuide(state,owner,prefs,transaction,native,equipment)isEqual:
  @{@"tutorial_type":@15,@"tutorial_version":@1,@"step":@1,@"clear_state":@1}]));
 // A draw/receipt alone is insufficient, and neither a foreign account nor a
 // paid draw nor a missing/replaced/duplicated equipment identity can clear it.
 for(NSDictionary *p in @[@{},@{@"tutorial_clear_state_15":@NO},@{@"tutorial_clear_state_15":@1}])
  assert(!SAOCompletedEquipmentGuide(state,owner,p,transaction,native,equipment));
 for(NSString *phase in @[@"REQUESTED",@"RECEIPT",@"APPLYING",@"CHECKPOINTED"]){auto t=[transaction mutableCopy];t[@"phase"]=phase;
  assert(!SAOCompletedEquipmentGuide(state,owner,prefs,t,native,equipment));}
 assert(!SAOCompletedEquipmentGuide(state,@"foreign",prefs,transaction,native,equipment));
 assert(!SAOCompletedEquipmentGuide(state,owner,prefs,transaction,@"123",equipment));
 assert(!SAOCompletedEquipmentGuide(state,owner,prefs,transaction,native,@[]));
 auto duplicated=[equipment mutableCopy];[duplicated addObjectsFromArray:equipment];
 assert(!SAOCompletedEquipmentGuide(state,owner,prefs,transaction,native,duplicated));
 auto replaced=(id)copy(@{@"rows":equipment});replaced[@"rows"][[equipment count]-1][@"master_equipment_id"]=@1;
 assert(!SAOCompletedEquipmentGuide(state,owner,prefs,transaction,native,replaced[@"rows"]));
 auto invalid=(id)copy(transaction);invalid[@"request"][@"mode"]=@"paid";
 assert(!SAOCompletedEquipmentGuide(state,owner,prefs,invalid,native,equipment));
 auto badState=(id)copy(state);badState[@"tutorial_progress"][0][@"clear_state"]=@1;
 assert(!SAOCompletedEquipmentGuide(badState,owner,prefs,transaction,native,equipment));
 badState=(id)copy(state);badState[@"tutorial_progress"][0][@"tutorial_version"]=@2;
 assert(!SAOCompletedEquipmentGuide(badState,owner,prefs,transaction,native,equipment));
 assert([state isEqual:stateBefore]&&[prefs isEqual:prefsBefore]&&[transaction isEqual:transactionBefore]&&[equipment isEqual:equipmentBefore]);
 NSArray *cases=[NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:@"ios/tests/fixtures/weapon-scout-snapshot.json"] options:0 error:nil];assert(cases.count==2);
 for(NSDictionary *f in cases){
  NSDictionary *snapshot=f[@"snapshot"],*transaction=f[@"transaction"],*expected=f[@"expected"];
  NSDictionary *original=copy(snapshot),*w=SAOWeaponScoutWitness(snapshot);
  // The observed phone checkpoint has zero storage. Repair only its capacity
  // before constructing a transaction; the selected formation and funds stay.
  NSMutableDictionary *zero=(id)copy(snapshot);zero[@"payload"][@"user"][@"info"][@"max_equipment_count"]=@0;
  NSDictionary *zeroBefore=copy(zero);
  zero[@"payload"][@"user"][@"info"]=SAONativeCapacityDefaults(zero[@"payload"][@"user"][@"info"]);
  NSDictionary *repairedWitness=SAOWeaponScoutWitness(zero);
  assert([repairedWitness[@"equipment_capacity"]isEqual:@200]);
  assert([zero[@"formation"]isEqual:zeroBefore[@"formation"]]&&[zero[@"preferences"]isEqual:zeroBefore[@"preferences"]]);
  assert([zero[@"payload"][@"party"]isEqual:zeroBefore[@"payload"][@"party"]]&&[zero[@"wallet"]isEqual:zeroBefore[@"wallet"]]);
  for(NSNumber *count in @[@1,@11]){
   NSMutableDictionary *request=[transaction[@"request"]mutableCopy];
   [request addEntriesFromDictionary:repairedWitness];request[@"expected_balance"]=request[@"wallet"];[request removeObjectForKey:@"wallet"];request[@"count"]=count;
   assert(SAOWeaponScoutRequestFingerprint(request));
  }
  assert([w[@"character_digest"] isEqual:transaction[@"request"][@"character_digest"]]);
  assert([w[@"formation_digest"] isEqual:transaction[@"request"][@"formation_digest"]]);
  NSDictionary *projected=SAOWeaponScoutProjectCheckpoint(snapshot,transaction);
  assert([SAOWeaponScoutWitness(projected) isEqual:expected]);
  assert([snapshot isEqual:original]&&[projected[@"preferences"] isEqual:snapshot[@"preferences"]]);
  assert([projected[@"payload"][@"party"] isEqual:snapshot[@"payload"][@"party"]]);
  assert([projected[@"payload"][@"character"] isEqual:snapshot[@"payload"][@"character"]]);
  assert([projected[@"backend_profile"] isEqual:snapshot[@"backend_profile"]]&&[projected[@"mapping"] isEqual:snapshot[@"mapping"]]);
  assert([projected[@"payload"][@"equipment"] count]==1+[transaction[@"request"][@"count"] unsignedIntegerValue]);
  assert([SAOWeaponScoutProjectCheckpoint(projected,transaction) isEqual:projected]); // crash after checkpoint: no second append
  NSMutableDictionary *next=[transaction mutableCopy];next[@"phase"]=@"CHECKPOINTED";
  assert([SAOWeaponScoutProjectCheckpoint(projected,next) isEqual:projected]);assert(rejects(snapshot,next));
  next[@"phase"]=@"RECEIPT";assert(rejects(snapshot,next)); // durable application intent required
  for(NSString *section in @[@"character",@"party",@"item",@"title",@"function_lock"]){
    NSMutableDictionary *changed=(id)copy(snapshot);[(NSMutableArray *)changed[@"payload"][section] addObject:@{@"synthetic_change":@1}];
    assert(![SAOWeaponScoutWitness(changed)[@"character_digest"] isEqual:w[@"character_digest"]]);
    assert(rejects(changed,transaction));
  }
  NSMutableDictionary *bad=(id)copy(snapshot);bad[@"payload"][@"equipment"][0][@"level"]=@21;assert(rejects(bad,transaction));
  bad=(id)copy(snapshot);bad[@"wallet"]=@499;assert(rejects(bad,transaction));
  bad=(id)copy(snapshot);bad[@"preferences"][@"OfflinePartyId"]=@1;assert(rejects(bad,transaction));
  bad=(id)copy(snapshot);[(NSMutableArray *)bad[@"payload"][@"equipment"] addObject:bad[@"payload"][@"equipment"][0]];assert(rejects(bad,transaction));
 }
 puts("PASS: verified tutorial15 completion survives a zero step counter; foreign, unfinished and mismatched rewards refused. Weapon witnesses and 1/11 startup projections preserve formations, characters, items, titles and existing gear.");
}return 0;}
