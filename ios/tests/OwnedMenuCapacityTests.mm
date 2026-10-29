#include "../native/NativeCapacityDefaults.hpp"
#include "../native/OwnedMenuPolicy.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;
static void require(bool value){++checks;if(!value)abort();}
int main(){@autoreleasepool{
 NSDictionary *saved=@{@"current_party_id":@2,@"rank":@1,@"gold":@17,@"name":@"saved",@"party_capacity":@0};
 auto fixed=SAONativeCapacityDefaults(saved);require([fixed[@"party_capacity"]isEqual:@100]);require([saved[@"party_capacity"]isEqual:@0]);
 for(NSString *key in saved)if(![key isEqual:@"party_capacity"])require([saved[key]isEqual:fixed[key]]);
 require([SAONativeCapacityDefaults(@{})[@"party_capacity"]isEqual:@100]);
 for(NSNumber *value in @[@1,@24,@100,@999,@2147483647]){auto info=@{@"party_capacity":value,@"current_party_id":@2};require(SAONativeCapacityDefaults(info)==info);}
 for(id value in @[@(-1),@1.5,@YES,@2147483648,@"100",NSNull.null])require(SAONativeCapacityDefaults(@{@"party_capacity":value})==nil);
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
