#include "../native/ScoutCatalog.hpp"
#include "../native/ScoutListDelivery.hpp"
#include <cstdio>
#include <cstdlib>
#include <utility>
static unsigned checks;
static void require(bool value){if(!value)std::abort();++checks;}
template<class F>const void *table(const F &f){void *p=nullptr;std::memcpy(&p,reinterpret_cast<const unsigned char *>(&f)+24,8);return *static_cast<void **>(p);}
int main(){@autoreleasepool{
  NSString *digest=[@"a" stringByPaddingToLength:64 withString:@"a" startingAtIndex:0];
  NSDictionary *banner=@{@"clientId":@555001,@"catalogDigest":digest,@"backendBannerId":@"personal-client555",@"displayOrder":@0,@"isDefault":@YES,
    @"mode":@"normal",@"drawsEnabled":@NO,@"name":@"Default Scout",@"description":@"Registered character Scout",
    @"art":@{@"kind":@"bundled-default",@"key":@"dream_stage_default.jpg"},@"poolCount":@1,@"totalWeight":@100,
    @"pool":@[@{@"characterId":@35001,@"weight":@100,@"rarity":@5}],@"prices":@[@{@"count":@1,@"cost":@25},@{@"count":@11,@"cost":@250}]};
  NSDictionary *catalog=@{@"scope":@"registered-live-scout-catalog",@"version":@1,@"build":@555,@"defaultBannerId":@"personal-client555",@"defaultClientId":@555001,
    @"refresh":@"on-every-scout-open",@"catalogDigest":digest,@"drawsEnabled":@NO,@"pilotMaxCount":@0,@"banners":@[banner]};
  NSDictionary *images=@{@"dream_stage_default.jpg":@"/private/verified/banners/default.jpg"};
  NSDictionary *native=SAOScoutCatalogData(catalog,images);
  require([native[@"lottery_list"] count]==0);
  NSMutableDictionary *scheduled=[banner mutableCopy];
  [scheduled addEntriesFromDictionary:@{@"clientId":@600025,@"displayOrder":@1,@"isDefault":@NO,
    @"catalogDigest":[@"b" stringByPaddingToLength:64 withString:@"b" startingAtIndex:0],
    @"art":@{@"kind":@"scheduled-original",@"key":@"20023_scout_top.png"}}];
  NSMutableDictionary *rotating=[catalog mutableCopy];rotating[@"banners"]=@[banner,scheduled];
  NSMutableDictionary *rotatingImages=[images mutableCopy];rotatingImages[@"20023_scout_top.png"]=@"/private/verified/banners/20023.png";
  NSArray *rotation=SAOScoutCatalogData(rotating,rotatingImages)[@"lottery_list"];
  require(rotation.count==1&&[rotation[0][@"info"][@"id"]isEqual:@600025]);
  require([rotation[0][@"info"][@"button_image_path"]isEqual:rotatingImages[@"20023_scout_top.png"]]);
  require([rotation[0][@"price_list"][1][@"price"]isEqual:@250]);
  require([native[@"function_lock"] count]==0);
  for(NSDictionary *change in @[@{@"build":@609},@{@"catalogDigest":@"bad"},@{@"pilotMaxCount":@11},@{@"banners":@[]}]){
    NSMutableDictionary *bad=[catalog mutableCopy];[bad addEntriesFromDictionary:change];bool stopped=false;
    try{SAOScoutCatalogData(bad,images);}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  }
  for(NSDictionary *change in @[@{@"totalWeight":@101},@{@"pool":@[@{@"characterId":@35001,@"weight":@YES,@"rarity":@5}]},@{@"prices":@[]},@{@"displayOrder":@1}]){
    NSMutableDictionary *bad=[banner mutableCopy];[bad addEntriesFromDictionary:change];NSMutableDictionary *root=[catalog mutableCopy];root[@"banners"]=@[bad];bool stopped=false;
    try{SAOScoutCatalogData(root,images);}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  }
  bool stopped=false;try{SAOScoutCatalogData(catalog,@{@"dream_stage_default.jpg":@"https://untrusted.invalid/banner.png"});}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  NSString *owner=@"11111111-1111-4111-8111-111111111111";
  stopped=false;try{SAOScoutSelectionData(catalog,images,owner,555001,1);}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  NSMutableDictionary *enabledBanner=[banner mutableCopy];enabledBanner[@"drawsEnabled"]=@YES;
  NSMutableDictionary *enabled=[catalog mutableCopy];enabled[@"drawsEnabled"]=@YES;enabled[@"pilotMaxCount"]=@1;enabled[@"banners"]=@[enabledBanner];
  NSDictionary *selection=SAOScoutSelectionData(enabled,images,owner,555001,1);
  require([selection[@"owner"] isEqual:owner]&&[selection[@"client_id"] isEqual:@555001]&&[selection[@"cost"] isEqual:@25]);
  require([selection[@"pool"] isEqual:@[@{@"characterId":@35001,@"rarity":@5}]]&&[selection[@"catalog_digest"] isEqual:digest]);
  for(auto pair:{std::pair<std::uint32_t,std::uint32_t>{555001,11},{555001,0},{555001,2},{555002,1}}){
    stopped=false;try{SAOScoutSelectionData(enabled,images,owner,pair.first,pair.second);}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  }
  stopped=false;try{SAOScoutSelectionData(enabled,images,@"foreign",555001,1);}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  enabled[@"pilotMaxCount"]=@11;selection=SAOScoutSelectionData(enabled,images,owner,555001,11);
  require([selection[@"count"] isEqual:@11]&&[selection[@"cost"] isEqual:@250]);
  unsigned calls=0;
  std::function<void(const saomd::LotteryPointers &,bool,const saomd::ScoutLocks &)> callback=[&](const auto &rows,bool ok,const auto &locks){
    require(ok && rows.size()==1 && locks.empty());delete static_cast<int *>(rows[0]);++calls;
  };
  saomd::ScoutListDelivery delivery(&callback,table(callback));saomd::NativeValueMap map;
  auto parser=[](void *p,void *http,const saomd::NativeValueMap *,const std::int32_t *response){
    require(!http && *response==200);static_cast<saomd::ScoutHTTPClosure *>(p)->completion({new int(555001)},true,{});
  };
  require(delivery.deliver(map,parser));delivery.fail();require(calls==1);
  stopped=false;try{delivery.deliver(map,parser);}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  std::printf("PASS: %u Scout catalogue, local-image and callback ownership assertions; no draw.\n",checks);
}return 0;}
