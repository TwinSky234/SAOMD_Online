#pragma once
#include "PhotonPeerTeam.hpp"
#include <string>
namespace saomd {
// Original DummyDriver1d92cc splits URI component1 on commas. No credential,
// query parameter or caller-supplied auth argument is interpreted as an owner.
inline std::vector<std::uint64_t> photonPeerRequest(const std::string &uri,unsigned limit=5){
 if(!limit||limit>64||uri.empty()||uri.size()>(limit<=5?128:768)||uri.find_first_of("?#\0",0,3)!=std::string::npos)return {};
 auto text=uri;if(text.front()=='/')text.erase(0,1);
 auto slash=text.find('/');if(slash==std::string::npos||!slash||slash>32)return {};
 auto name=[](const std::string &s){if(s.empty()||s.size()>32)return false;for(auto c:s)if(!((c>='a'&&c<='z')||(c>='A'&&c<='Z')||c=='_'))return false;return true;};
 if(!name(text.substr(0,slash)))return {};
 auto tail=text.find('/',slash+1);if(tail!=std::string::npos&&!name(text.substr(tail+1)))return {};
 auto ids=text.substr(slash+1,tail==std::string::npos?std::string::npos:tail-slash-1);std::vector<std::uint64_t> result;
 for(std::size_t at=0;at<ids.size();){auto end=ids.find(',',at);if(end==std::string::npos)end=ids.size();
  if(end-at<9||end-at>10||ids[at]=='0')return {};std::uint64_t n=0;
  for(auto i=at;i<end;++i){auto c=ids[i];if(c<'0'||c>'9')return {};n=n*10+(c-'0');}
  if(n<100000000||n>INT32_MAX||std::find(result.begin(),result.end(),n)!=result.end()||result.size()==limit)return {};
  result.push_back(n);if(end==ids.size())break;at=end+1;if(at==ids.size())return {};
 }
 return result;
}
// The original Quest Board requests profiles via two cache-specific
// GameApi dispatchers. Each return site is paired with its own dispatcher.
inline bool originalCoopPeerProfileScene(std::uintptr_t dispatcher,std::uintptr_t caller){
 if(dispatcher==0x4098c8)return caller==0x31d024||caller==0x31de98||caller==0x31ef64;
 if(dispatcher==0x41e818)return caller==0x31cffc||caller==0x31d2f0||caller==0x31de30||caller==0x31eec4;
 return false;
}
// Battle loading and result screens share these call sites with other quests.
// The caller must also verify the active BoB event and arena.
inline bool originalPvpBattlePeerProfileScene(std::uintptr_t dispatcher,std::uintptr_t caller){
 return (dispatcher==0x4098c8&&(caller==0x6bf168||caller==0x731c88))||
   (dispatcher==0x41e818&&caller==0x6bf378);
}
inline bool originalPvpPeerProfileScene(std::uintptr_t dispatcher,std::uintptr_t caller,bool pvpBattle=false){
 return (dispatcher==0x4098c8&&(caller==0x6d499c||caller==0x6d54d0))||
   (pvpBattle&&originalPvpBattlePeerProfileScene(dispatcher,caller));
}
// Scope classification only, not admission. A mixed Town/party bulk request
// belongs to the existing Town path rather than becoming a failed co-op load.
inline bool photonPeerRequestBelongsToRoom(const void *network,const std::vector<std::uint64_t> &ids){
 if(!network||ids.empty()||ids.size()>5)return false;std::unordered_set<std::uint64_t> seen;
 for(auto id:ids){if(id<100000000||id>INT32_MAX||!seen.insert(id).second)return false;bool found=false;
  for(unsigned i=1;i<=6;++i)if(scoutRead<std::uint64_t>(network,0x3a0+i*24)==id)found=true;
  if(!found)return false;
 }return true;
}
// Snapshot the game's own current actor vector before calling SDK getters.
// Admission additionally requires the UID in a host-assigned u1..u6 slot.
inline std::uint32_t admittedPhotonActor(const void *network,std::uint64_t peer,std::uint64_t local){
 if(!network||peer==local||peer<100000000||peer>INT32_MAX||scoutRead<std::uint8_t>(network,0x298)!=5)return 0;
 auto ownSlot=scoutRead<std::uint32_t>(network,0x380);if(!ownSlot||ownSlot>6)return 0;
 if(scoutRead<std::uint64_t>(network,0x3a0+ownSlot*24)!=local)return 0;
 unsigned peerSlots=0;for(unsigned i=1;i<=6;++i)if(scoutRead<std::uint64_t>(network,0x3a0+i*24)==peer)++peerSlots;
 if(peerSlots!=1)return 0;
 auto begin=scoutRead<std::uintptr_t>(network,0x2d0),end=scoutRead<std::uintptr_t>(network,0x2d8),capacity=scoutRead<std::uintptr_t>(network,0x2e0);
 if(!begin||end<=begin||end>capacity||begin%8||end%8||(end-begin)%16||(end-begin)/16>6)return 0;
 std::unordered_set<std::uint64_t> owners;std::unordered_set<std::uint32_t> actors;std::uint32_t found=0;
 for(auto p=begin;p<end;p+=16){auto id=scoutRead<std::uint64_t>(reinterpret_cast<const void *>(p),0);auto actor=scoutRead<std::uint32_t>(reinterpret_cast<const void *>(p),8);
  if(id<100000000||id>INT32_MAX||!actor||actor>INT32_MAX||!owners.insert(id).second||!actors.insert(actor).second)return 0;
  if(id==peer)found=actor;
 }
 return owners.count(local)?found:0;
}
}
