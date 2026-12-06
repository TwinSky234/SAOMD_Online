#pragma once
#import <Foundation/Foundation.h>
#include <cstdint>
// Validates the signed archive contract. A disabled owner receives no native
// entry; character catalogues are independent of this optional capability.
NSDictionary *SAOWeaponScoutCatalogData(NSDictionary *catalog,NSString *owner,NSDictionary *images);
NSArray *SAOWeaponScoutRotations(NSDictionary *catalog,NSString *owner);
bool SAOWeaponScoutCatalogReady(NSDictionary *catalog,NSString *owner,unsigned count);
NSDictionary *SAOShownWeaponStepQuote(NSString *owner,std::uint32_t clientID);
bool SAOEquipmentTutorialCatalogReady(NSDictionary *catalog,NSString *owner);
// The original English weapon tutorial poster is bundled under the native
// filename for this client's dedicated free-draw ID.
inline NSString *const SAOEquipmentTutorialPoster = @"images/lottery/image_lottery_tutorial_555105_s.png";
NSDictionary *SAOEquipmentTutorialCatalogData(NSDictionary *catalog,NSString *owner,NSString *poster);
