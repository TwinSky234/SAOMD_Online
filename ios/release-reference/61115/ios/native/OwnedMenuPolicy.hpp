#pragma once
#include <cstdint>
namespace saomd {
// build609 releasePresence4fd7ac's offline mask2f5e excludes6 (equipment
// Scout) and8 (co-op) permanently. Replace only those transport restrictions.
// Online original4fd7e8..f7f4 always permits13..15 (Notices/related menus).
// Mission1 and other progression-controlled releases keep their original decision.
inline bool ownedMenuRelease(bool original,bool owned,std::uint32_t release){
 return original||(owned&&(release==6||release==8||release==13||release==14||release==15));
}
// A repeated selection is an acknowledgement, not a formation edit. Unknown
// callbacks, another owner or an actual selection change must not mutate saves.
inline bool acknowledgeCurrentParty(bool owned,bool knownCallback,bool sameAPI,
 std::uint64_t user,std::uint64_t owner,std::uint32_t requested,std::uint32_t selected){
 return owned&&knownCallback&&sameAPI&&owner&&user==owner&&requested&&requested==selected;
}
}
