#pragma once
#import <Foundation/Foundation.h>

// Archived character_color.bin entries with a matching original sprite in the
// English release. The starter's two test outfits have no production artwork.
inline NSArray<NSNumber *> *SAOArchivedCostumeColors(NSNumber *character){
 static NSSet<NSNumber *> *eligible;
 static dispatch_once_t once;
 dispatch_once(&once,^{
  eligible=[NSSet setWithArray:@[@26003,@26027,@26051,@26053,@34001,@35001,@36001,
   @46018,@65001,@66001,@66002,@66018,@66040,@66049,@126005,@126006,@126009,@126011]];
 });
 return [eligible containsObject:character]?@[@2]:@[];
}
