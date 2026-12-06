#pragma once
#include <cstdint>
#include <iterator>
#include <string_view>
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
inline constexpr ArchivedWeaponMaster AlfheimWeaponMasters[]={{1200114,4},{1400204,4},{1500184,4},{1700144,4},{1800154,4}};
inline constexpr ArchivedWeaponMaster HalloweenWeaponMasters[]={{1200134,4},{1300274,4},{1400224,4},{1500204,4},{1500214,4},{1700164,4}};
struct ArchivedWeaponStep {
 std::uint32_t cost,r4BasisPoints,guaranteedCount,maxR4;
 const char *artwork;
 const std::uint32_t *guaranteedEquipmentIds=nullptr;
 std::size_t guaranteedEquipmentCount=0;
};
struct ArchivedWeaponRotation {
 std::uint32_t clientId;
 const char *digest, *artwork, *title;
 const ArchivedWeaponMaster *featured;
 std::size_t featuredCount;
 std::uint32_t r4BasisPoints=400;
 const ArchivedWeaponStep *steps=nullptr;
 std::size_t stepCount=0;
 std::uint32_t stepRevision=0,repeatFrom=0;
 const std::uint32_t *stepFeatured=nullptr;
 std::size_t stepFeaturedCount=0;
 const std::uint32_t *r4Weights=nullptr;
};
inline constexpr ArchivedWeaponRotation ArchivedWeaponRotations[]={
 {WindWeaponClientId,WindWeaponCatalogueDigest,WindWeaponArtwork,"Refreshing Wind Bonds Weapons",WindWeaponMasters,std::size(WindWeaponMasters)},
 {1555102,"7c6b61f3774529edfe078c986b57b60c6755b1fbe0b3fb2e1558e614a3b990fe","10021_weapon_top_s.png","ALfheim Online Reborn Weapons",AlfheimWeaponMasters,std::size(AlfheimWeaponMasters)},
 {1555103,"00a134c0f858664d77b940760b7800e0e86dec6937a4da8b98852f888055e596","10041_weapon_top_s.png","VR World Halloween Party Weapons",HalloweenWeaponMasters,std::size(HalloweenWeaponMasters)},
};
}
#include "RestoredNormalWeaponCatalog.hpp"
#include "RestoredWeaponStepUpCatalog.hpp"
namespace saomd {
inline constexpr std::size_t ArchivedWeaponRotationCount=
 std::size(ArchivedWeaponRotations)+std::size(RestoredNormalWeaponRotations)+std::size(RestoredWeaponStepUpRotations);
inline const ArchivedWeaponRotation *archivedWeaponRotation(std::uint32_t clientId){
 for(const auto &rotation:ArchivedWeaponRotations)if(rotation.clientId==clientId)return &rotation;
 for(const auto &rotation:RestoredNormalWeaponRotations)if(rotation.clientId==clientId)return &rotation;
 for(const auto &rotation:RestoredWeaponStepUpRotations)if(rotation.clientId==clientId)return &rotation;
 return nullptr;
}
inline const ArchivedWeaponRotation *archivedWeaponRotation(std::string_view digest){
 for(const auto &rotation:ArchivedWeaponRotations)if(rotation.digest==digest)return &rotation;
 for(const auto &rotation:RestoredNormalWeaponRotations)if(rotation.digest==digest)return &rotation;
 for(const auto &rotation:RestoredWeaponStepUpRotations)if(rotation.digest==digest)return &rotation;
 return nullptr;
}
inline const ArchivedWeaponStep *archivedWeaponStep(const ArchivedWeaponRotation *rotation,std::uint32_t sequence,std::uint32_t *number){
 if(!rotation||!rotation->steps||!rotation->stepCount)return nullptr;
 std::size_t index=sequence;
 if(index>=rotation->stepCount){
  if(!rotation->repeatFrom||rotation->repeatFrom>rotation->stepCount)return nullptr;
  const auto repeat=rotation->repeatFrom-1;
  index=repeat+(index-repeat)%(rotation->stepCount-repeat);
 }
 if(number)*number=static_cast<std::uint32_t>(index+1);
 return &rotation->steps[index];
}
inline bool archivedWeaponMatches(std::uint32_t master,std::uint32_t rarity,const ArchivedWeaponRotation *rotation){
 if(rotation&&rarity==4){
  for(std::size_t i=0;i<rotation->featuredCount;++i)if(rotation->featured[i].master==master)return true;
  return false;
 }
 for(const auto &row:ArchivedWeaponMasters)if(row.master==master)return row.rarity==rarity;
 return false;
}
inline bool archivedWeaponMatches(std::uint32_t master,std::uint32_t rarity,bool wind=false){
 return archivedWeaponMatches(master,rarity,wind?archivedWeaponRotation(WindWeaponClientId):nullptr);
}
}
