#include "../native/CoopReturn.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;static void require(bool n){if(!n)std::abort();++checks;}
template<class T>static void put(void *p,std::size_t at,T value){std::memcpy(static_cast<unsigned char *>(p)+at,&value,sizeof(value));}
int main(){using namespace saomd;alignas(8) unsigned char network[0x500]{},api[0x110]{},user[0x158]{};
 put(api,0x80,std::uint64_t(123456789));put(api,0x60,static_cast<void *>(user));put(user,0,std::uint64_t(123456789));put(user,0x90,std::uint32_t(2));
 put(network,0x298,std::uint8_t(9));put(network,0x1b8,std::uint32_t(1));
 auto check=[&](bool expected){unsigned char before[sizeof(user)];std::memcpy(before,user,sizeof(user));require(originalCoopReturnClean(network,api,123456789)==expected);require(!std::memcmp(before,user,sizeof(user))&&scoutRead<std::uint32_t>(user,0x90)==2);};
 check(true);put(api,0xb8,static_cast<void *>(user));check(false);put(api,0xb8,static_cast<void *>(nullptr));
 put(network,0x298,std::uint8_t(5));check(false);put(network,0x298,std::uint8_t(9));put(network,0x1b8,std::uint32_t(15));check(false);put(network,0x1b8,std::uint32_t(1));
 put(network,0x2d8,std::uintptr_t(16));check(false);put(network,0x2d8,std::uintptr_t(0));put(api,0x80,std::uint64_t(987654321));check(false);put(api,0x80,std::uint64_t(123456789));check(true);
 alignas(8) unsigned char party[0xb8]{};
 put(api,0xb8,static_cast<void *>(party));put(party,0x28,std::uint64_t(123456789));put(party,0x30,std::uint8_t(3));
 put(network,0x321,std::uint8_t(1));put(network,0x483,std::uint8_t(3));
 auto hostCheck=[&](bool expected){unsigned char n[sizeof(network)],a[sizeof(api)],u[sizeof(user)],p[sizeof(party)];
  std::memcpy(n,network,sizeof(n));std::memcpy(a,api,sizeof(a));std::memcpy(u,user,sizeof(u));std::memcpy(p,party,sizeof(p));
  require(originalCoopHostReplayReady(network,api,123456789,party)==expected);
  require(!std::memcmp(n,network,sizeof(n))&&!std::memcmp(a,api,sizeof(a))&&!std::memcmp(u,user,sizeof(u))&&!std::memcmp(p,party,sizeof(p)));};
 hostCheck(true);
 put(network,0x321,std::uint8_t(0));hostCheck(false);put(network,0x321,std::uint8_t(1));
 put(network,0x483,std::uint8_t(1));hostCheck(false);put(network,0x483,std::uint8_t(3));
 put(network,0x298,std::uint8_t(5));hostCheck(false);put(network,0x298,std::uint8_t(9));
 put(network,0x1b8,std::uint32_t(15));hostCheck(false);put(network,0x1b8,std::uint32_t(1));
 put(network,0x2d8,std::uintptr_t(16));hostCheck(false);put(network,0x2d8,std::uintptr_t(0));
 for(unsigned i=1;i<=6;++i){put(network,0x3a0+i*24,std::uint64_t(987654321));hostCheck(false);put(network,0x3a0+i*24,std::uint64_t(0));}
 put(party,0x28,std::uint64_t(987654321));hostCheck(false);put(party,0x28,std::uint64_t(123456789));
 put(party,0x30,std::uint8_t(1));hostCheck(false);put(party,0x30,std::uint8_t(3));
 put(api,0xb8,static_cast<void *>(user));hostCheck(false);put(api,0xb8,static_cast<void *>(party));hostCheck(true);
 require(!originalCoopHostReplayReady(network,api,123456789,nullptr));
 std::printf("PASS: %u native return cleanup, ended-host replay, unfinished-room rejection and selected formation preservation assertions.\n",checks);
}
