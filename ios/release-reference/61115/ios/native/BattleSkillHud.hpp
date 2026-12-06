#pragma once
#include "ScoutRoster.hpp"
#include <algorithm>
#include <array>
#include <cmath>

namespace saomd {
struct BattleHudPoint {float x,y;};

template<typename Fn> Fn battleHudMethod(const void *node,std::size_t offset) {
 return scoutRead<Fn>(scoutRead<const void *>(node,0),offset);
}

inline bool orderBattleSkillHud(unsigned char *widget,const std::array<unsigned,3> &mp) {
 constexpr std::size_t anchorOffset=0x2c0;
 std::array<BattleHudPoint,3> anchors;
 std::memcpy(anchors.data(),widget+anchorOffset,sizeof(anchors));
 for(const auto point:anchors)
  if(!std::isfinite(point.x)||!std::isfinite(point.y))return false;
 auto lanes=anchors;
 std::sort(lanes.begin(),lanes.end(),[](auto a,auto b){return a.y>b.y;});
 if(lanes[0].y==lanes[1].y||lanes[1].y==lanes[2].y)return false;
 std::array<unsigned,3> order{0,1,2};
 std::sort(order.begin(),order.end(),[&](unsigned a,unsigned b){
  return mp[a]!=mp[b]?mp[a]<mp[b]:anchors[a].y>anchors[b].y;
 });
 if(anchors[order[0]].y==lanes[0].y&&anchors[order[1]].y==lanes[1].y)return false;

 // In both battle HUD layouts the name, MP and icon are children of the
 // button. The lock overlay is its sibling under the same panel.
 constexpr std::size_t buttonOffset=0x320,lockOffset=0x368,parentOffset=0x1a0;
 std::array<void *,3> buttons{},locks{};
 const void *panel=nullptr;
 for(unsigned slot=0;slot<3;++slot){
  auto button=scoutRead<void *>(widget,buttonOffset+8*slot);
  auto lock=scoutRead<void *>(widget,lockOffset+8*slot);
  if(!button)return false;
  if(slot==0)panel=scoutRead<const void *>(button,parentOffset);
  if(!panel||scoutRead<const void *>(button,parentOffset)!=panel||
     (lock&&scoutRead<const void *>(lock,parentOffset)!=panel))return false;
  buttons[slot]=button;
  locks[slot]=lock;
 }
 using Position=const BattleHudPoint &(*)(void *);
 using SetPosition=void(*)(void *,const BattleHudPoint &);
 for(unsigned lane=0;lane<3;++lane){
  const auto slot=order[lane];
  const auto from=anchors[slot],to=lanes[lane];
  if(from.y==to.y)continue;
  for(auto node:{buttons[slot],locks[slot]}){
   if(!node)continue;
   auto position=battleHudMethod<Position>(node,0xa8)(node);
   position.x+=to.x-from.x;
   position.y+=to.y-from.y;
   battleHudMethod<SetPosition>(node,0x98)(node,position);
  }
  std::memcpy(widget+anchorOffset+8*slot,&to,sizeof(to));
 }
 widget[0x380]=1; // Rebuild the native animations with the new anchors.
 return true;
}
}
