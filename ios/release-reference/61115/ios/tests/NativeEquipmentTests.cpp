#include "../native/NativeEquipment.hpp"
#include <cstdio>
#include <cstdlib>
#include <functional>
static unsigned checks;static void require(bool b){if(!b)std::abort();++checks;}
template<class T>static void put(void *p,std::size_t n,T value){std::memcpy(static_cast<unsigned char *>(p)+n,&value,sizeof(value));}
static void reject(const std::function<void()> &f){bool caught=false;try{f();}catch(const std::exception &){caught=true;}require(caught);}
int main(){
 alignas(8) unsigned char api[0x200]{},character[0x340]{},weapon[0x1b0]{},armor[0x1b0]{},spare[0x1b0]{};
 void *equipment[]={armor,weapon,spare};std::uint32_t ids[]={17,19,0};void *pointers[]={weapon,armor,nullptr};
 put(api,0x80,std::uint64_t(77));put(character,0x10,std::uint32_t(9));put(character,0x68,std::uint64_t(77));
 put(weapon,8,std::uint32_t(17));put(armor,8,std::uint32_t(19));put(spare,8,std::uint32_t(20));
 for(auto object:{weapon,armor,spare}){put(object,0xc,std::int32_t(50));put(object,0x10,std::uint32_t(1100011));}
 put(armor,0x1a8,std::uint8_t(1));
 auto setVector=[](void *object,std::size_t off,auto *begin,auto *end){put(object,off,reinterpret_cast<std::uintptr_t>(begin));put(object,off+8,reinterpret_cast<std::uintptr_t>(end));put(object,off+16,reinterpret_cast<std::uintptr_t>(end));};
 setVector(api,0x188,equipment,equipment+3);setVector(character,0x300,ids,ids+3);setVector(character,0x318,pointers,pointers+3);
 std::vector<saomd::ScoutRosterRow> roster={{character,9,35001,80,77}};auto read=[&]{return saomd::readNativeEquipment(api,roster);};
 std::vector<unsigned char> before(character,character+sizeof(character)),beforeAPI(api,api+sizeof(api));
 auto state=read();require(state.owner==77&&state.owned==std::vector<std::uint32_t>({17,19,20}));
 require(state.assignments.size()==1&&state.assignments[0].character==9&&state.assignments[0].equipment==std::array<std::uint32_t,3>{17,19,0});
 require(state.records.size()==3&&state.records[0].id==17&&state.records[0].master==1100011&&state.records[0].level==50&&!state.records[0].favorite&&state.records[1].favorite);
 require(before==std::vector<unsigned char>(character,character+sizeof(character))&&beforeAPI==std::vector<unsigned char>(api,api+sizeof(api)));
 ids[0]=21;reject([&]{read();});ids[0]=17;pointers[0]=armor;reject([&]{read();});pointers[0]=weapon;
 pointers[2]=spare;reject([&]{read();});pointers[2]=nullptr;
 put(spare,8,std::uint32_t(17));reject([&]{read();});put(spare,8,std::uint32_t(20));
 put(spare,0x10,std::uint32_t(0));reject([&]{read();});put(spare,0x10,std::uint32_t(1100011));
 put(spare,0xc,std::int32_t(0));reject([&]{read();});put(spare,0xc,std::int32_t(50));
 put(spare,0x1a8,std::uint8_t(2));reject([&]{read();});put(spare,0x1a8,std::uint8_t(0));
 equipment[2]=weapon;reject([&]{read();});equipment[2]=spare;
 put(character,0x68,std::uint64_t(78));reject([&]{read();});put(character,0x68,std::uint64_t(77));
 roster[0].id=10;reject([&]{read();});roster[0].id=9;
 put(character,0x308,reinterpret_cast<std::uintptr_t>(ids+2));reject([&]{read();});put(character,0x308,reinterpret_cast<std::uintptr_t>(ids+3));
 put(api,0x190,reinterpret_cast<std::uintptr_t>(equipment)+1);reject([&]{read();});put(api,0x190,reinterpret_cast<std::uintptr_t>(equipment+3));
 roster.push_back(roster[0]);reject([&]{read();});roster.pop_back();
 ids[0]=ids[1]=0;pointers[0]=pointers[1]=nullptr;require(read().assignments[0].equipment==std::array<std::uint32_t,3>{0,0,0});
 require(saomd::scoutRead<std::uint64_t>(character,0x68)==77); // Original ownership retained.
 auto preserved=read(),after=preserved;after.assignments.push_back({999,{}});
 require(saomd::equipmentPreservedByCharacterScout(preserved,after));
 after.records[0].level++;require(!saomd::equipmentPreservedByCharacterScout(preserved,after));after=preserved;
 after.assignments[0].equipment[0]=123;require(!saomd::equipmentPreservedByCharacterScout(preserved,after));after=preserved;
 after.assignments.push_back({999,{123,0,0}});require(!saomd::equipmentPreservedByCharacterScout(preserved,after));
 printf("PASS: %u native equipment assignment, original ID/pointer consistency and read-only preservation assertions.\n",checks);
}
