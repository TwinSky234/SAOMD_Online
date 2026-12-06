#include "../native/TownPromoData.hpp"
#include "../native/TownPromoCatalog.hpp"
#include "../native/TownScoutRoute.hpp"
#include <cassert>
#include <cstdio>
#include <exception>
int main(){@autoreleasepool{
 assert(saomd::townPromoMaster(10)->target==20023);assert(!saomd::townPromoMaster(0));
 NSDictionary *row=@{@"kind":@"scout",@"source_target_id":@20023,@"master_banner_id":@10,
  @"image_file":@"20021_scout_banner.png",@"cache_path":@"banner-preview/20021_scout_banner.png",
  @"manifest_revision":@1,@"starts_at":@1000.25,@"ends_at":@2000.75};
 NSDictionary *(^hub)(NSArray *)=^NSDictionary *(NSArray *rows){return @{@"scope":@"registered-town-hub-v1",@"build":@555,@"revision":@1,@"promos":rows};};
 auto h=hub(@[row]);assert([SAOTownPromoKeys(h,1000)isEqual:@[@"20021_scout_banner.png"]]);
 assert(SAOTownPromoKeys(h,999).count==0);assert(SAOTownPromoKeys(h,2000).count==0);
 auto data=SAOTownPromoData(h,@{@"20021_scout_banner.png":@"/cache/20021_scout_banner.png"},1100);
 assert([data[@"payload"][@"banners"]count]==1);assert([data[@"aliases"]count]==1);
 for(NSDictionary *bad in @[@{@"master_banner_id":@11},@{@"source_target_id":@20033},
  @{@"image_file":@"../save.png"},@{@"cache_path":@"user/save"},@{@"starts_at":@YES},
  @{@"ends_at":@900},@{@"kind":@"event"},@{@"manifest_revision":@0}]){
  NSMutableDictionary *r=[row mutableCopy];[r addEntriesFromDictionary:bad];bool rejected=false;
  try{SAOTownPromoKeys(hub(@[r]),1100);}catch(const std::exception &){rejected=true;}assert(rejected);
 }
 bool duplicate=false;try{SAOTownPromoKeys(hub(@[row,row]),1100);}catch(...){duplicate=true;}assert(duplicate);
 for(NSDictionary *paths in @[@{},@{@"20021_scout_banner.png":@"relative.png"},@{@"20021_scout_banner.png":@"/cache/other.png"}]){
  assert([SAOTownPromoData(h,paths,1100)[@"payload"][@"banners"]count]==0);
 }
 NSString *digest=[@"a" stringByPaddingToLength:64 withString:@"a" startingAtIndex:0];
 NSDictionary *promo=@{@"masterBannerId":@10,@"sourceTargetId":@20023,@"imageFile":@"20021_scout_banner.png",@"actionKind":@"scout"};
 NSDictionary *banner=@{@"clientId":@555001,@"catalogDigest":digest,@"backendBannerId":@"personal-client555",@"displayOrder":@0,@"isDefault":@YES,
  @"mode":@"normal",@"drawsEnabled":@NO,@"name":@"Default Scout",@"description":@"Registered Scout",@"townPromo":promo,
  @"art":@{@"kind":@"bundled-default",@"key":@"dream_stage_default.jpg"},@"poolCount":@1,@"totalWeight":@100,
  @"pool":@[@{@"characterId":@35001,@"weight":@100,@"rarity":@5}],@"prices":@[@{@"count":@1,@"cost":@25},@{@"count":@11,@"cost":@250}]};
 NSDictionary *catalog=@{@"scope":@"registered-live-scout-catalog",@"version":@1,@"build":@555,@"defaultBannerId":@"personal-client555",@"defaultClientId":@555001,
  @"refresh":@"on-every-scout-open",@"catalogDigest":digest,@"drawsEnabled":@NO,@"pilotMaxCount":@0,@"banners":@[banner]};
 NSDictionary *weapon=@{@"kind":@"weapon",@"source_target_id":@10021,@"master_banner_id":@11,
  @"image_file":@"10021_weapon_banner.png",@"cache_path":@"banner-preview/10021_weapon_banner.png",
  @"manifest_revision":@1,@"starts_at":@1000,@"ends_at":@2000,@"scout_client_id":@1555102};
 auto weaponRoutes=SAOTownScoutRoutes(hub(@[weapon]),catalog,1100);
 assert([weaponRoutes[@"11"][@"target"]isEqual:@1555102]&&[weaponRoutes[@"11"][@"type"]isEqual:@2]);
 auto routes=SAOTownScoutRoutes(h,catalog,1100);assert([routes[@"10"][@"target"]isEqual:@555001]);
 NSDictionary *owner=@{@"player_id":@"synthetic"};SAOSetTownScoutRoutes(owner,routes);
 assert([SAOTownScoutRoute(owner,10,1100)isEqual:routes[@"10"]]);assert(!SAOTownScoutRoute(owner,10,2000));assert(!SAOTownScoutRoute(@{@"player_id":@"other"},10,1100));
 assert(SAOTownScoutRoutes(h,catalog,2000).count==0);
 auto badPromo=[promo mutableCopy];badPromo[@"sourceTargetId"]=@20033;auto badBanner=[banner mutableCopy];badBanner[@"townPromo"]=badPromo;
 auto badCatalog=[catalog mutableCopy];badCatalog[@"banners"]=@[badBanner];bool badRoute=false;try{SAOTownScoutRoutes(h,badCatalog,1100);}catch(...){badRoute=true;}assert(badRoute);
 saomd::TownScoutBanner original(10,20023),projected(10,555001);auto preserved=original.bytes;
 assert(saomd::originalTownScoutBanner(original.table(),10,20023));assert(saomd::originalTownScoutBanner(projected.table(),10,555001));
 assert(!saomd::originalTownScoutBanner(original.table(),15,20023)&&!saomd::originalTownScoutBanner(original.table(),10,555001));assert(original.bytes==preserved);
 projected.bytes[24]=2;assert(!saomd::originalTownScoutBanner(projected.table(),10,555001));
 puts("PASS: Town promotions match original IDs/targets/images, active dates and verified paths; unrelated metadata rejected.");
}return 0;}
