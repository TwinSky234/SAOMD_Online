#pragma once
#include "ScoutRoster.hpp"
#include "NativeValue.hpp"
namespace saomd {
// Fields the ORIGINAL full hydrator clears when omitted, unlike scalar fields
// that default to their existing native value. Capture these before duplicates.
struct CharacterSlotState {
  std::uint32_t slot,master;std::int32_t level,maxLevel;
  bool operator==(const CharacterSlotState &b)const{return slot==b.slot&&master==b.master&&level==b.level&&maxLevel==b.maxLevel;}
};
struct CharacterSortieState {
  std::uint32_t quest;std::int32_t used,dead,limit;
  bool operator==(const CharacterSortieState &b)const{return quest==b.quest&&used==b.used&&dead==b.dead&&limit==b.limit;}
};
struct CharacterHydrationState {
  std::vector<std::uint32_t> evolutionGroups,colors;
  std::vector<CharacterSlotState> slots;
  CharacterSortieState dungeon{};
  std::vector<CharacterSortieState> sorties;
  bool operator==(const CharacterHydrationState &b)const{return evolutionGroups==b.evolutionGroups&&colors==b.colors&&slots==b.slots&&dungeon==b.dungeon&&sorties==b.sorties;}
};
inline std::vector<std::uintptr_t> characterRecords(const void *object,std::size_t offset,std::size_t stride){
  auto begin=scoutRead<std::uintptr_t>(object,offset),end=scoutRead<std::uintptr_t>(object,offset+8),capacity=scoutRead<std::uintptr_t>(object,offset+16);
  if(!begin&&!end&&!capacity)return {};
  if(!begin||end<begin||capacity<end||begin%4||(end-begin)%stride||(capacity-begin)%stride||(end-begin)/stride>4096)
    throw std::invalid_argument("Original character metadata vector unavailable");
  std::vector<std::uintptr_t> rows;for(auto at=begin;at<end;at+=stride)rows.push_back(at);return rows;
}
inline CharacterHydrationState readCharacterHydrationState(const void *object,ScoutMasterGetter unsignedGetter){
  if(!object||!unsignedGetter)throw std::invalid_argument("Original character metadata reader unavailable");
  CharacterHydrationState out;
  for(auto p:characterRecords(object,0x798,4))out.evolutionGroups.push_back(scoutRead<std::uint32_t>(reinterpret_cast<void *>(p),0));
  for(auto p:characterRecords(object,0x778,16)){
    auto row=reinterpret_cast<void *>(p);out.slots.push_back({scoutRead<std::uint32_t>(row,0),scoutRead<std::uint32_t>(row,4),scoutRead<std::int32_t>(row,8),scoutRead<std::int32_t>(row,12)});
  }
  for(auto p:characterRecords(object,0x7b0,16)){
    auto color=scoutRead<const void *>(reinterpret_cast<void *>(p),0);
    if(!color||reinterpret_cast<std::uintptr_t>(color)%8)throw std::invalid_argument("Original character color unavailable");
    out.colors.push_back(unsignedGetter(static_cast<const unsigned char *>(color)+0x10));
  }
  out.dungeon={scoutRead<std::uint32_t>(object,0x2bc),scoutRead<std::int32_t>(object,0x2c0),scoutRead<std::int32_t>(object,0x2c4),scoutRead<std::int32_t>(object,0x2c8)};
  for(auto p:characterRecords(object,0x818,16)){
    auto row=reinterpret_cast<void *>(p);out.sorties.push_back({scoutRead<std::uint32_t>(row,0),scoutRead<std::int32_t>(row,4),scoutRead<std::int32_t>(row,8),scoutRead<std::int32_t>(row,12)});
  }
  return out;
}
inline NativeValueMap characterHydrationOverlay(const CharacterHydrationState &state){
  using V=NativeValue;NativeValueMap out;NativeValueVector groups,slots,colors,sorties;
  for(auto id:state.evolutionGroups)groups.push_back(V::unsignedInteger(id));
  for(auto id:state.colors)colors.push_back(V::unsignedInteger(id));
  for(const auto &row:state.slots)slots.push_back(V::map({{"slot",V::unsignedInteger(row.slot)},{"master_slot_skill_id",V::unsignedInteger(row.master)},
    {"level",V::signedInteger(row.level)},{"max_level",V::signedInteger(row.maxLevel)}}));
  for(const auto &row:state.sorties)sorties.push_back(V::map({{"quest_key",V::unsignedInteger(row.quest)},{"used_count",V::signedInteger(row.used)},
    {"dead_count",V::signedInteger(row.dead)},{"limit",V::signedInteger(row.limit)}}));
  out.emplace("master_character_evolve_item_group_id",V::vector(std::move(groups)));
  out.emplace("slot_skill",V::vector(std::move(slots)));out.emplace("selectable_color_number",V::vector(std::move(colors)));
  out.emplace("sortie_status",V::vector(std::move(sorties)));
  out.emplace("dungeon_status",V::map({{"master_event_id",V::unsignedInteger(state.dungeon.quest)},{"used_count",V::signedInteger(state.dungeon.used)},
    {"dead_count",V::signedInteger(state.dungeon.dead)},{"limit_sortie_time",V::signedInteger(state.dungeon.limit)}}));
  return out;
}
}
