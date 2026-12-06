#include "../native/NativeCharacterSave.hpp"
#include <cstdio>
#include <cstdlib>
#include <functional>
static unsigned checks;static void require(bool b){if(!b)std::abort();++checks;}
template<class T>static void put(void *p,std::size_t n,T value){std::memcpy(static_cast<unsigned char *>(p)+n,&value,sizeof(value));}
static void reject(const std::function<void()> &f){bool caught=false;try{f();}catch(const std::exception &){caught=true;}require(caught);}
static std::uint32_t master(const void *p){require(saomd::scoutRead<std::uint32_t>(p,0)==0xf1f1);return saomd::scoutRead<std::uint32_t>(p,4);}
static std::int32_t number(const void *p){require(saomd::scoutRead<std::uint32_t>(p,0)==0xf2f2);return saomd::scoutRead<std::int32_t>(p,4);}
static std::uint32_t passive(const void *p){require(saomd::scoutRead<std::uint32_t>(p,0)==0xf3f3);return saomd::scoutRead<std::uint32_t>(p,4);}
static std::uint8_t flag(const void *p){require(saomd::scoutRead<std::uint32_t>(p,0)==0xf4f4);return saomd::scoutRead<std::uint8_t>(p,4);}
static std::vector<std::uint32_t> activeIDs(const void *,std::uint32_t mode){require(mode==1);return {101,102,103};}
static std::vector<std::uint32_t> passiveIDs(const void *){return {201,202};}
int main(){
 alignas(8) unsigned char api[0x650]{},object[0x830]{};void *pointers[]={object};
 auto protectedField=[&](std::size_t off,std::uint32_t marker,std::uint32_t value){put(object,off,marker);put(object,off+4,value);};
 put(api,0x80,UINT64_MAX);put(object,0x68,UINT64_MAX);put(object,0x10,std::uint32_t(41));
 put(api,0xe0,reinterpret_cast<std::uintptr_t>(pointers));put(api,0xe8,reinterpret_cast<std::uintptr_t>(pointers+1));put(api,0xf0,reinterpret_cast<std::uintptr_t>(pointers+1));
 protectedField(0x18,0xf1f1,35001);protectedField(0x70,0xf2f2,80);protectedField(0x98,0xf2f2,1234);
 protectedField(0x268,0xf2f2,2);protectedField(0x290,0xf2f2,3);protectedField(0x2d8,0xf4f4,1);
 for(std::size_t i=0;i<10;++i)protectedField(0xc8+i*0x28,0xf2f2,100+i);
 for(std::size_t i=0;i<3;++i){protectedField(0x330+i*0x28,0xf1f1,6+i);protectedField(0x3a8+i*0x28,0xf3f3,UINT32_MAX-i);}
 put(object,0xc0,std::int32_t(5000));put(object,0x2cc,std::int32_t(1));put(object,0x790,std::uint32_t(35002));
 put(object,0x7c8,std::int32_t(0));put(object,0x7e8,std::uint32_t(0x102));put(object,0x7ec,std::uint32_t(0x204));
 auto before=std::vector<unsigned char>(object,object+sizeof(object)),beforeAPI=std::vector<unsigned char>(api,api+sizeof(api));
 auto read=[&]{return saomd::readNativeCharacterSave(api,master,number,passive,flag,activeIDs,passiveIDs);};auto state=read();const auto &r=state.records.at(0);
 require(state.owner==UINT64_MAX&&r.id==41&&r.master==35001&&r.level==80&&r.exp==1234&&r.maxExp==5000);
 require(r.limitBreak==2&&r.abilityRelease==3&&r.illustration==1&&r.evolution==35002&&r.color==0&&r.restrictedItem);
 require(r.conditionMain==0x102&&r.conditionAssist==0x204&&r.abilities[9]==109&&r.activeLevels[2]==8&&r.passiveStatus[0]==UINT32_MAX);
 require(r.activeMasters==std::vector<std::uint32_t>({101,102,103})&&r.passiveMasters==std::vector<std::uint32_t>({201,202})&&!r.disableAcceleration);
 require(before==std::vector<unsigned char>(object,object+sizeof(object))&&beforeAPI==std::vector<unsigned char>(api,api+sizeof(api)));
 protectedField(0x98,0xf2f2,UINT32_MAX);reject([&]{read();});protectedField(0x98,0xf2f2,1234);
 protectedField(0x2d8,0xf4f4,2);reject([&]{read();});protectedField(0x2d8,0xf4f4,1);
 put(object,0x68,std::uint64_t(1));reject([&]{read();});put(object,0x68,UINT64_MAX);
 require(read().records[0].metadata.slots.empty());
 printf("PASS: %u native character progression, separate skill getters, identity and read-only snapshot assertions.\n",checks);
}
