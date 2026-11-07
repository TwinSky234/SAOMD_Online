#pragma once
#include <cstdint>
namespace saomd {
// Authorized archive reconstruction, not verified original server rules.
inline constexpr const char *ArchivedWeaponCatalogueDigest="7e63e1436c431c52283161dc44aef698fe335ad29601fe9d5fc49629676d2795";
inline constexpr std::uint32_t WindWeaponClientId=1555101;
inline constexpr const char *WindWeaponCatalogueDigest="c6b9a61ca8fdae78bbcd5e6d2365e2dcdf96a1b3db20c5d721808727b4e00eea";
inline constexpr const char *WindWeaponArtwork="10031_weapon_top_s.png";
struct ArchivedWeaponMaster {std::uint32_t master,rarity;};
inline constexpr ArchivedWeaponMaster ArchivedWeaponMasters[]={
 {1100082,2},
 {1100092,2},
 {1100112,2},
 {1100123,3},
 {1100133,3},
 {1100143,3},
 {1100153,3},
 {1100164,4},
 {1100174,4},
 {1100184,4},
 {1100194,4},
 {1100214,4},
 {1200052,2},
 {1200063,3},
 {1200074,4},
 {1300072,2},
 {1300082,2},
 {1300093,3},
 {1300103,3},
 {1300113,3},
 {1300124,4},
 {1400062,2},
 {1400072,2},
 {1400082,2},
 {1400093,3},
 {1400103,3},
 {1400113,3},
 {1400124,4},
 {1400134,4},
 {1500062,2},
 {1500072,2},
 {1500082,2},
 {1500093,3},
 {1500103,3},
 {1500113,3},
 {1500124,4},
 {1500134,4},
 {1600062,2},
 {1600072,2},
 {1600082,2},
 {1600093,3},
 {1600103,3},
 {1600113,3},
 {1600124,4},
 {1700062,2},
 {1700072,2},
 {1700082,2},
 {1700093,3},
 {1700103,3},
 {1700113,3},
 {1800062,2},
 {1800072,2},
 {1800082,2},
 {1800093,3},
 {1800103,3},
 {1800113,3},
 {1800124,4},
 {1900042,2},
 {1900052,2},
 {1900063,3},
 {1900073,3},
 {4000053,3},
 {4100042,2},
};
inline constexpr ArchivedWeaponMaster WindWeaponMasters[]={{1100264,4},{1300184,4},{1400214,4},{1500194,4},{1800184,4}};
inline bool archivedWeaponMatches(std::uint32_t master,std::uint32_t rarity,bool wind=false){
 if(wind&&rarity==4){
  for(const auto &row:WindWeaponMasters)if(row.master==master)return true;
  return false;
 }
 for(const auto &row:ArchivedWeaponMasters)if(row.master==master)return row.rarity==rarity;
 return false;
}
}
