#pragma once
#include "OwnedMenuPolicy.hpp"
#include <array>
#include <cstdint>
namespace saomd {
struct OwnedFooterEntry {std::uint32_t scene,release;const char *icon,*button;};
// Pinned build609 FooterMenuUI::init f9578..f971c unconditionally locks
// release IDs2,3,4,8,6. IDs4 and8 address the SAME co-op icon; use its canonical
// scene20/release8 gate. Names are original fb38c/10e08a0 values.
inline constexpr std::array<OwnedFooterEntry,6> ownedFooterEntries{{
 {24,2,"icon_lock_ability_board","button_ability_board"},
 {25,3,"icon_lock_home_blacksmith","button_home_blacksmith"},
 {20,8,"icon_lock_coop_party","button_coop_party"},
 {22,6,"icon_lock_equipment_lottery","button_equipment_lottery"},
 {23,0,nullptr,"button_character_lottery"},
 // Original footer tag13 is redirected to Character Scout scene23 by6901ec.
 // This visible SCOUT bag is not the separate Diamond Shop scene21.
 {23,0,"icon_lock_home_shop","button_home_shop"}
}};
// Exact original690dc0 rule for scenes19..25: released && !functionLock
// && nativeCoopState!=5. Evaluate the owned release policy directly inside
// the Gum observer; nested native calls must not depend on hook re-entry.
inline bool ownedFooterSceneAvailable(bool owned,unsigned scene,bool networkValid,bool busy,unsigned release,bool originalRelease,bool locked){
 constexpr unsigned ids[]={4,8,0,6,0,2,3};
 return owned&&networkValid&&!busy&&!locked&&scene>=19&&scene<=25&&release==ids[scene-19]&&ownedMenuRelease(originalRelease,owned,release);
}
// UI only: never writes release preferences, tutorial state, progress, native
// account models or a formation. Unavailable entries retain original state.
// Mission and Shop are intentionally absent: neither is a blanket unlock.
template<class Available,class Find,class Visible,class Touch>
unsigned refreshOwnedFooter(bool owned,void *root,Available available,Find find,Visible visible,Touch touch){
 if(!owned||!root)return 0;
 unsigned changed=0;
 for(const auto &entry:ownedFooterEntries){
  if(!available(entry.scene,entry.release))continue;
  bool updated=false;
  if(entry.icon)if(auto icon=find(root,entry.icon)){visible(icon,false);updated=true;}
  if(auto button=find(root,entry.button))updated=touch(button,true)||updated;
  changed+=updated;
 }
 return changed;
}
}
