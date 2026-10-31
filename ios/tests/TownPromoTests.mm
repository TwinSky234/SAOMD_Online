#include "../native/TownPromoData.hpp"
#include "../native/TownPromoCatalog.hpp"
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
  bool rejected=false;try{SAOTownPromoData(h,paths,1100);}catch(...){rejected=true;}assert(rejected);
 }
 puts("PASS: Town promotions match original IDs/targets/images, active dates and verified paths; unrelated metadata rejected.");
}return 0;}
