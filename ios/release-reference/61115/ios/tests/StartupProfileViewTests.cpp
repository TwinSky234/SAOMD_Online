#include "../native/StartupProfileView.hpp"
#include "../native/ScoutRoster.hpp"
#include <cassert>
#include <cstdio>
int main(){
 unsigned checks=0;
 struct {std::uint32_t wire,adjacent;} source{100000396,0xdeadbeef};
 alignas(8) unsigned char user[8]{};saomd::StartupUserAllView data;data.user=user;
 std::uintptr_t n=0x1000;
 for(auto v:{data.titles,data.parties,data.extraParties,data.characters,data.equipment,data.items,data.functionLocks})
  for(unsigned i=0;i<3;++i){v[i]=n;n+=8;}
 unsigned char before[sizeof(data)];std::memcpy(before,&data,sizeof(data));
 std::uint64_t oldCopy=0;std::memcpy(&oldCopy,&source,sizeof(oldCopy));
 assert(oldCopy!=source.wire&&(oldCopy>>32)==source.adjacent);++checks;
 auto view=saomd::startupProfileReadbackView(data,source.wire,7);
 assert(saomd::scoutRead<std::uint64_t>(view.data(),0x80)==100000396);++checks;
 assert(saomd::scoutRead<std::uint32_t>(view.data(),0x84)==0&&source.adjacent==0xdeadbeef);++checks;
 assert(saomd::scoutRead<void *>(view.data(),0x60)==user);++checks;
 assert(saomd::scoutRead<std::int32_t>(view.data(),0x620)==7);++checks;
 for(auto spec:{std::pair<std::size_t,const std::uintptr_t *>{0xc8,data.items},{0xe0,data.characters},
  {0xf8,data.parties},{0x110,data.extraParties},{0x188,data.equipment},{0x1a8,data.titles}}){
  assert(std::memcmp(view.data()+spec.first,spec.second,24)==0);++checks;
 }
 assert(!std::memcmp(before,&data,sizeof(data)));++checks;
 for(std::uint64_t id:{1ULL,100000000ULL,2147483647ULL}){
  auto v=saomd::startupProfileReadbackView(data,id);assert(saomd::scoutRead<std::uint64_t>(v.data(),0x80)==id);++checks;
 }
 for(std::uint64_t id:{0ULL,2147483648ULL,0xdeadbeef05f5e28cULL}){
  bool stopped=false;try{saomd::startupProfileReadbackView(data,id);}catch(const std::invalid_argument&){stopped=true;}assert(stopped);++checks;
 }
 bool stopped=false;try{saomd::startupProfileReadbackView(data,source.wire,-1);}catch(const std::invalid_argument&){stopped=true;}assert(stopped);++checks;
 data.user=nullptr;stopped=false;try{saomd::startupProfileReadbackView(data,source.wire);}catch(const std::invalid_argument&){stopped=true;}assert(stopped);++checks;
 printf("PASS: %u 32-bit wire-ID widening, adjacent-byte isolation and complete borrowed profile-view assertions.\n",checks);
}
