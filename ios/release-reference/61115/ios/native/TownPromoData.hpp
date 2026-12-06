#pragma once
#import <Foundation/Foundation.h>
#include <cstdint>
// Rejects mismatched backend/original master identities before downloading.
NSArray<NSString *> *SAOTownPromoKeys(NSDictionary *hub,NSInteger now);
NSDictionary *SAOTownPromoData(NSDictionary *hub,NSDictionary *paths,NSInteger now);
NSDictionary *SAOTownScoutRoutes(NSDictionary *hub,NSDictionary *catalog,NSInteger now);
void SAOSetTownScoutRoutes(NSDictionary *owner,NSDictionary *routes);
NSDictionary *SAOTownScoutRoute(NSDictionary *owner,std::uint32_t master,NSInteger now);
