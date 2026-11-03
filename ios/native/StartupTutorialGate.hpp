#pragma once
#include <cstdint>
namespace saomd {
// These are return sites in the original tutorial-clear getter and
// InitializeScene's tutorial-data branch. This gate changes only UI routing;
// it must never admit profile, Scout or multiplayer data on its own.
inline bool startupTutorialPreferenceRoute(std::uintptr_t caller,bool mainThread,
    bool active,bool originalIntroAdmitted,bool enrollmentMatches,bool pendingIntro){
 return mainThread&&active&&originalIntroAdmitted&&enrollmentMatches&&pendingIntro&&
  (caller==0x4fdaf0||caller==0x721b1c);
}
}
