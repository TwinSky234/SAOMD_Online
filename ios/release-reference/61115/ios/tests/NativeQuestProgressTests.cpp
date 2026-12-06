#include "../native/NativeQuestProgress.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;static void require(bool n){if(!n)std::abort();++checks;}
template<class T>static void put(void *p,std::size_t n,T value){std::memcpy(static_cast<unsigned char *>(p)+n,&value,sizeof(value));}
static void reject(const std::function<void()> &call){bool rejected=false;try{call();}catch(const std::exception&){rejected=true;}require(rejected);}
int main(){
 alignas(8) unsigned char api[0x280]{},node[0x50]{},one[96]{},two[96]{},objectives[3][32]{};
 auto addr=[](void *p){return reinterpret_cast<std::uintptr_t>(p);};void *records[]={one,two};
 put(api,0x80,std::uint64_t(77));put(api,0x250,addr(api)+0x258);
 auto read=[&]{return saomd::readNativeQuestProgress(api);};require(read().groups.empty());reject([&]{saomd::readNativeQuestProgress(nullptr);});
 put(api,0x250,addr(node));put(api,0x258,addr(node));put(api,0x260,std::uint64_t(1));put(node,16,addr(api)+0x258);
 std::memcpy(node+0x20,"1_1_1",5);put(node,0x37,std::uint8_t(5));
 put(node,0x38,addr(records));put(node,0x40,addr(records+2));put(node,0x48,addr(records+2));
 put(one,0,std::uint32_t(7));put(one,4,std::uint8_t(1));put(one,5,std::uint8_t(1));put(one,8,std::int32_t(3));put(one,12,std::int32_t(2));put(one,16,std::int32_t(1));put(one,0x19,std::uint8_t(2));
 put(two,0,std::uint32_t(8));put(two,4,std::uint8_t(2));put(two,5,std::uint8_t(1));put(two,8,std::int32_t(1));put(two,0x20,addr(two)+0x28);
 put(one,0x20,addr(objectives[0]));put(one,0x28,addr(objectives[1]));put(one,0x30,std::uint64_t(3));
 put(objectives[1],0,addr(objectives[0]));put(objectives[1],8,addr(objectives[2]));put(objectives[1],16,addr(one)+0x28);
 for(unsigned i=0;i<3;++i){put(objectives[i],0x19,std::uint8_t(i+1));put(objectives[i],0x1a,std::uint8_t(i!=1));if(i!=1)put(objectives[i],16,addr(objectives[1]));}
 auto before=std::vector<unsigned char>(api,api+sizeof(api)),beforeOne=std::vector<unsigned char>(one,one+96);
 auto state=read();auto &a=state.groups[0].records[0];auto &b=state.groups[0].records[1];
 require(state.owner==77&&state.groups.size()==1&&state.groups[0].key=="1_1_1"&&state.groups[0].records.size()==2);
 require(a.key==7&&a.level==1&&a.rank==2&&a.playable&&a.plays==3&&a.clears==2&&a.dailyPlays==1);
 require(a.objectives.size()==3&&a.objectives[0].cleared&&!a.objectives[1].cleared&&a.objectives[2].cleared);
 require(b.key==8&&b.level==2&&b.playable&&b.clears==0&&b.objectives.empty());
 require(before==std::vector<unsigned char>(api,api+sizeof(api))&&beforeOne==std::vector<unsigned char>(one,one+96));
 for(const char *key:{"", "01_1_1", "1_1", "1_1_1_1", "1_-1_1", "4294967296_1_1"})require(!saomd::nativeQuestCacheKey(key));
 require(saomd::nativeQuestCacheKey("4294967295_0_1"));
 put(one,5,std::uint8_t(2));reject([&]{read();});put(one,5,std::uint8_t(1));
 put(objectives[0],0x1a,std::uint8_t(2));reject([&]{read();});put(objectives[0],0x1a,std::uint8_t(1));
 put(objectives[0],0x19,std::uint8_t(3));reject([&]{read();});put(objectives[0],0x19,std::uint8_t(1));
 put(objectives[0],16,addr(one)+0x28);reject([&]{read();});put(objectives[0],16,addr(objectives[1]));
 put(objectives[0],0,addr(objectives[1]));reject([&]{read();});put(objectives[0],0,std::uintptr_t(0));
 put(node,0x40,addr(records+2)+1);reject([&]{read();});put(node,0x40,addr(records+2));
 records[1]=one;reject([&]{read();});records[1]=two;
 put(two,0,std::uint32_t(7));put(two,4,std::uint8_t(1));reject([&]{read();});put(two,4,std::uint8_t(2));require(read().groups[0].records.size()==2);
 put(node,0x20,std::uint8_t('x'));reject([&]{read();});put(node,0x20,std::uint8_t('1'));
 require(before==std::vector<unsigned char>(api,api+sizeof(api)));
 printf("PASS: %u native quest cache, distinct clear/objective records, malformed tree and formation preservation assertions.\n",checks);
}
