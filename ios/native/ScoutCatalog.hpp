#pragma once
#import <Foundation/Foundation.h>
#include <cstdint>
NSDictionary *SAOScoutCatalogForPendingStepUp(NSDictionary *catalog,NSDictionary *transaction);
// Image paths come from the verified local resource cache, never server URLs.
NSDictionary *SAOScoutCatalogData(NSDictionary *catalog,NSDictionary *images);
NSDictionary *SAOScoutSelectionData(NSDictionary *catalog,NSDictionary *images,NSString *owner,
                                  std::uint32_t client,std::uint32_t count);
