#pragma once
#import "../backend/SAOStartupLedger.h"
#include <stdexcept>
#include <cstdint>
inline NSDictionary *SAOTutorialScoutEnrollment(SAOStartupLedger *ledger,NSString *owner){
 NSDictionary *s=owner?[ledger snapshotForOwner:owner]:nil;
 return [s[@"phase"]isEqual:@"ACCOUNT_BOUND"]&&[s[@"original_flow_revision"]isEqual:@1]&&
  [s[@"original_registration"][@"player_id"]isEqual:owner]&&[s[@"enrollment"]isKindOfClass:NSString.class]?s:nil;
}
inline NSDictionary *SAOTutorialScoutCatalogEntry(NSDictionary *c,NSString *owner,NSString *image){
 auto need=[](bool b){if(!b)throw std::invalid_argument("Original beginner catalogue unavailable");};
 need([c isKindOfClass:NSDictionary.class]&&[c[@"version"]isEqual:@1]&&[c[@"build"]isEqual:@555]&&
  [c[@"scope"]isEqual:@"reconstructed-free-tutorial-scout"]&&[c[@"revision"]isEqual:@"approximate-seven-v1"]&&
  [c[@"cost"]isEqual:@0]&&[c[@"player_id"]isEqual:owner]&&[c[@"eligible"]isEqual:@YES]&&
  [image isKindOfClass:NSString.class]&&image.isAbsolutePath&&![image.pathComponents containsObject:@".."]);
 // A verified bundle URL on iOS can include the /private prefix. Normalize
 // the filename for the native payload without rejecting the verified file.
 NSString *poster=image.stringByStandardizingPath;
 need(poster.isAbsolutePath&&poster.length>1);
 NSDictionary *expected=@{@"info":@{@"id":@4005,@"type":@4,@"name":@"Free Tutorial Scout",
  @"description":@"One free five-star character. Private reconstruction; seven characters with equal odds.",
  @"button_image_path":@"",@"opened_at":@0,@"closed_at":@2147483647,@"step":@0,@"step_type":@[],@"label_image":@[]},
  @"item":@[],@"price_list":@[@{@"consume_type":@1,@"consume_master_item_id":@0,@"remain_limit_count":@1,@"count_type":@1,@"price":@0,@"bonus_item_id":@0}]};
 need([c[@"banner"]isEqual:expected]);
 NSMutableDictionary *entry=[expected mutableCopy],*info=[expected[@"info"]mutableCopy];info[@"button_image_path"]=poster;entry[@"info"]=info;return entry;
}
inline bool SAOTutorialScoutGuideOnly(NSDictionary *catalog,std::uint32_t activeGuide){
 if(![catalog[@"eligible"]isEqual:@YES])return false;
 id claimed=catalog[@"claimed"];
 if(![claimed isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)claimed)!=CFBooleanGetTypeID())
  throw std::invalid_argument("Beginner Scout claim state unavailable");
 return ![claimed boolValue]||activeGuide==3;
}
inline NSDictionary *SAOTutorialScoutOnlyCatalog(NSDictionary *catalog,NSString *owner,NSString *image,NSDictionary *preferences){
 if(![preferences isKindOfClass:NSDictionary.class])throw std::invalid_argument("Beginner Scout preferences unavailable");
 NSMutableArray *locks=[NSMutableArray array];
 for(NSString *key in preferences)if([key hasPrefix:@"function_lock_"]&&[preferences[key]boolValue]){
  NSScanner *scanner=[NSScanner scannerWithString:[key substringFromIndex:14]];long long identifier=0;
  if(![scanner scanLongLong:&identifier]||!scanner.isAtEnd||identifier<=0||identifier>UINT32_MAX)
   throw std::invalid_argument("Invalid beginner progression lock");
  [locks addObject:@(identifier)];
 }
 [locks sortUsingSelector:@selector(compare:)];
 // The guide points at the first original lottery row. During the mandatory
 // draw that row must be type4/id4005, never the paid character/weapon rows.
 return @{@"lottery_list":@[SAOTutorialScoutCatalogEntry(catalog,owner,image)],@"function_lock":locks};
}
