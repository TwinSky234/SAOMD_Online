#pragma once
#import <Foundation/Foundation.h>
#import "../backend/SAOScoutArt.h"

inline NSNumber *SAOMedalForScout(id banner) {
 if(![banner isKindOfClass:NSNumber.class])return nil;
 return @{@110085:@60021,@110086:@60022,@110087:@60023}[banner];
}
inline bool SAOMedalNumber(id value,long long min) {
 return [value isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)value)!=CFBooleanGetTypeID()&&
  [value doubleValue]==[value longLongValue]&&[value longLongValue]>=min&&[value longLongValue]<=INT32_MAX;
}
inline NSNumber *SAOItemScoutForBanner(id banner) {
 constexpr long long firstBannerBase=1700000000LL,alternateBannerBase=1800000000LL;
 if(!SAOMedalNumber(banner,firstBannerBase+1))return nil;
 const auto value=[banner longLongValue];
 if(value<alternateBannerBase)return @(value-firstBannerBase);
 const auto encoded=value-alternateBannerBase;
 const auto currency=encoded/100,variant=encoded%100;
 return currency>0&&variant>=2?@(currency):nil;
}
inline bool SAOCharacterRecordCrystalBanner(NSDictionary *entry) {
 NSNumber *currency=SAOItemScoutForBanner(entry[@"id"]);
 return currency&&[currency isEqual:entry[@"item_id"]]&&[entry[@"currency_kind"]isEqual:@"character-record-crystal"];
}
inline NSString *SAOItemScoutScopeForSelection(NSDictionary *selection) {
 return SAOItemScoutForBanner(selection[@"client_id"])?@"registered-item-scout":@"registered-medal-scout";
}
inline NSNumber *SAOItemScoutAfterBalance(NSDictionary *receipt,NSDictionary *selection) {
 return receipt[SAOItemScoutForBanner(selection[@"client_id"])?@"items_after":@"medals_after"];
}
inline NSString *SAOMedalArtwork(id name) {
 if(![@[@"110085_medal_top.png",@"110086_medal_top.png",@"110087_medal_top.png"]containsObject:name])return nil;
 return SAOScoutArtPath(name);
}
inline NSString *SAOMedalCatalogPath() {
 return [@"/saomd-medal-scout/catalog?build=" stringByAppendingString:NSBundle.mainBundle.infoDictionary[@"CFBundleVersion"]?:@"0"];
}
inline NSString *SAOEventScoutCatalogPath(uint32_t event,bool itemScout) {
 if(!event||event>INT32_MAX)return nil;
 return [NSString stringWithFormat:@"/saomd-medal-scout/%@?build=%@&event_id=%u",
  itemScout?@"item-catalog":@"catalog",NSBundle.mainBundle.infoDictionary[@"CFBundleVersion"]?:@"0",event];
}
inline NSDictionary *SAOMedalScoutSelection(NSDictionary *entry,NSString *owner,uint32_t event=0,bool itemScout=false) {
 if(![entry isKindOfClass:NSDictionary.class])return nil;
 id banner=entry[@"id"],revision=entry[@"revision"],balance=entry[itemScout?@"item_balance":@"medal_balance"];
 NSNumber *currency=itemScout?SAOItemScoutForBanner(banner):SAOMedalForScout(banner);
 id cost=entry[@"cost"];
 if(!owner||!currency||![currency isEqual:entry[itemScout?@"item_id":@"medal_id"]]||
    !SAOMedalNumber(balance,0)||!SAOMedalNumber(revision,1)||!SAOMedalNumber(cost,1)||
    [cost longLongValue]>1000||(!itemScout&&![cost isEqual:@10])||
    (itemScout&&!event))return nil;
 if(!itemScout&&(![entry[@"ruleset"]isEqual:@"sword-dance-reconstruction-v1"]||
    ![[NSString stringWithFormat:@"%@_medal_top.png",banner]isEqual:entry[@"artwork"]]))return nil;
 NSArray *units=entry[@"pool"];if(![units isKindOfClass:NSArray.class]||!units.count||units.count>(itemScout?128:12))return nil;
 NSMutableArray *pool=[NSMutableArray array];NSMutableSet *ids=[NSMutableSet set];long long total=0;
 for(id unit in units){
  if(![unit isKindOfClass:NSDictionary.class]||!SAOMedalNumber(unit[@"id"],1)||
     ![@[@2,@3,@4,@5,@6]containsObject:unit[@"rarity"]]||!SAOMedalNumber(unit[@"weight"],1)||[ids containsObject:unit[@"id"]])return nil;
  [ids addObject:unit[@"id"]];total+=[unit[@"weight"]longLongValue];
  [pool addObject:@{@"characterId":unit[@"id"],@"rarity":unit[@"rarity"]}];
 }
 if(total!=10000)return nil;
 NSMutableDictionary *payment=[@{@"id":currency,@"revision":revision,@"before":balance}mutableCopy];
 if(event)payment[@"event_id"]=@(event);
 return @{@"owner":owner,@"client_id":banner,@"count":@1,@"cost":cost,@"pool":pool,@"medal":payment};
}
inline bool SAOMedalReceipt(NSDictionary *receipt,NSDictionary *selection) {
 NSDictionary *payment=selection[@"medal"];
 bool items=SAOItemScoutForBanner(selection[@"client_id"])!=nil;
 id before=receipt[items?@"items_before":@"medals_before"];
 NSNumber *after=SAOItemScoutAfterBalance(receipt,selection);
 auto cost=selection[@"cost"];
 return [receipt[@"scope"]isEqual:SAOItemScoutScopeForSelection(selection)]&&[receipt[@"player_id"]isEqual:selection[@"owner"]]&&
  [receipt[@"banner_id"]isEqual:selection[@"client_id"]]&&[receipt[@"cost"]isEqual:cost]&&
  SAOMedalNumber(cost,1)&&[cost longLongValue]<=1000&&(items||[cost isEqual:@10])&&
  [receipt[items?@"item_id":@"medal_id"]isEqual:payment[@"id"]]&&[receipt[@"revision"]isEqual:payment[@"revision"]]&&
  (payment[@"event_id"]?[receipt[@"event_id"]isEqual:payment[@"event_id"]]:!receipt[@"event_id"])&&
  [before isEqual:payment[@"before"]]&&SAOMedalNumber(before,[cost longLongValue])&&
  SAOMedalNumber(after,0)&&[before longLongValue]-[cost longLongValue]==[after longLongValue]&&
  SAOMedalNumber(receipt[@"diamonds"],0)&&[receipt[@"result"]isKindOfClass:NSDictionary.class];
}
