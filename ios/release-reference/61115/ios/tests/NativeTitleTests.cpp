#include "../native/NativeTitles.hpp"
#include <cstdio>
#include <cstdlib>
#include <functional>
static unsigned checks;static void require(bool n){if(!n)std::abort();++checks;}
template<class T>static void put(void *p,std::size_t n,T v){std::memcpy(static_cast<unsigned char *>(p)+n,&v,sizeof(v));}
static std::uint32_t get(const void *p){return saomd::scoutRead<std::uint32_t>(p,0);}
static void reject(std::function<void()> f){bool bad=false;try{f();}catch(const std::exception&){bad=true;}require(bad);}
int main(){alignas(8) unsigned char api[0x400]{},a[128]{},b[128]{};void *rows[]={b,a};std::uint32_t parties[]={2,5};
 auto addr=[](void *p){return reinterpret_cast<std::uintptr_t>(p);};
 require(saomd::readNativeTitles(api,get).empty());reject([&]{saomd::readNativeTitles(nullptr,get);});reject([&]{saomd::readNativeTitles(api,nullptr);});
 put(api,0x1a8,addr(rows));put(api,0x1b0,addr(rows+2));put(api,0x1b8,addr(rows+2));
 put(a,0x10,std::uint32_t(777));put(a,0x38,std::uint32_t(101));put(a,0x64,std::uint32_t(1));put(a,0x60,std::int32_t(123));
 put(a,0x68,addr(parties));put(a,0x70,addr(parties+2));put(a,0x78,addr(parties+2));
 put(b,0x10,UINT32_MAX);put(b,0x38,std::uint32_t(101));
 auto before=std::vector<unsigned char>(api,api+sizeof(api)),recordBefore=std::vector<unsigned char>(a,a+128);
 auto read=[&]{return saomd::readNativeTitles(api,get);};auto t=read();require(t.size()==2&&t[0].id==777&&t[1].id==UINT32_MAX&&t[0].master==101&&t[1].master==101);
 require(t[0].slot==1&&t[0].received==123&&t[0].parties==std::vector<std::uint32_t>({2,5}));
 put(b,0x10,std::uint32_t(777));reject([&]{read();});put(b,0x10,UINT32_MAX);
 put(a,0x38,std::uint32_t(0));reject([&]{read();});put(a,0x38,std::uint32_t(101));
 put(a,0x70,addr(parties)+1);reject([&]{read();});put(a,0x70,addr(parties+2));
 put(api,0x1b0,addr(rows+2)+1);reject([&]{read();});put(api,0x1b0,addr(rows+2));
 require(before==std::vector<unsigned char>(api,api+sizeof(api))&&recordBefore==std::vector<unsigned char>(a,a+128));
 put(b,0x64,std::uint32_t(1));
 reject([&]{saomd::normalizeNativeDisplayTitleSlots(api,3,get);});
 require(read()[0].slot==1&&read()[1].slot==1);
 saomd::normalizeNativeDisplayTitleSlots(api,UINT32_MAX,get);
 require(read()[0].slot==0&&read()[1].slot==1&&read()[0].parties==std::vector<std::uint32_t>({2,5}));
 put(a,0x64,std::uint32_t(2));
 saomd::normalizeNativeDisplayTitleSlots(api,0,get);
 require(read()[0].slot==2&&read()[1].slot==0&&read()[0].parties==std::vector<std::uint32_t>({2,5}));
 alignas(8) std::uint32_t missionA[]={1001,1},missionB[]={1002,2};void *missions[]={missionB,missionA};
 put(api,0x390,addr(missions));put(api,0x398,addr(missions+2));put(api,0x3a0,addr(missions+2));
 auto m=saomd::readNativeMissionStatuses(api,false);require(m.size()==2&&m[0].id==1001&&m[0].status==1&&m[1].status==2);
 require(saomd::readNativeMissionStatuses(api,true).empty());
 missionB[0]=1001;reject([&]{saomd::readNativeMissionStatuses(api,false);});missionB[0]=1002;
 missionA[1]=UINT32_MAX;require(saomd::readNativeMissionStatuses(api,false)[0].status==UINT32_MAX);
 printf("PASS: %u read-only protected title identities, metadata, party references and mission-status assertions.\n",checks);
}
