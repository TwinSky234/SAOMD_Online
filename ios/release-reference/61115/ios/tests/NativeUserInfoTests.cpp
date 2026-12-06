#include "../native/NativeUserInfo.hpp"
#include <cstdio>
#include <cstdlib>
#include <functional>
static unsigned checks;static void require(bool b){if(!b)std::abort();++checks;}
template<class T>static void put(void *p,std::size_t n,T value){std::memcpy(static_cast<unsigned char *>(p)+n,&value,sizeof(value));}
static void reject(const std::function<void()> &f){bool caught=false;try{f();}catch(const std::exception &){caught=true;}require(caught);}
// Distinct marker proves every protected value is read through the getter.
static std::int32_t get(const void *p){require(saomd::scoutRead<std::uint32_t>(p,0)==0xfedcba98);return saomd::scoutRead<std::int32_t>(p,4);}
int main(){
 alignas(8) unsigned char api[0x100]{},user[0x158]{};put(api,0x60,static_cast<void *>(user));put(api,0x80,UINT64_MAX);put(user,0,UINT64_MAX);
 std::memcpy(user+8,"Kirito",6);put(user,8+23,std::uint8_t(6));put(user,0x20+23,std::uint8_t(0));
 unsigned index=0;for(auto off:{0x38,0x68,0x98,0xc0,0xf0,0x130}){put(user,off,std::uint32_t(0xfedcba98));put(user,off+4,std::int32_t(++index*11));}
 for(auto off:{0x60,0x64,0xe8,0xec,0x118,0x11c,0x120})put(user,off,std::int32_t(++index));
 put(user,0x90,std::int32_t(2));put(user,0x128,UINT64_MAX);
 auto before=std::vector<unsigned char>(user,user+sizeof(user));auto read=[&]{return saomd::readNativeUserInfo(api,get);};auto state=read();
 require(state.owner==UINT64_MAX&&state.guild==UINT64_MAX&&state.name=="Kirito"&&state.comment.empty()&&state.currentParty==2);
 require(state.rankPoint==11&&state.partyCapacity==22&&state.maxEquipment==33&&state.gold==44&&state.bondPoint==55&&state.dungeonPoint==66);
 require(state.rank==7&&state.maxFollowing==8&&state.levelRankPoint==9&&state.necessaryRankPoint==10&&state.mainTitle==11&&state.subTitle==12&&state.maxFollower==13);
 require(before==std::vector<unsigned char>(user,user+sizeof(user)));
 put(user,0, std::uint64_t(1));reject([&]{read();});put(user,0,UINT64_MAX);
 put(user,0x90,std::int32_t(0));reject([&]{read();});put(user,0x90,std::int32_t(2));
 put(user,0x60,std::int32_t(-1));reject([&]{read();});put(user,0x60,std::int32_t(7));
 std::string longName(40,'A');put(user,8,reinterpret_cast<std::uintptr_t>(longName.data()));put(user,16,std::uint64_t(longName.size()));put(user,24,(std::uint64_t(1)<<63)|std::uint64_t(48));
 require(read().name==longName);put(user,16,std::uint64_t(48));reject([&]{read();});
 printf("PASS: %u native user-info protected/plain fields, string bounds and read-only owner/party preservation assertions.\n",checks);
}
