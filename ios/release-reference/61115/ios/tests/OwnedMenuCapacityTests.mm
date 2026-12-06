#include "../native/NativeCapacityDefaults.hpp"
#include "../native/OwnedMenuPolicy.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;
static void require(bool value){++checks;if(!value)abort();}
int main(){@autoreleasepool{
 NSDictionary *saved=@{@"current_party_id":@2,@"rank":@1,@"gold":@17,@"name":@"saved",@"party_capacity":@0};
 auto fixed=SAONativeCapacityDefaults(saved);require([fixed[@"party_capacity"]isEqual:@100]);require([saved[@"party_capacity"]isEqual:@0]);
 require([fixed[@"max_equipment_count"]isEqual:@200]);require(saved[@"max_equipment_count"]==nil);
 for(NSString *key in saved)if(![key isEqual:@"party_capacity"])require([saved[key]isEqual:fixed[key]]);
 require([SAONativeCapacityDefaults(@{})[@"party_capacity"]isEqual:@100]);
 for(NSNumber *value in @[@1,@24,@100,@200,@999,@2147483647]){auto info=@{@"party_capacity":value,@"max_equipment_count":value,@"current_party_id":@2};require(SAONativeCapacityDefaults(info)==info);}
 for(NSString *field in @[@"party_capacity",@"max_equipment_count"])
  for(id value in @[@(-1),@1.5,@YES,@2147483648,@"100",NSNull.null])require(SAONativeCapacityDefaults(@{field:value})==nil);
 auto zero=@{@"party_capacity":@100,@"max_equipment_count":@0,@"current_party_id":@2,@"gold":@17};
 auto repaired=SAONativeCapacityDefaults(zero);require([repaired[@"max_equipment_count"]isEqual:@200]);
 require([zero[@"max_equipment_count"]isEqual:@0]);require([repaired[@"current_party_id"]isEqual:@2]&&[repaired[@"gold"]isEqual:@17]);
 require(SAONativeCapacityDefaults(nil)==nil);
 for(unsigned id=0;id<32;++id){require(saomd::ownedMenuRelease(false,false,id)==false);require(saomd::ownedMenuRelease(true,false,id));require(saomd::ownedMenuRelease(false,true,id)==(id==6||id==8||id==13||id==14||id==15));}
 require(!saomd::ownedMenuRelease(false,true,1)); // no premature Mission unlock
 require(saomd::acknowledgeCurrentParty(true,true,true,7,7,2,2));
 require(!saomd::acknowledgeCurrentParty(false,true,true,7,7,2,2));
 require(!saomd::acknowledgeCurrentParty(true,false,true,7,7,2,2));
 require(!saomd::acknowledgeCurrentParty(true,true,false,7,7,2,2));
 require(!saomd::acknowledgeCurrentParty(true,true,true,8,7,2,2));
 require(!saomd::acknowledgeCurrentParty(true,true,true,0,0,2,2));
 require(!saomd::acknowledgeCurrentParty(true,true,true,7,7,1,2));
 require(!saomd::acknowledgeCurrentParty(true,true,true,7,7,0,0));
 printf("PASS: %u capacity, owner, release and formation-preservation checks.\n",checks);
}return 0;}
