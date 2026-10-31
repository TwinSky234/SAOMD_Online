#include "TownPromoData.hpp"
#include "TownPromoCatalog.hpp"
#include <stdexcept>
#include <set>
#include <cmath>
static NSInteger number(id n,NSInteger minimum,NSInteger maximum){
 if(![n isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)n)==CFBooleanGetTypeID()||
    [n doubleValue]<minimum||[n doubleValue]>maximum||[n doubleValue]!=[n longLongValue])
  throw std::invalid_argument("Invalid Town promotion integer");
 return [n integerValue];
}
static NSInteger epoch(id n){
 if(![n isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)n)==CFBooleanGetTypeID()||
    !std::isfinite([n doubleValue])||[n doubleValue]<1||[n doubleValue]>INT32_MAX)
  throw std::invalid_argument("Invalid Town promotion date");
 return static_cast<NSInteger>(std::floor([n doubleValue]));
}
static NSArray *promos(NSDictionary *hub,NSInteger now){
 if(![hub isKindOfClass:NSDictionary.class]||![hub[@"scope"]isEqual:@"registered-town-hub-v1"]||
    ![hub[@"build"]isEqual:@555]||![hub[@"promos"]isKindOfClass:NSArray.class]||[hub[@"promos"]count]>16||now<1)
  throw std::invalid_argument("Invalid Town promotion metadata");
 number(hub[@"revision"],1,INT32_MAX);NSMutableArray *active=[NSMutableArray array];std::set<std::uint32_t> ids;
 for(id row in hub[@"promos"]){
  if(![row isKindOfClass:NSDictionary.class]||![row[@"kind"]isEqual:@"scout"])
   throw std::invalid_argument("Unsupported Town promotion");
  auto id=number(row[@"master_banner_id"],1,UINT32_MAX),target=number(row[@"source_target_id"],1,UINT32_MAX);
  auto start=epoch(row[@"starts_at"]),end=epoch(row[@"ends_at"]);
  const auto *master=saomd::townPromoMaster(static_cast<std::uint32_t>(id));
  if(!master||master->target!=target||!ids.insert(static_cast<std::uint32_t>(id)).second||end<=start)
   throw std::invalid_argument("Town promotion does not match original master");
  NSString *logical=[NSString stringWithUTF8String:master->image],*key=logical.lastPathComponent;
  if(![row[@"image_file"]isEqual:key]||![row[@"cache_path"]isEqual:[@"banner-preview/" stringByAppendingString:key]])
   throw std::invalid_argument("Town promotion image does not match original master");
  number(row[@"manifest_revision"],1,INT32_MAX);
  if(start<=now&&now<end)[active addObject:@{@"id":@(id),@"closed_at":@(end),@"logical":logical,@"key":key}];
 }
 return active;
}
NSArray<NSString *> *SAOTownPromoKeys(NSDictionary *hub,NSInteger now){
 NSMutableArray *keys=[NSMutableArray array];for(NSDictionary *row in promos(hub,now))if(![keys containsObject:row[@"key"]])[keys addObject:row[@"key"]];return keys;
}
NSDictionary *SAOTownPromoData(NSDictionary *hub,NSDictionary *paths,NSInteger now){
 if(![paths isKindOfClass:NSDictionary.class])throw std::invalid_argument("Town promotion cache is unavailable");
 NSMutableArray *banners=[NSMutableArray array];NSMutableDictionary *aliases=[NSMutableDictionary dictionary];
 for(NSDictionary *row in promos(hub,now)){
  NSString *path=paths[row[@"key"]];
  if(![path isKindOfClass:NSString.class]||!path.isAbsolutePath||![path.lastPathComponent isEqual:row[@"key"]])
   throw std::invalid_argument("Town promotion image has not been verified");
  // Original Town caller14132c requests position2 from GameApi4127e0.
  // BannerWidget's layout argument is a separate field, not this position.
  [banners addObject:@{@"id":row[@"id"],@"position":@2,@"closed_at":row[@"closed_at"]}];aliases[row[@"logical"]]=row[@"key"];
 }
 return @{@"payload":@{@"banners":banners},@"aliases":aliases};
}
