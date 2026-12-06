#pragma once
#include <cstdint>
#include <climits>
namespace saomd {
// The SDK's user-ID lookup is separate from packet sender fields. At the
// original Party join callback only, own wire ID must compare equal to the
// native GameApi alias. Other registered users retain their distinct wire IDs.
struct PhotonActorIdentity final {
  enum class Decision {Block=-1,Unchanged=0,Translated=1};
  static Decision translate(std::uint64_t local,std::uint32_t wire,std::uint64_t observed,std::uint64_t &result){
    result=observed;
    if(!local||local>INT64_MAX||wire<100000000||wire>INT32_MAX||
      (local!=wire&&local>=100000000&&local<=INT32_MAX)||observed<100000000||observed>INT32_MAX)return Decision::Block;
    if(observed==wire&&local!=wire){result=local;return Decision::Translated;}
    return Decision::Unchanged;
  }
};
}
