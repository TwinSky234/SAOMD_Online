#pragma once
#import "../backend/SAOStartupLedger.h"
#include <stdexcept>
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
  [image isKindOfClass:NSString.class]&&image.isAbsolutePath&&[image isEqual:image.stringByStandardizingPath]);
 NSDictionary *expected=@{@"info":@{@"id":@4005,@"type":@4,@"name":@"Free Tutorial Scout",
  @"description":@"One free five-star character. Private reconstruction; seven characters with equal odds.",
  @"button_image_path":@"",@"opened_at":@0,@"closed_at":@2147483647,@"step":@0,@"step_type":@[],@"label_image":@[]},
  @"item":@[],@"price_list":@[@{@"consume_type":@1,@"consume_master_item_id":@0,@"remain_limit_count":@1,@"count_type":@1,@"price":@0,@"bonus_item_id":@0}]};
 need([c[@"banner"]isEqual:expected]);
 NSMutableDictionary *entry=[expected mutableCopy],*info=[expected[@"info"]mutableCopy];info[@"button_image_path"]=image;entry[@"info"]=info;return entry;
}
