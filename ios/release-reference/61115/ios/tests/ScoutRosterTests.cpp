#include "../native/ScoutRoster.hpp"
#include <array>
#include <cstdio>
#include <cstdlib>
static unsigned checks;
static void require(bool b){if(!b)std::abort();++checks;}
template<class T>static void put(void *p,std::size_t at,T value){std::memcpy(static_cast<unsigned char *>(p)+at,&value,sizeof(value));}
static std::uint32_t master(const void *p){return saomd::scoutRead<std::uint32_t>(p,0);}
static std::int32_t level(const void *p){return saomd::scoutRead<std::int32_t>(p,0);}
int main(){
  alignas(8) std::array<unsigned char,0x400> api{};
  alignas(8) std::array<unsigned char,0x830> a{},b{},c{};
  std::array<void *,3> pointers{a.data(),b.data(),c.data()};
  put(api.data(),0x80,std::uint64_t(12345));
  put(api.data(),0xe0,reinterpret_cast<std::uintptr_t>(pointers.data()));
  put(api.data(),0xe8,reinterpret_cast<std::uintptr_t>(pointers.data()+2));
  put(api.data(),0xf0,reinterpret_cast<std::uintptr_t>(pointers.data()+3));
  unsigned n=0;for(auto p:pointers){put(p,0x10,std::uint32_t(41+n));put(p,0x18,std::uint32_t(1001+n));
    put(p,0x68,std::uint64_t(12345));put(p,0x70,std::int32_t(80-n));++n;}
  auto original=api;
  auto before=saomd::readScoutRoster(api.data(),master,level);
  require(before.size()==2&&before[0].id==41&&before[0].master==1001&&before[0].level==80);
  require(api==original); // Reading cannot mutate GameApi or its formation.
  put(api.data(),0xe8,reinterpret_cast<std::uintptr_t>(pointers.data()+3));
  auto after=saomd::readScoutRoster(api.data(),master,level);
  require(saomd::scoutRosterPreserved(before,after));
  for(auto field:{0,1,2,3,4}){auto bad=after;
    if(field==0)bad[0].id=999;if(field==1)bad[0].master=999;if(field==2)bad[0].level=1;
    if(field==3)bad[0].owner=999;if(field==4)bad[0].object=c.data();
    require(!saomd::scoutRosterPreserved(before,bad));}
  for(auto field:{0,1,2,3,4,5}){
    auto backup=b;
    if(field==0)put(b.data(),0x10,std::uint32_t(41));
    if(field==1)put(b.data(),0x18,std::uint32_t(1001));
    if(field==2)put(b.data(),0x68,std::uint64_t(999));
    if(field==3)put(b.data(),0x70,std::int32_t(0));
    if(field==4)put(b.data(),0x70,std::int32_t(1001));
    if(field==5)pointers[1]=nullptr;
    bool stopped=false;try{saomd::readScoutRoster(api.data(),master,level);}catch(const std::invalid_argument&){stopped=true;}
    require(stopped);b=backup;pointers[1]=b.data();
  }
  auto saved=api;put(api.data(),0xe8,reinterpret_cast<std::uintptr_t>(pointers.data()+3)+1);
  bool stopped=false;try{saomd::readScoutRoster(api.data(),master,level);}catch(const std::invalid_argument&){stopped=true;}
  require(stopped);api=saved;
  require(saomd::readScoutItems(api.data(),level).empty());
  alignas(8) std::array<unsigned char,48> item{};
  std::array<void *,1> itemPointers{item.data()};put(item.data(),0,std::uint32_t(2003));put(item.data(),8,std::int32_t(50));
  put(api.data(),0xc8,reinterpret_cast<std::uintptr_t>(itemPointers.data()));
  put(api.data(),0xd0,reinterpret_cast<std::uintptr_t>(itemPointers.data()+1));put(api.data(),0xd8,reinterpret_cast<std::uintptr_t>(itemPointers.data()+1));
  auto balances=saomd::readScoutItems(api.data(),level);require(balances.size()==1&&balances[0].master==2003&&balances[0].amount==50);
  put(item.data(),8,std::int32_t(0));require(saomd::readScoutItems(api.data(),level).empty());
  auto zeros=saomd::readScoutItems(api.data(),level,true);require(zeros.size()==1&&zeros[0].master==2003&&zeros[0].amount==0);
  put(item.data(),8,std::int32_t(-1));stopped=false;try{saomd::readScoutItems(api.data(),level);}catch(const std::invalid_argument&){stopped=true;}
  require(stopped);
  std::printf("PASS: %u read-only original roster and preserved identity assertions.\n",checks);
}
