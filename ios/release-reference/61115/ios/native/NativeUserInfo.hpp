#pragma once
#include "ScoutRoster.hpp"
#include <string>
#include <array>
namespace saomd {
// Original UserInfo decoder4bdf58. Protected signed fields are read through
// cc74, never treated as plain memory. Reading does not invoke that decoder:
// its current_party_id consumer also writes OfflinePartyId.
struct NativeUserInfoState {
  std::uint64_t owner,guild;
  std::string name,comment;
  std::int32_t rankPoint,rank,maxFollowing,partyCapacity,currentParty,gold,maxEquipment,
    levelRankPoint,necessaryRankPoint,bondPoint,mainTitle,subTitle,maxFollower,dungeonPoint;
};
inline std::string readNativeDarwinString(const void *p){
  auto flags=scoutRead<std::uint8_t>(p,23);std::uintptr_t bytes=reinterpret_cast<std::uintptr_t>(p);std::uint64_t n=flags;
  if(flags&128){bytes=scoutRead<std::uintptr_t>(p,0);n=scoutRead<std::uint64_t>(p,8);
    auto capacity=scoutRead<std::uint64_t>(p,16)&~(std::uint64_t(1)<<63);
    if(!bytes||n>=capacity)throw std::invalid_argument("Invalid native save string");
  }else if(n>22)throw std::invalid_argument("Invalid inline native save string");
  if(n>4096)throw std::invalid_argument("Oversized native save string");
  return std::string(reinterpret_cast<const char *>(bytes),static_cast<std::size_t>(n));
}
inline NativeUserInfoState readNativeUserInfo(const void *api,ScoutLevelGetter number){
  if(!api||!number)throw std::invalid_argument("Native profile context unavailable");
  auto user=scoutRead<const void *>(api,0x60);
  if(!user||reinterpret_cast<std::uintptr_t>(user)%8)throw std::invalid_argument("Native profile unavailable");
  auto owner=scoutRead<std::uint64_t>(api,0x80);
  if(scoutRead<std::uint64_t>(user,0)!=owner)throw std::invalid_argument("Native profile owner mismatch");
  auto plain=[&](std::size_t offset){return scoutRead<std::int32_t>(user,offset);};
  auto protectedValue=[&](std::size_t offset){return number(static_cast<const unsigned char *>(user)+offset);};
  NativeUserInfoState state{owner,scoutRead<std::uint64_t>(user,0x128),readNativeDarwinString(static_cast<const unsigned char *>(user)+8),
    readNativeDarwinString(static_cast<const unsigned char *>(user)+0x20),protectedValue(0x38),plain(0x60),plain(0x64),protectedValue(0x68),
    plain(0x90),protectedValue(0xc0),protectedValue(0x98),plain(0xe8),plain(0xec),protectedValue(0xf0),plain(0x118),plain(0x11c),plain(0x120),protectedValue(0x130)};
  for(auto value:{state.rankPoint,state.maxFollowing,state.partyCapacity,state.gold,state.maxEquipment,state.levelRankPoint,
      state.necessaryRankPoint,state.bondPoint,state.mainTitle,state.subTitle,state.maxFollower,state.dungeonPoint})
    if(value<0)throw std::invalid_argument("Negative native profile value");
  if(state.rank<1||state.currentParty<1||state.name.empty())throw std::invalid_argument("Native profile not initialized");
  return state;
}
}
