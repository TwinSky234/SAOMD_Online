#pragma once
#include "PhotonPeerRequest.hpp"
#include "CoopFreeCatalog.hpp"
namespace saomd {
// Read-only admission witness. Status3 must already have been requested by the
// original game. This never spends keys, unlocks quests or marks players ready.
// Host is321 (original10e464), not322 (optional random-name generation).
inline bool originalCoopDepartureReady(const void *network,const void *party,std::uint64_t local){
 if(!network||!party||local<100000000||local>INT32_MAX||scoutRead<std::uint8_t>(network,0x298)!=5||
  scoutRead<std::uint32_t>(network,8+0x1b0)!=15||scoutRead<std::uint8_t>(network,0x321)!=1||
  scoutRead<std::uint8_t>(network,0x483)!=0||scoutRead<std::uint32_t>(network,0x380)!=1||
  scoutRead<std::uint64_t>(party,0x28)!=local||scoutRead<std::uint8_t>(party,0x30)!=3||scoutRead<std::uint64_t>(party,0xa0)!=local)return false;
 auto quest=scoutRead<std::uint32_t>(network,0x334);auto level=scoutRead<std::uint8_t>(network,0x338);
 if(quest!=scoutRead<std::uint32_t>(party,0x80)||level!=scoutRead<std::uint8_t>(party,0x84)||!originalCoopDifficulty(quest,level))return false;
 auto begin=scoutRead<std::uintptr_t>(network,0x2d0),end=scoutRead<std::uintptr_t>(network,0x2d8),cap=scoutRead<std::uintptr_t>(network,0x2e0);
 if(!begin||end<=begin||end>cap||begin%8||end%8||(end-begin)%16||(end-begin)/16>3)return false;
 std::unordered_set<std::uint64_t> ids;std::unordered_set<std::uint32_t> actors;unsigned present=0;bool self=false;
 for(auto p=begin;p<end;p+=16){auto id=scoutRead<std::uint64_t>(reinterpret_cast<const void *>(p),0);auto actor=scoutRead<std::uint32_t>(reinterpret_cast<const void *>(p),8);
  if(id<100000000||id>INT32_MAX||!actor||actor>INT32_MAX||!ids.insert(id).second||!actors.insert(actor).second)return false;
  if(id==local){if(actor!=scoutRead<std::uint32_t>(network,0x318))return false;self=true;}
 }
 for(unsigned slot=1;slot<=6;++slot){auto id=scoutRead<std::uint64_t>(network,0x3a0+slot*24);if(!id)continue;
  if(slot>3||!ids.count(id)||(slot==1&&id!=local))return false;
  if(id!=local&&(!admittedPhotonActor(network,id,local)||scoutRead<std::uint8_t>(network,0x3a0+slot*24+17)!=1))return false;
  ++present;
 }
 // Unique slot membership is checked separately so duplicate self slots cannot
 // satisfy the original actor count. Guest slots also go through the witness.
 for(unsigned a=1;a<=3;++a)for(unsigned b=a+1;b<=3;++b){auto id=scoutRead<std::uint64_t>(network,0x3a0+a*24);if(id&&id==scoutRead<std::uint64_t>(network,0x3a0+b*24))return false;}
 return self&&present==ids.size();
}
}
