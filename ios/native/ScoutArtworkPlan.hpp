#pragma once
#import <Foundation/Foundation.h>
#include <stdexcept>
inline NSArray *SAOScoutArtworkPlan(NSDictionary *catalog,bool equipmentGuide){
 // The mandatory free weapon guide must not depend on paid banner artwork.
 if(equipmentGuide)return @[@"dream_stage_default.jpg"];
 auto rows=catalog[@"banners"];
 if(![rows isKindOfClass:NSArray.class]||![rows count]||[rows count]>128)
  throw std::invalid_argument("Invalid Scout artwork catalogue");
 NSMutableArray *keys=[NSMutableArray array];
 for(NSDictionary *row in rows){
  if(![row isKindOfClass:NSDictionary.class]||![row[@"art"]isKindOfClass:NSDictionary.class])
   throw std::invalid_argument("Invalid Scout artwork row");
  id key=row[@"art"][@"key"];
  if(![key isKindOfClass:NSString.class]||[key rangeOfString:@"^[A-Za-z0-9_.-]+\\.(png|jpg)$" options:NSRegularExpressionSearch].location==NSNotFound)
   throw std::invalid_argument("Invalid Scout artwork key");
  if(![keys containsObject:key])[keys addObject:key];
 }
 // Shared by the permanent character and reconstructed weapon banners.
 if(![keys containsObject:@"dream_stage_default.jpg"])[keys addObject:@"dream_stage_default.jpg"];
 return [keys copy];
}
