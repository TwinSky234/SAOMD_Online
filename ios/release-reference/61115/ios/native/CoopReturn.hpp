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
// Called only by a new, authenticated Form Party action. A host's offline
// result path can retain the exact ended Party after Photon has disconnected.
// Never use this witness to interrupt an active lobby, battle or guest session.
inline bool originalCoopHostReplayReady(const void *network,const void *api,
    std::uint64_t local,const void *acknowledgedParty){
 if(!network||!api||!acknowledgedParty||local<100000000||local>INT32_MAX||
    scoutRead<std::uint64_t>(api,0x80)!=local||scoutRead<const void *>(api,0xb8)!=acknowledgedParty)return false;
 auto user=scoutRead<const void *>(api,0x60);
 if(!user||scoutRead<std::uint64_t>(user,0)!=local||!scoutRead<std::uint32_t>(user,0x90)||
    scoutRead<std::uint8_t>(network,0x298)!=9||scoutRead<std::uint32_t>(network,8+0x1b0)!=1||
    scoutRead<std::uint8_t>(network,0x321)!=1||scoutRead<std::uint8_t>(network,0x483)!=3||
    scoutRead<std::uintptr_t>(network,0x2d0)!=scoutRead<std::uintptr_t>(network,0x2d8)||
    scoutRead<std::uint64_t>(acknowledgedParty,0x28)!=local||scoutRead<std::uint8_t>(acknowledgedParty,0x30)!=3)return false;
 for(unsigned i=1;i<=6;++i)if(scoutRead<std::uint64_t>(network,0x3a0+i*24))return false;
 return true;
}
}
