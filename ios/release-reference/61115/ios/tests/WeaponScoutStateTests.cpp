#include <map>
#include "../native/WeaponScoutState.hpp"
#include <cassert>
#include <cstdio>
int main(){
 using namespace saomd;
 NativeEquipmentState before{10001,{8},{{4,{8,0,0}}},{{8,1100011,20,true}}};
 auto after=before;after.owned.push_back(9);after.records.push_back({9,1300124,1,false});
 std::vector<NativeEquipmentRecord> granted{{9,1300124,1,false}};
 assert(weaponScoutReadback(before,after,granted));
 assert(!weaponScoutReadback(after,after,granted)); // no replay merely to show animation
 auto changed=after;changed.assignments[0].equipment[0]=9;assert(!weaponScoutReadback(before,changed,granted));
 changed=after;changed.records[0].favorite=false;assert(!weaponScoutReadback(before,changed,granted));
 changed=after;changed.records[0].level=1;assert(!weaponScoutReadback(before,changed,granted));
 changed=after;changed.records[1].master=1400124;assert(!weaponScoutReadback(before,changed,granted));
 changed=after;changed.owner=10002;assert(!weaponScoutReadback(before,changed,granted));
 changed=after;changed.owned.push_back(10);assert(!weaponScoutReadback(before,changed,granted));
 assert(!weaponScoutReadback(before,after,{{8,1300124,1,false}}));
 after=before;granted.clear();
 for(unsigned id=9;id<20;++id){granted.push_back({id,1300124,1,false});after.owned.push_back(id);after.records.push_back(granted.back());}
 assert(weaponScoutReadback(before,after,granted)); // eleven copies are eleven owned instances
 after.records.pop_back();after.owned.pop_back();assert(!weaponScoutReadback(before,after,granted));
 puts("PASS: weapon readback preserves existing gear/assignments and requires every distinct receipt instance exactly once.");
}
