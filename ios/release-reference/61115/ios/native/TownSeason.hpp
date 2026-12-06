#pragma once

#include <cstdint>

namespace saomd {
// Recurring months use artwork from the archived Town schedule. Months without
// a seasonal rotation keep the regular Town.
inline constexpr std::uint32_t defaultTownBackground = 100101;

inline constexpr std::uint32_t townSeasonBackground(unsigned month) {
    constexpr std::uint32_t backgrounds[] = {
        100201, 100301, 102301, 102301, 100501, 100601,
        100601, 100601, 100701, 101301, 0, 100901,
    };
    return month >= 1 && month <= 12 ? backgrounds[month - 1] : 0;
}

inline constexpr bool townUsesLandmarkLayout(std::uint32_t background) {
    if (background == defaultTownBackground) return true;
    if (!background) return false;
    for (unsigned month = 1; month <= 12; ++month) {
        if (townSeasonBackground(month) == background) return true;
    }
    return false;
}
}
