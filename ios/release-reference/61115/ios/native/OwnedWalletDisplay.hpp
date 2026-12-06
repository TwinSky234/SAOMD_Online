#pragma once
#include <array>
#include <cstdint>
namespace saomd {
// Each pinned original call: offline->1000, other branch->GameApi+620.
inline bool ownedWalletDisplayCaller(std::uintptr_t image,std::uintptr_t caller){
 constexpr std::array<std::uintptr_t,35> sites{0x7b980,0x7ebec,0x7fc34,0xe48f0,0x111770,0x1121cc,0x11241c,0x1683a4,0x168d28,0x2223fc,0x28ea80,0x2a21e4,0x2a28a8,0x2a2c40,0x2df8e4,0x2e0040,0x2e0224,0x338748,0x374a5c,0x3b23dc,0x449788,0x449cc8,0x467488,0x4677d0,0x4a9fe4,0x4aa39c,0x50b6c8,0x50c288,0x64766c,0x6479c0,0x6763b0,0x6e8128,0x6e84d8,0x729788,0x72a1b4};
 if(caller<image)return false;for(auto site:sites)if(caller-image==site)return true;return false;
}
inline bool ownedMenuOnlineCaller(std::uintptr_t image,std::uintptr_t caller){
 if(caller<image)return false;auto at=caller-image;
 return at==0x708a6c||at==0x708b88||at==0x708f70||at==0x709080;
}
// Chapter selection4c0174..4c0188 overwrites every saved playable flag
// with true in offline mode. The original guide510068 selects the last
// such flag, so it targets an unearned chapter instead of the saved first one.
inline bool ownedQuestChapterCaller(std::uintptr_t image,std::uintptr_t caller){return caller>=image&&caller-image==0x4c017c;}
// Initial NameServer/Master connection precedes creation of a Photon room name,
// including while the original host callback is still completing.
inline bool privateCoopLobby(bool active,bool pending,bool emptyRoom){return emptyRoom&&(active||!pending);}
}
