#include "../native/ScoutCatalog.hpp"
#include "../native/ScoutListDelivery.hpp"
#include "../native/MedalScoutData.hpp"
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
  NSDictionary *images=@{};
  NSDictionary *native=SAOScoutCatalogData(catalog,images);
  require([native[@"lottery_list"] count]==0);
  NSMutableDictionary *scheduled=[banner mutableCopy];
  [scheduled addEntriesFromDictionary:@{@"clientId":@600025,@"displayOrder":@1,@"isDefault":@NO,
    @"catalogDigest":[@"b" stringByPaddingToLength:64 withString:@"b" startingAtIndex:0],
    @"art":@{@"kind":@"scheduled-original",@"key":@"20023_scout_top.png"},@"featuredCharacterIds":@[@35001],
    @"startsAt":@1795060800,@"endsAt":@1795147200}];
  NSMutableDictionary *rotating=[catalog mutableCopy];rotating[@"banners"]=@[banner,scheduled];
  NSMutableDictionary *rotatingImages=[images mutableCopy];rotatingImages[@"20023_scout_top.png"]=@"/private/verified/banners/20023.png";
  NSArray *rotation=SAOScoutCatalogData(rotating,rotatingImages)[@"lottery_list"];
  require(rotation.count==1&&[rotation[0][@"info"][@"id"]isEqual:@600025]);
  require([rotation[0][@"info"][@"button_image_path"]isEqual:rotatingImages[@"20023_scout_top.png"]]);
  require([rotation[0][@"price_list"][1][@"price"]isEqual:@250]);
  require([rotation[0][@"info"][@"opened_at"]isEqual:@1795060800]&&[rotation[0][@"info"][@"closed_at"]isEqual:@1795147200]);
  require([SAOScoutDetailsHTML(scheduled) containsString:@"Closes 20 Nov 2026, 12:00 SGT"]);
  require(![SAOScoutDetailsHTML(banner) containsString:@"Closes "]);
  NSMutableDictionary *badTime=[scheduled mutableCopy];badTime[@"endsAt"]=@YES;
  require(![SAOScoutDetailsHTML(badTime) containsString:@"Closes "]);
  rotating[@"banners"]=@[banner,badTime];
  NSDictionary *badTimeInfo=SAOScoutCatalogData(rotating,rotatingImages)[@"lottery_list"][0][@"info"];
  require([badTimeInfo[@"opened_at"]isEqual:@0]&&[badTimeInfo[@"closed_at"]isEqual:@2147483647]);
  rotating[@"banners"]=@[banner,scheduled];
  NSDictionary *promo=@{@"starts_at":@1795060800,@"ends_at":@1795147200};
  NSMutableDictionary *weapon=[banner mutableCopy];
  [weapon addEntriesFromDictionary:@{@"clientId":@1555101,@"groups":@[],@"townPromo":promo}];
  require([SAOScoutDetailsHTML(weapon) containsString:@"Closes 20 Nov 2026, 12:00 SGT"]);
  weapon[@"clientId"]=@555101;
  weapon[@"startsAt"]=@1795060800;
  weapon[@"endsAt"]=@1795147200;
  require(![SAOScoutDetailsHTML(weapon) containsString:@"Closes "]);
  NSDictionary *medal=@{@"id":@110085,@"name":@"Gold Medal Scout",@"tier":@"gold",
   @"medal_id":@12,@"cost":@1,@"endsAt":@1795147200,@"pool":@[@{@"id":@35001,@"weight":@1,@"rarity":@5}]};
  require([SAOScoutDetailsHTML(medal) containsString:@"Closes 20 Nov 2026, 12:00 SGT"]);
  NSMutableDictionary *item=[@{@"id":@1700030006,@"name":@"Record Crystal Scout",@"item_id":@30006,@"cost":@1,
   @"starts_at":@"2026-11-19T04:00:00Z",@"expires_at":@"2026-11-20T04:00:00.000Z",
   @"pool":@[@{@"id":@35001,@"weight":@5000,@"rarity":@5,@"name":@"Featured unit"},
            @{@"id":@74001,@"weight":@5000,@"rarity":@4,@"name":@"Other unit"}],
   @"featured_character_ids":@[@35001]} mutableCopy];
  NSArray *featured=SAOEventScoutFeaturedItems(item);
  require(featured.count==1&&[featured[0][@"item_id"]isEqual:@35001]&&[featured[0][@"animation_rarity"]isEqual:@5]);
  NSString *itemDetails=SAOScoutDetailsHTML(item);
  require([itemDetails containsString:@"Closes 20 Nov 2026, 12:00 SGT"]);
  require([itemDetails containsString:@"Featured unit <small>Featured</small>"]&&
          ![itemDetails containsString:@"Other unit <small>Featured</small>"]);
  item[@"ends_at"]=item[@"expires_at"];[item removeObjectForKey:@"expires_at"];
  require([SAOScoutDetailsHTML(item) containsString:@"Closes 20 Nov 2026, 12:00 SGT"]);
  for(NSArray *ids in @[@[@35001,@35001],@[@35001,@42],@[@YES],@[@35001.5]]){
    item[@"featured_character_ids"]=ids;
    require(SAOEventScoutFeaturedItems(item).count==0);
  }
  [item removeObjectForKey:@"featured_character_ids"];
  require(SAOEventScoutFeaturedItems(item).count==0);
  require([rotation[0][@"item"][0][@"item_id"]isEqual:@35001]);
  require([native[@"function_lock"] count]==0);
  for(NSDictionary *change in @[@{@"build":@609},@{@"catalogDigest":@"bad"},@{@"pilotMaxCount":@11},@{@"banners":@[]}]){
    NSMutableDictionary *bad=[catalog mutableCopy];[bad addEntriesFromDictionary:change];bool stopped=false;
    try{SAOScoutCatalogData(bad,images);}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  }
  for(NSDictionary *change in @[@{@"totalWeight":@101},@{@"pool":@[@{@"characterId":@35001,@"weight":@YES,@"rarity":@5}]},@{@"prices":@[]},@{@"displayOrder":@1}]){
    NSMutableDictionary *bad=[banner mutableCopy];[bad addEntriesFromDictionary:change];NSMutableDictionary *root=[catalog mutableCopy];root[@"banners"]=@[bad];bool stopped=false;
    try{SAOScoutCatalogData(root,images);}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  }
  bool stopped=false;try{SAOScoutCatalogData(rotating,@{@"20023_scout_top.png":@"https://untrusted.invalid/banner.png"});}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  NSString *owner=@"11111111-1111-4111-8111-111111111111";
  require([SAOItemScoutForBanner(@1700060203)isEqual:@60203]&&
          [SAOItemScoutForBanner(@1806020302)isEqual:@60203]);
  require([SAOItemScoutForBanner(@1806010305)isEqual:@60103]&&
          [SAOItemScoutForBanner(@1806010399)isEqual:@60103]);
  for(id invalid in @[@YES,@"1806020302",@1700000000,@1800000000,@1800000002,@1806020300,
                       @1806020301,@1806020302.5,@2147483648LL])
    require(SAOItemScoutForBanner(invalid)==nil);
  NSDictionary *vip=@{@"id":@1806020302,@"item_id":@60203,@"item_balance":@2,@"revision":@9,@"cost":@1,
     @"pool":@[@{@"id":@165012,@"rarity":@5,@"weight":@10000}]};
  NSDictionary *vipSelection=SAOMedalScoutSelection(vip,owner,410701,true);
  require([vipSelection[@"client_id"]isEqual:@1806020302]&&[vipSelection[@"medal"][@"id"]isEqual:@60203]);
  require(SAOMedalScoutSelection(vip,owner,0,true)==nil&&SAOMedalScoutSelection(vip,owner,410701,false)==nil);
  NSMutableDictionary *vipReceipt=[@{@"scope":@"registered-item-scout",@"player_id":owner,@"banner_id":@1806020302,
     @"item_id":@60203,@"items_before":@2,@"items_after":@1,@"revision":@9,@"cost":@1,@"event_id":@410701,
     @"diamonds":@0,@"result":@{}} mutableCopy];
  require(SAOMedalReceipt(vipReceipt,vipSelection));
  vipReceipt[@"banner_id"]=@1700060203;
  require(!SAOMedalReceipt(vipReceipt,vipSelection));
  stopped=false;try{SAOScoutSelectionData(catalog,owner,555001,1);}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  NSMutableDictionary *enabledBanner=[banner mutableCopy];enabledBanner[@"drawsEnabled"]=@YES;
  NSMutableDictionary *enabled=[catalog mutableCopy];enabled[@"drawsEnabled"]=@YES;enabled[@"pilotMaxCount"]=@1;enabled[@"banners"]=@[enabledBanner];
  NSDictionary *selection=SAOScoutSelectionData(enabled,owner,555001,1);
  require([selection[@"owner"] isEqual:owner]&&[selection[@"client_id"] isEqual:@555001]&&[selection[@"cost"] isEqual:@25]);
  require([selection[@"pool"] isEqual:@[@{@"characterId":@35001,@"rarity":@5}]]&&[selection[@"catalog_digest"] isEqual:digest]);
  for(auto pair:{std::pair<std::uint32_t,std::uint32_t>{555001,11},{555001,0},{555001,2},{555002,1}}){
    stopped=false;try{SAOScoutSelectionData(enabled,owner,pair.first,pair.second);}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  }
  stopped=false;try{SAOScoutSelectionData(enabled,@"foreign",555001,1);}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  enabled[@"pilotMaxCount"]=@11;selection=SAOScoutSelectionData(enabled,owner,555001,11);
  require([selection[@"count"] isEqual:@11]&&[selection[@"cost"] isEqual:@250]);
  scheduled[@"drawsEnabled"]=@YES;enabled[@"banners"]=@[enabledBanner,scheduled];
  selection=SAOScoutSelectionData(enabled,owner,600025,1);
  require([selection[@"client_id"]isEqual:@600025]&&[selection[@"catalog_digest"]isEqual:scheduled[@"catalogDigest"]]);
  require([SAOScoutCatalogAvailableData(enabled,@{})[@"lottery_list"]count]==0);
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
