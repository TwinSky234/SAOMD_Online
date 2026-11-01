#include "../native/WeaponScoutWitness.hpp"
#include <cassert>
#include <cstdio>
static NSDictionary *copy(NSDictionary *d){return [NSJSONSerialization JSONObjectWithData:[NSJSONSerialization dataWithJSONObject:d options:0 error:nil] options:NSJSONReadingMutableContainers error:nil];}
static bool rejects(NSDictionary *s,NSDictionary *t){try{SAOWeaponScoutProjectCheckpoint(s,t);return false;}catch(...){return true;}}
int main(){@autoreleasepool{
 NSArray *cases=[NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:@"ios/tests/fixtures/weapon-scout-snapshot.json"] options:0 error:nil];assert(cases.count==2);
 for(NSDictionary *f in cases){
  NSDictionary *snapshot=f[@"snapshot"],*transaction=f[@"transaction"],*expected=f[@"expected"];
  NSDictionary *original=copy(snapshot),*w=SAOWeaponScoutWitness(snapshot);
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
