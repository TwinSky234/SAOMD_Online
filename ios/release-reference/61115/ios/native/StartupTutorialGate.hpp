#pragma once
#include <cstdint>
namespace saomd {
// Only the original tutorial-clear getter may use saved flags here.
// InitializeScene return721b1c controls StoreKit purchase restore, not tutorial
// data. Keep that offline branch intact. This gate changes only UI routing;
// it must never admit profile, Scout or multiplayer data on its own.
inline bool startupTutorialPreferenceRoute(std::uintptr_t caller,bool mainThread,
    bool active,bool originalIntroAdmitted,bool enrollmentMatches,bool pendingIntro){
 return mainThread&&active&&originalIntroAdmitted&&enrollmentMatches&&pendingIntro&&
  caller==0x4fdaf0;
}
}
