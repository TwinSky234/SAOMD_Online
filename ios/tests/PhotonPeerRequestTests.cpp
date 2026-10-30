#include "../native/PhotonPeerRequest.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;static void require(bool n){if(!n)std::abort();++checks;}
template<class T>static void put(void *p,std::size_t at,T value){std::memcpy(static_cast<unsigned char *>(p)+at,&value,sizeof(value));}
int main(){using namespace saomd;
 require(photonPeerRequest("users/123456789/profiles")==std::vector<std::uint64_t>{123456789});
 require(photonPeerRequest("/users/123456789,2147483647/profile")==std::vector<std::uint64_t>({123456789,2147483647}));
 for(auto uri:{"", "users/1/profile", "users/0123456789/profile", "users/2147483648/profile", "users/123456789,123456789/profile",
  "users/123456789,/profile", "users/123456789?uid=987654321", "users/123456789/a/b", "users/123456789/#", "users//profile", "users/123456789x/profile", "u/123456789/"})require(photonPeerRequest(uri).empty());
 auto nul=std::string("users/123456789/profile");nul.push_back('\0');require(photonPeerRequest(nul).empty());
 std::string bulk="users/";for(unsigned i=0;i<64;++i){if(i)bulk+=',';bulk+=std::to_string(123456789+i);}bulk+="/profile";
 require(photonPeerRequest(bulk).empty()&&photonPeerRequest(bulk,64).size()==64&&photonPeerRequest(bulk,65).empty());
 alignas(8) unsigned char network[0x500]{};std::uint64_t entries[6]={123456789,1,987654321,2,111111111,3};
 put(network,0x298,std::uint8_t(5));put(network,0x380,std::uint32_t(1));put(network,0x3b8,std::uint64_t(123456789));put(network,0x3d0,std::uint64_t(987654321));
 put(network,0x2d0,reinterpret_cast<std::uintptr_t>(entries));put(network,0x2d8,reinterpret_cast<std::uintptr_t>(entries+6));put(network,0x2e0,reinterpret_cast<std::uintptr_t>(entries+6));
 require(admittedPhotonActor(network,987654321,123456789)==2);require(!admittedPhotonActor(network,111111111,123456789));require(!admittedPhotonActor(network,123456789,123456789));
 require(photonPeerRequestBelongsToRoom(network,{987654321}));require(!photonPeerRequestBelongsToRoom(network,{987654321,111111111}));
 put(network,0x3e8,std::uint64_t(111111111));require(photonPeerRequestBelongsToRoom(network,{987654321,111111111}));put(network,0x3e8,std::uint64_t(0));
 put(network,0x3e8,std::uint64_t(987654321));require(!admittedPhotonActor(network,987654321,123456789));put(network,0x3e8,std::uint64_t(0));
 put(network,0x3b8,std::uint64_t(777777777));require(!admittedPhotonActor(network,987654321,123456789));put(network,0x3b8,std::uint64_t(123456789));
 entries[5]=2;require(!admittedPhotonActor(network,987654321,123456789));entries[5]=3;
 entries[4]=987654321;require(!admittedPhotonActor(network,987654321,123456789));entries[4]=111111111;
 put(network,0x298,std::uint8_t(4));require(!admittedPhotonActor(network,987654321,123456789));put(network,0x298,std::uint8_t(5));
 put(network,0x2e0,reinterpret_cast<std::uintptr_t>(entries+4));require(!admittedPhotonActor(network,987654321,123456789));
 std::printf("PASS: %u peer URI, host slot, SDK actor continuity and stale-room assertions.\n",checks);
}
