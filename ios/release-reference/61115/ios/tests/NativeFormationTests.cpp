#include "../native/NativeFormation.hpp"
#include <cstdio>
#include <cstdlib>
#include <functional>
static unsigned checks;static void require(bool n){if(!n)std::abort();++checks;}
template<class T>static void put(void *p,std::size_t n,T value){std::memcpy(static_cast<unsigned char *>(p)+n,&value,sizeof(value));}
static void reject(const std::function<void()> &call){bool rejected=false;try{call();}catch(const std::exception&){rejected=true;}require(rejected);}
int main(){
 alignas(8) unsigned char api[0x180]{},user[0x158]{},one[40]{},two[40]{};
 void *parties[2]={two,one};std::vector<saomd::ScoutRosterRow> roster={{nullptr,7,35001,80,77},{nullptr,8,35002,90,77},{nullptr,9,35003,100,77}};
 put(api,0x60,static_cast<void *>(user));put(api,0x80,std::uint64_t(77));put(user,0,std::uint64_t(77));put(user,0x90,std::uint32_t(2));
 put(api,0xf8,reinterpret_cast<std::uintptr_t>(parties));put(api,0x100,reinterpret_cast<std::uintptr_t>(parties+2));put(api,0x108,reinterpret_cast<std::uintptr_t>(parties+2));
 put(one,0,std::uint32_t(1));put(two,0,std::uint32_t(2));put(one,8,std::uint64_t(77));put(two,8,std::uint64_t(77));
 put(one,0x10,std::uint32_t(7));put(two,0x10,std::uint32_t(8));put(two,0x14,std::uint32_t(7));put(two,0x1c,std::uint32_t(9));
 auto read=[&]{return saomd::readNativeFormations(api,roster);};
 auto before=std::vector<unsigned char>(api,api+sizeof(api)),beforeUser=std::vector<unsigned char>(user,user+sizeof(user));
 auto state=read();require(state.owner==77&&state.selected==2&&state.formations.size()==2);
 require(state.formations[0].id==1&&state.formations[1].id==2&&state.formations[1].characters[0]==8&&state.formations[1].characters[1]==7&&state.formations[1].assists[0]==9);
 require(saomd::missingStandardFormations(state)==std::vector<std::uint32_t>({3,4,5}));
 require(saomd::selectableFormation(state,1)&&saomd::selectableFormation(state,2)&&!saomd::selectableFormation(state,3));
 state.formations.push_back({3,{},{}});
 require(saomd::missingStandardFormations(state)==std::vector<std::uint32_t>({4,5})&&!saomd::selectableFormation(state,3));
 state.formations.back().characters[0]=9;
 require(saomd::selectableFormation(state,3)&&state.selected==2&&state.formations[1].assists[0]==9);
 require(before==std::vector<unsigned char>(api,api+sizeof(api))&&beforeUser==std::vector<unsigned char>(user,user+sizeof(user)));
 put(user,0x90,std::uint32_t(3));reject([&]{read();});put(user,0x90,std::uint32_t(2));
 put(two,0x10,std::uint32_t(0));reject([&]{read();});put(two,0x10,std::uint32_t(8));
 put(two,0x14,std::uint32_t(8));reject([&]{read();});put(two,0x14,std::uint32_t(7));
 put(two,0x1c,std::uint32_t(10));reject([&]{read();});put(two,0x1c,std::uint32_t(9));
 put(two,8,std::uint64_t(78));reject([&]{read();});put(two,8,std::uint64_t(77));
 put(two,8,std::uint64_t(0));put(one,8,std::uint64_t(0));
 auto online=read();require(online.selected==2&&online.owner==77&&online.formations[1].characters[0]==8);
 require(saomd::scoutRead<std::uint64_t>(one,8)==0&&saomd::scoutRead<std::uint64_t>(two,8)==0);
 put(two,0x14,std::uint32_t(10));reject([&]{read();});put(two,0x14,std::uint32_t(7));
 put(two,8,std::uint64_t(78));reject([&]{read();});put(two,8,std::uint64_t(0));
 roster[0].owner=78;reject([&]{read();});roster[0].owner=77;
 put(one,0,std::uint32_t(2));reject([&]{read();});put(one,0,std::uint32_t(1));
 put(user,0,std::uint64_t(78));reject([&]{read();});put(user,0,std::uint64_t(77));
 roster[0].owner=78;reject([&]{read();});roster[0].owner=77;
 put(api,0x100,reinterpret_cast<std::uintptr_t>(parties)+1);reject([&]{read();});put(api,0x100,reinterpret_cast<std::uintptr_t>(parties+2));
 require(read().selected==2&&saomd::scoutRead<std::uint32_t>(user,0x90)==2);
 auto readExtra=[&]{return saomd::readNativeExtraFormation(api,read(),roster,100);};
 require(!readExtra());
 alignas(8) unsigned char extra[40]{};
 void *extraParties[]={extra};
 auto extraStart=reinterpret_cast<std::uintptr_t>(extraParties);
 put(api,0x110,extraStart);put(api,0x118,extraStart+8);put(api,0x120,extraStart+8);
 put(extra,0,std::uint32_t(100));put(extra,0x14,std::uint32_t(8));put(extra,0x20,std::uint32_t(7));
 auto restored=readExtra();
 require(restored&&restored->id==100&&restored->characters[1]==8&&restored->assists[1]==7);
 put(extra,8,std::uint64_t(77));require(readExtra().has_value());
 put(extra,8,std::uint64_t(78));reject([&]{readExtra();});put(extra,8,std::uint64_t(77));
 put(extra,0,std::uint32_t(200));reject([&]{readExtra();});put(extra,0,std::uint32_t(100));
 put(extra,0x20,std::uint32_t(8));reject([&]{readExtra();});put(extra,0x20,std::uint32_t(7));
 put(extra,0x14,std::uint32_t(10));reject([&]{readExtra();});put(extra,0x14,std::uint32_t(8));
 put(extra,0x14,std::uint32_t(0));reject([&]{readExtra();});put(extra,0x20,std::uint32_t(0));
 require(readExtra()->characters[0]==0&&read().selected==2);
 printf("PASS: %u read-only native selected formation, all-party roster and ownership preservation assertions.\n",checks);
}
