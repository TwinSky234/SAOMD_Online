#pragma once
#import <Foundation/Foundation.h>
#include "ScoutRoster.hpp"
#include <unordered_map>
// Pure activation preflight. Mapping native_user_id means LOCAL CHARACTER ID
// in the established Scout mapping schema, not the Photon account wire ID.
bool SAOPhotonOwnedRoster(NSDictionary *profile,NSArray *mapping,NSDictionary *owner,
    std::uint64_t nativeOwner,std::uint32_t wireOwner,const std::vector<saomd::ScoutRosterRow> &roster) noexcept;
// Update authorization only after an authenticated profile matches actual
// native hydration. Existing character IDs may not be dropped or reassigned.
bool SAORefreshPhotonOwnedRoster(NSDictionary *profile,NSArray *mapping,NSDictionary *owner,
    std::uint64_t nativeOwner,std::uint32_t wireOwner,const std::vector<saomd::ScoutRosterRow> &roster,
    std::unordered_map<std::uint32_t,std::uint32_t> &current) noexcept;
