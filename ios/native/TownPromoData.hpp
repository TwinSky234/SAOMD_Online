#pragma once
#import <Foundation/Foundation.h>
// Rejects mismatched backend/original master identities before downloading.
NSArray<NSString *> *SAOTownPromoKeys(NSDictionary *hub,NSInteger now);
NSDictionary *SAOTownPromoData(NSDictionary *hub,NSDictionary *paths,NSInteger now);
