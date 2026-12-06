#include "../native/NativeFormationData.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;static void require(bool n){if(!n)std::abort();++checks;}
int main(){@autoreleasepool{
 saomd::NativeFormationState state{77,2,{{1,{7,0,0},{0,0,0}},{2,{8,7,0},{9,0,0}}}};
 auto result=SAONativeFormationWitness(state);NSString *digest=result[@"formation_digest"];
 require([digest isEqual:@"0061ce312650e35aed12b8fc2d116927a50fe5dd72772ddb035772ccee5ccfa4"]);
 require([result[@"selected_formation"]isEqual:@2]&&[result[@"formations"][1][@"characters"]isEqual:@[@8,@7,@0]]);
 require([SAONativeFormationWitness(state)[@"formation_digest"]isEqual:digest]);
 state.selected=1;require(![SAONativeFormationWitness(state)[@"formation_digest"]isEqual:digest]);state.selected=2;
 state.formations[1].assists[0]=7;require(![SAONativeFormationWitness(state)[@"formation_digest"]isEqual:digest]);state.formations[1].assists[0]=9;
 state.owner=UINT64_MAX;require([SAONativeFormationWitness(state)[@"native_owner"]isEqual:@"18446744073709551615"]);
 require(state.selected==2&&state.formations[1].characters[0]==8&&state.formations[1].assists[0]==9);
 printf("PASS: %u native formation digest, selected-ID/assist drift and 64-bit owner serialization assertions.\n",checks);
}return 0;}
