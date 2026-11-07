#pragma once
#import <Foundation/Foundation.h>
// Validates the signed archive contract. A disabled owner receives no native
// entry; character catalogues are independent of this optional capability.
NSDictionary *SAOWeaponScoutCatalogData(NSDictionary *catalog,NSString *owner,NSDictionary *images);
bool SAOWeaponScoutIsWind(NSDictionary *catalog,NSString *owner);
bool SAOWeaponScoutCatalogReady(NSDictionary *catalog,NSString *owner,unsigned count);
bool SAOEquipmentTutorialCatalogReady(NSDictionary *catalog,NSString *owner);
NSDictionary *SAOEquipmentTutorialCatalogData(NSDictionary *catalog,NSString *owner,NSDictionary *images);
