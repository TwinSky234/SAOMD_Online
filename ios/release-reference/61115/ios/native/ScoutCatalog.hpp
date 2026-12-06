#pragma once
#import <Foundation/Foundation.h>
#include <cstdint>
NSDictionary *SAOScoutCatalogForPendingStepUp(NSDictionary *catalog,NSDictionary *transaction);
// Image paths come from the verified local resource cache, never server URLs.
NSDictionary *SAOScoutCatalogData(NSDictionary *catalog,NSDictionary *images);
NSDictionary *SAOScoutCatalogAvailableData(NSDictionary *catalog,NSDictionary *images);
NSArray *SAOScoutFeaturedItems(NSNumber *source,NSArray *pool,NSString *masterKey);
NSArray *SAOEventScoutFeaturedItems(NSDictionary *banner);
NSString *SAOScoutDetailsHTML(NSDictionary *banner);
NSDictionary *SAOScoutSelectionData(NSDictionary *catalog,NSString *owner,
                                  std::uint32_t client,std::uint32_t count);
