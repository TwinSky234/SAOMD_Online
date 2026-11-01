#include "../native/WeaponScoutWitness.hpp"
#include "../native/NativeCapacityDefaults.hpp"
#import "../backend/SAOWeaponScoutJournal.h"
#include <cassert>
#include <cstdio>
static NSDictionary *copy(NSDictionary *d){return [NSJSONSerialization JSONObjectWithData:[NSJSONSerialization dataWithJSONObject:d options:0 error:nil] options:NSJSONReadingMutableContainers error:nil];}
static bool rejects(NSDictionary *s,NSDictionary *t){try{SAOWeaponScoutProjectCheckpoint(s,t);return false;}catch(...){return true;}}
int main(){@autoreleasepool{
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
 puts("PASS: weapon witness covers complete preserved payload, and 1/11 startup projections append once without changing formations, characters, items, titles or existing gear.");
}return 0;}
