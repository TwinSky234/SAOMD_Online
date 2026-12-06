#pragma once
#import "WeaponScoutCoordinator.h"
#include <cstdint>
extern "C" void sao_set_weapon_scout_profile_commit(BOOL(^commit)(NSDictionary *profile));
// Accepts only the signed weapon catalogue selection (type 1, ID 555101).
// False means unhandled, with no request or native mutation performed.
extern "C" bool sao_request_original_weapon_draw(SAOBackendClient *client,const void *container,
    std::uintptr_t image,BOOL(^current)(void),BOOL(^resourcesReady)(void),SAOReply completion) noexcept;
// Accepts a verified Weapon Record Crystal quote and the stock draw callback.
// selectedMaster is zero for a type-14 draw or the verified native picker choice for type 16.
extern "C" bool sao_request_original_weapon_crystal_draw(SAOBackendClient *client,const void *container,
    std::uintptr_t image,NSDictionary *quote,std::uint32_t selectedMaster,BOOL(^current)(void),BOOL(^resourcesReady)(void),
    SAOReply completion) noexcept;
