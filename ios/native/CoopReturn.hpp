#pragma once
#include "ScoutRoster.hpp"
namespace saomd {
// A completed native cleanup is observed, never manufactured. SDK1 alone is
// also an unconnected new client; the caller additionally requires that this
// generation has actually connected before allowing reconnect bookkeeping.
inline bool originalCoopReturnClean(const void *network,const void *api,std::uint64_t local){
 if(!network||!api||local<100000000||local>INT32_MAX||scoutRead<std::uint64_t>(api,0x80)!=local)return false;
 auto user=scoutRead<const void *>(api,0x60);
 return user&&scoutRead<std::uint64_t>(user,0)==local&&scoutRead<std::uint32_t>(user,0x90)>0&&
  scoutRead<std::uint8_t>(network,0x298)==9&&scoutRead<std::uint32_t>(network,8+0x1b0)==1&&
  scoutRead<std::uintptr_t>(network,0x2d0)==scoutRead<std::uintptr_t>(network,0x2d8)&&!scoutRead<const void *>(api,0xb8);
}
}
