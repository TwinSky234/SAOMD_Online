#pragma once
#import <Foundation/Foundation.h>
#include "ScoutRoster.hpp"
// Pure activation preflight. Mapping native_user_id means LOCAL CHARACTER ID
// in the established Scout mapping schema, not the Photon account wire ID.
bool SAOPhotonOwnedRoster(NSDictionary *profile,NSArray *mapping,NSDictionary *owner,
    std::uint64_t nativeOwner,std::uint32_t wireOwner,const std::vector<saomd::ScoutRosterRow> &roster) noexcept;
