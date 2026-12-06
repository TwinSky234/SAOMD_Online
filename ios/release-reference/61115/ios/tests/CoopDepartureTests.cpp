#include "../native/CoopDeparture.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;static void require(bool n){if(!n)std::abort();++checks;}
template<class T>static void put(void *p,std::size_t at,T value){std::memcpy(static_cast<unsigned char *>(p)+at,&value,sizeof(value));}
int main(){using namespace saomd;alignas(8) unsigned char network[0x500]{},party[0xd0]{};std::uint64_t actors[]={123456789,1,987654321,2,111111111,3};
 put(network,0x298,std::uint8_t(5));put(network,0x1b8,std::uint32_t(15));put(network,0x321,std::uint8_t(1));put(network,0x322,std::uint8_t(0));put(network,0x380,std::uint32_t(1));put(network,0x318,std::uint32_t(1));
 put(network,0x334,std::uint32_t(4202021));put(network,0x338,std::uint8_t(2));put(party,0x28,std::uint64_t(123456789));put(party,0x30,std::uint8_t(3));put(party,0xa0,std::uint64_t(123456789));put(party,0x80,std::uint32_t(4202021));put(party,0x84,std::uint8_t(2));
 put(network,0x2d0,reinterpret_cast<std::uintptr_t>(actors));put(network,0x2d8,reinterpret_cast<std::uintptr_t>(actors+4));put(network,0x2e0,reinterpret_cast<std::uintptr_t>(actors+6));
 put(network,0x3b8,std::uint64_t(123456789));put(network,0x3d0,std::uint64_t(987654321));put(network,0x3e1,std::uint8_t(1));
 auto check=[&](bool expected){unsigned char before[sizeof(network)],model[sizeof(party)];std::memcpy(before,network,sizeof(network));std::memcpy(model,party,sizeof(party));require(originalCoopDepartureReady(network,party,123456789)==expected);require(!std::memcmp(before,network,sizeof(network))&&!std::memcmp(model,party,sizeof(party)));};
 check(true);
 put(network,0x322,std::uint8_t(1));check(true);put(network,0x321,std::uint8_t(0));check(false);put(network,0x322,std::uint8_t(0));check(false);put(network,0x321,std::uint8_t(1));check(true);
 put(network,0x2d8,reinterpret_cast<std::uintptr_t>(actors+6));put(network,0x3e8,std::uint64_t(111111111));put(network,0x3f9,std::uint8_t(1));check(true);
 put(network,0x3f9,std::uint8_t(0));check(false);put(network,0x3e8,std::uint64_t(0));put(network,0x2d8,reinterpret_cast<std::uintptr_t>(actors+4));
 put(network,0x3e1,std::uint8_t(0));check(false);put(network,0x3e1,std::uint8_t(1));
 put(party,0x30,std::uint8_t(1));check(false);put(party,0x30,std::uint8_t(3));put(network,0x483,std::uint8_t(1));check(false);put(network,0x483,std::uint8_t(0));
 put(network,0x1b8,std::uint32_t(1));check(false);put(network,0x1b8,std::uint32_t(15));put(network,0x3e8,std::uint64_t(987654321));check(false);put(network,0x3e8,std::uint64_t(0));
 actors[3]=1;check(false);actors[3]=2;put(party,0x84,std::uint8_t(1));check(false);put(party,0x84,std::uint8_t(2));
 put(network,0x334,std::uint32_t(1002001));put(party,0x80,std::uint32_t(1002001));check(false);put(network,0x334,std::uint32_t(4202021));put(party,0x80,std::uint32_t(4202021));
 put(network,0x2d8,reinterpret_cast<std::uintptr_t>(actors+2));put(network,0x3d0,std::uint64_t(0));check(true); // Original UI remains the solo-admission authority.
 require(conditionFreeCoopQuest(4202021,1)&&!conditionFreeCoopQuest(4202021,2)&&!conditionFreeCoopQuest(4202021,0));
 require(std::size(CoopFreeLevels)==4956);
 for(std::uint32_t day=0;day<7;++day){
  const auto event=40010101+day*100;
  const auto first=4001011+day*10;
  for(std::uint32_t quest=first;quest<first+3;++quest){
   require(conditionFreeCoopEvent(quest)==event);
   require(originalCoopDifficulty(quest,2)==2&&originalCoopLevelFromDirectory(quest,1,2)==2);
  }
  require(!originalCoopDifficulty(first+3,1));
 }
 std::printf("PASS: %u native Depart status, original Ready, actor membership, no-condition catalog and read-only assertions.\n",checks);
}
