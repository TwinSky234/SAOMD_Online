#include "../native/WeaponScoutDrawData.hpp"
#include <cassert>
#include <cstdio>
static bool rejects(NSDictionary *r,NSDictionary *receipt,NSString *owner,NSDictionary *w){
  try{SAOWeaponScoutDrawData(r,receipt,owner,w);return false;}catch(...){return true;}
}
int main(){@autoreleasepool{
  NSData *data=[NSData dataWithContentsOfFile:@"ios/tests/fixtures/weapon-scout-recovery.json"];assert(data);
  NSDictionary *f=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];assert(f);
  NSDictionary *body=SAOWeaponScoutDrawData(f[@"request"],f[@"receipt"],f[@"owner"],f[@"before"]);
  assert(body.count==1&&[body[@"data"] count]==2);
  NSArray *items=body[@"data"][@"items"];assert(items.count==1);
  assert([body[@"data"][@"remain_resource"] isEqual:@485]);
  assert([items[0][@"master_data_id"] isEqual:@1300124]&&[items[0][@"user_data_id"] isEqual:@9]);
  assert([items[0][@"is_new"] boolValue]&&[items[0][@"level"] isEqual:@1]);
  assert([items[0][@"item_type"] isEqual:@2]);
  NSDictionary *tutorial=[NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:@"ios/tests/fixtures/equipment-tutorial-recovery.json"] options:0 error:nil];assert(tutorial);
  NSDictionary *free=SAOWeaponScoutDrawData(tutorial[@"request"],tutorial[@"receipt"],tutorial[@"owner"],tutorial[@"before"]);
  assert([free[@"data"][@"items"] count]==1&&[free[@"data"][@"items"][0][@"item_type"] isEqual:@2]);
  // Conversion cannot be replayed after native application, or after even an
  // unrelated formation/character/equipment change during the HTTP request.
  assert(rejects(f[@"request"],f[@"receipt"],f[@"owner"],f[@"after"]));
  for(NSString *field in @[@"native_owner",@"formation_digest",@"character_digest",@"equipment_capacity",@"equipment",@"wallet"]){
    NSMutableDictionary *w=[f[@"before"] mutableCopy];w[field]=NSNull.null;
    assert(rejects(f[@"request"],f[@"receipt"],f[@"owner"],w));
  }
  assert(rejects(f[@"request"],f[@"receipt"],@"87654321-4321-4321-4321-cba987654321",f[@"before"]));
  NSMutableDictionary *bad=[f[@"receipt"] mutableCopy];bad[@"balance"]=@500;
  assert(rejects(f[@"request"],bad,f[@"owner"],f[@"before"]));
  assert([NSJSONSerialization isValidJSONObject:body]);
  NSDictionary *eleven=[NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:@"ios/tests/fixtures/weapon-scout-eleven.json"] options:0 error:nil];assert(eleven);
  NSDictionary *multi=SAOWeaponScoutDrawData(eleven[@"request"],eleven[@"receipt"],eleven[@"owner"],eleven[@"before"]);
  assert([multi[@"data"][@"remain_resource"] isEqual:@350]&&[multi[@"data"][@"items"] count]==11);
  for(NSUInteger i=0;i<11;++i){NSDictionary *item=multi[@"data"][@"items"][i];
    assert([item[@"user_data_id"] unsignedIntegerValue]==9+i&&[item[@"is_new"] boolValue]==(i==0));
    assert([item[@"master_data_id"] isEqual:@1300124]&&[item[@"amount"] isEqual:@1]);
    assert([item[@"item_type"] isEqual:@2]);
  }
  puts("PASS: weapon native result conversion validates receipt and exact before-state; replay and changed ownership/inventory are refused.");
}return 0;}
