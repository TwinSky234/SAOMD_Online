#pragma once
#include "PhotonPeerTeam.hpp"
#include "NativeValue.hpp"
namespace saomd {
// Build the original5b329c input, not owned-inventory objects. The actor/room
// reader must verify each team's owner and master IDs before using this map.
// Original UserInfo decode4bdf58 writes OfflinePartyId even for remote users:
// preserve the local selection explicitly on each incoming transient UserInfo.
inline NativeValue coopPeerProfilePayload(const std::vector<PhotonPeerTeam> &peers,
    std::uint64_t localOwner,std::uint32_t localSelected,bool allowUnselected=false,bool includeLocalCastle=false){
 if(localOwner<100000000||localOwner>INT32_MAX||!localSelected||localSelected>INT32_MAX||peers.empty()||peers.size()>64)
  throw std::invalid_argument("Peer profile context unavailable");
 std::unordered_set<std::uint64_t> seen;NativeValueVector profiles;
 auto character=[](const PhotonPeerCharacter &c,std::uint64_t owner){return NativeValue::map({
  {"id",NativeValue::unsignedInteger(c.id)},{"user_id",NativeValue::unsignedInteger(std::uint32_t(owner))},
  {"master_character_id",NativeValue::unsignedInteger(c.master)},{"level",NativeValue::unsignedInteger(c.level)}});};
 for(const auto &team:peers){
  const bool local=team.owner==localOwner;
  if(!team.valid(allowUnselected)||!seen.insert(team.owner).second||
     (local&&(!includeLocalCastle||!allowUnselected||team.name.empty())))
   throw std::invalid_argument("Unverified/duplicate peer profile");
  NativeValueVector backups;
  for(unsigned i=1;i<3;++i)if(team.characters[i].id)backups.push_back(NativeValue::map({
   {"slot_id",NativeValue::signedInteger(i+1)},{"character",character(team.characters[i],team.owner)},{"equipment",NativeValue::vector({})}}));
  NativeValueMap info{{"id",NativeValue::unsignedInteger(std::uint32_t(team.owner))},
    {"current_party_id",NativeValue::unsignedInteger(localSelected)}};
  if(team.title)info.emplace("main_title_id",NativeValue::unsignedInteger(team.title));
  if(!team.name.empty()){
   if(team.name.size()>128||team.name.find('\0')!=std::string::npos)throw std::invalid_argument("Invalid peer name");
   info.emplace("name",NativeValue::string(team.name));
  }
  profiles.push_back(NativeValue::map({
   {"info",NativeValue::map(std::move(info))},
   {"character",team.characters[0].id?character(team.characters[0],team.owner):NativeValue::map({})},{"equipment",NativeValue::vector({})},
   {"sub_character",NativeValue::vector(std::move(backups))}}));
 }
 return NativeValue::map({{"profile",NativeValue::vector(std::move(profiles))}});
}
}
