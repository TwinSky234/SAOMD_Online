#pragma once
#include "ScoutRoster.hpp"
#include <array>
#include <algorithm>
#include <optional>
namespace saomd {
struct NativeFormationRow {std::uint32_t id;std::array<std::uint32_t,3> characters,assists;};
struct NativeFormationState {std::uint64_t owner;std::uint32_t selected;std::vector<NativeFormationRow> formations;};
inline std::vector<std::uint32_t> missingStandardFormations(const NativeFormationState &state){
  std::vector<std::uint32_t> missing;
  for(std::uint32_t id=1;id<=5;++id)
    if(std::none_of(state.formations.begin(),state.formations.end(),[id](const auto &row){return row.id==id;}))
      missing.push_back(id);
  return missing;
}
inline bool selectableFormation(const NativeFormationState &state,std::uint32_t id){
  return std::any_of(state.formations.begin(),state.formations.end(),[id](const auto &row){return row.id==id&&row.characters[0]!=0;});
}
// Read-only build609 layouts: GameApi fetchUserParties callback4277f8 writes
// its normal party vector at+f8; UserInfo's selected ID is+90. DummyDriver
// loads it from OfflinePartyId. Original UserParty setters139df8/13a224 use
// three uint32 character IDs at+10 and three assist IDs at+1c, respectively.
inline NativeFormationState readNativeFormations(const void *api,const std::vector<ScoutRosterRow> &roster){
  if(!api||roster.empty())throw std::invalid_argument("Native party context unavailable");
  auto user=scoutRead<const void *>(api,0x60);if(!user)throw std::invalid_argument("Native user unavailable");
  NativeFormationState state{scoutRead<std::uint64_t>(api,0x80),scoutRead<std::uint32_t>(user,0x90),{}};
  if(!state.selected||scoutRead<std::uint64_t>(user,0)!=state.owner)throw std::invalid_argument("Native selected formation unavailable");
  std::unordered_set<std::uint32_t> owned;
  for(const auto &row:roster)if(row.owner!=state.owner||!row.id||!owned.insert(row.id).second)throw std::invalid_argument("Native roster owner mismatch");
  auto begin=scoutRead<std::uintptr_t>(api,0xf8),end=scoutRead<std::uintptr_t>(api,0x100),capacity=scoutRead<std::uintptr_t>(api,0x108);
  if(!begin||end<=begin||capacity<end||begin%8||end%8||capacity%8||(end-begin)/8>128)throw std::invalid_argument("Native formation vector unavailable");
  std::unordered_set<std::uint32_t> ids;bool selected=false;
  for(auto at=begin;at<end;at+=8){
    auto p=scoutRead<const void *>(reinterpret_cast<void *>(at),0);
    if(!p||reinterpret_cast<std::uintptr_t>(p)%8)throw std::invalid_argument("Native formation pointer unavailable");
    // RealDriver's original full-profile parser leaves +8 zero, including
    // after GameApi426350 adopts it. DummyDriver may populate this field.
    // Zero is not an ownership grant: API/UserInfo must agree above and every
    // nonempty main/assist reference must belong to that exact roster below.
    auto partyOwner=scoutRead<std::uint64_t>(p,8);
    if(partyOwner&&partyOwner!=state.owner)throw std::invalid_argument("Native formation owner mismatch");
    NativeFormationRow row{scoutRead<std::uint32_t>(p,0),{}, {}};
    if(!row.id||row.id>INT32_MAX||!ids.insert(row.id).second)throw std::invalid_argument("Duplicate native formation");
    std::unordered_set<std::uint32_t> main,assist;
    for(std::size_t i=0;i<3;++i){
      row.characters[i]=scoutRead<std::uint32_t>(p,0x10+i*4);row.assists[i]=scoutRead<std::uint32_t>(p,0x1c+i*4);
      if(row.characters[i]&&(!owned.count(row.characters[i])||!main.insert(row.characters[i]).second))throw std::invalid_argument("Unowned/duplicate native party member");
      if(row.assists[i]&&(!owned.count(row.assists[i])||!assist.insert(row.assists[i]).second))throw std::invalid_argument("Unowned/duplicate native party assist");
    }
    if(row.id==state.selected){if(!row.characters[0])throw std::invalid_argument("Selected native formation has no leader");selected=true;}
    state.formations.push_back(row);
  }
  if(!selected)throw std::invalid_argument("Selected formation is absent; never substitute formation1");
  std::sort(state.formations.begin(),state.formations.end(),[](const auto &a,const auto &b){return a.id<b.id;});return state;
}
// Shadowy Castle stores its three slots in the same UserParty layout as
// standard parties, but uses a separate GameApi vector and selection.
inline std::optional<NativeFormationRow> readNativeExtraFormation(const void *api,
 const NativeFormationState &standard,const std::vector<ScoutRosterRow> &roster,std::uint32_t supportedId){
  auto begin=scoutRead<std::uintptr_t>(api,0x110),end=scoutRead<std::uintptr_t>(api,0x118);
  auto capacity=scoutRead<std::uintptr_t>(api,0x120);
  if(end<begin||capacity<end||begin%8||end%8||capacity%8||(!begin&&capacity))
    throw std::invalid_argument("Invalid native extra party vector");
  if(begin==end)return std::nullopt;
  if(end-begin!=8)throw std::invalid_argument("Unsupported native extra parties");
  auto p=scoutRead<const void *>(reinterpret_cast<const void *>(begin),0);
  if(!p||reinterpret_cast<std::uintptr_t>(p)%8||scoutRead<std::uint32_t>(p,0)!=supportedId||
     std::any_of(standard.formations.begin(),standard.formations.end(),
       [supportedId](const auto &row){return row.id==supportedId;}))
    throw std::invalid_argument("Unsupported native extra party");
  // The original full-profile parser leaves the owner field zero. Its
  // account context is established by the standard witness and roster.
  auto owner=scoutRead<std::uint64_t>(p,8);
  if(owner&&owner!=standard.owner)throw std::invalid_argument("Native extra party owner mismatch");
  auto owned=[&](auto id){return std::any_of(roster.begin(),roster.end(),
    [&](const auto &member){return member.id==id&&member.owner==standard.owner;});};
  NativeFormationRow row{supportedId,{},{}};
  std::unordered_set<std::uint32_t> members;
  for(std::size_t i=0;i<3;++i){
    auto character=scoutRead<std::uint32_t>(p,0x10+i*4),assist=scoutRead<std::uint32_t>(p,0x1c+i*4);
    if((character&&(!owned(character)||!members.insert(character).second))||
       (assist&&(!character||!owned(assist)||!members.insert(assist).second)))
      throw std::invalid_argument("Invalid native extra party slot");
    row.characters[i]=character;row.assists[i]=assist;
  }
  return row;
}
}
