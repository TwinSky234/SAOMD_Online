#pragma once
#import <Foundation/Foundation.h>

inline NSNumber *SAOMedalForScout(id banner) {
 if(![banner isKindOfClass:NSNumber.class])return nil;
 return @{@110085:@60021,@110086:@60022,@110087:@60023}[banner];
}
inline bool SAOMedalNumber(id value,long long min) {
 return [value isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)value)!=CFBooleanGetTypeID()&&
  [value doubleValue]==[value longLongValue]&&[value longLongValue]>=min&&[value longLongValue]<=INT32_MAX;
}
inline NSString *SAOMedalArtwork(id name) {
 if(![@[@"110085_medal_top.png",@"110086_medal_top.png",@"110087_medal_top.png"]containsObject:name])return nil;
 return [NSBundle.mainBundle pathForResource:[name stringByDeletingPathExtension] ofType:@"png" inDirectory:@"SAOMDMedal"];
}
inline NSString *SAOMedalCatalogPath() {
 return [@"/saomd-medal-scout/catalog?build=" stringByAppendingString:NSBundle.mainBundle.infoDictionary[@"CFBundleVersion"]?:@"0"];
}
inline NSDictionary *SAOMedalScoutSelection(NSDictionary *entry,NSString *owner) {
 if(![entry isKindOfClass:NSDictionary.class])return nil;
 id banner=entry[@"id"],revision=entry[@"revision"],balance=entry[@"medal_balance"];
 NSNumber *medal=SAOMedalForScout(banner);
 if(!medal||![medal isEqual:entry[@"medal_id"]]||!SAOMedalNumber(balance,0)||!SAOMedalNumber(revision,1)||
    ![entry[@"cost"]isEqual:@10]||![entry[@"ruleset"]isEqual:@"sword-dance-reconstruction-v1"])return nil;
 auto art=[NSString stringWithFormat:@"%@_medal_top.png",banner];
 if(![art isEqual:entry[@"artwork"]]||!SAOMedalArtwork(art))return nil;
 NSArray *units=entry[@"pool"];if(![units isKindOfClass:NSArray.class]||units.count<2||units.count>12)return nil;
 NSMutableArray *pool=[NSMutableArray array];NSMutableSet *ids=[NSMutableSet set];long long total=0;
 for(id unit in units){
  if(![unit isKindOfClass:NSDictionary.class]||!SAOMedalNumber(unit[@"id"],1)||
     ![@[@2,@3,@4]containsObject:unit[@"rarity"]]||!SAOMedalNumber(unit[@"weight"],1)||[ids containsObject:unit[@"id"]])return nil;
  [ids addObject:unit[@"id"]];total+=[unit[@"weight"]longLongValue];
  [pool addObject:@{@"characterId":unit[@"id"],@"rarity":unit[@"rarity"]}];
 }
 if(total!=10000)return nil;
 return @{@"owner":owner,@"client_id":banner,@"count":@1,@"cost":@10,@"pool":pool,
  @"medal":@{@"id":medal,@"revision":revision,@"before":balance}};
}
inline bool SAOMedalReceipt(NSDictionary *receipt,NSDictionary *selection) {
 auto medal=selection[@"medal"];
 return [receipt[@"scope"]isEqual:@"registered-medal-scout"]&&[receipt[@"player_id"]isEqual:selection[@"owner"]]&&
  [receipt[@"banner_id"]isEqual:selection[@"client_id"]]&&[receipt[@"cost"]isEqual:@10]&&
  [receipt[@"medal_id"]isEqual:medal[@"id"]]&&[receipt[@"revision"]isEqual:medal[@"revision"]]&&
  [receipt[@"medals_before"]isEqual:medal[@"before"]]&&SAOMedalNumber(receipt[@"medals_before"],10)&&
  SAOMedalNumber(receipt[@"medals_after"],0)&&[receipt[@"medals_before"]longLongValue]-10==[receipt[@"medals_after"]longLongValue]&&
  SAOMedalNumber(receipt[@"diamonds"],0)&&[receipt[@"result"]isKindOfClass:NSDictionary.class];
}
