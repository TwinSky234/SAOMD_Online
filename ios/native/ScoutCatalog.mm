#include "ScoutCatalog.hpp"
#include <stdexcept>
#include "ScoutDrawData.hpp"
static void require(bool value){if(!value)throw std::invalid_argument("Invalid registered Scout catalogue");}
static long long integer(id n,long long low,long long high){
  require([n isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID() &&
    [n doubleValue]>=low && [n doubleValue]<=high && [n doubleValue]==[n longLongValue]);return [n longLongValue];
}
static bool digest(id value){return [value isKindOfClass:NSString.class] && [value rangeOfString:@"^[a-f0-9]{64}$" options:NSRegularExpressionSearch].location!=NSNotFound;}
NSDictionary *SAOScoutCatalogForPendingStepUp(NSDictionary *catalog,NSDictionary *transaction){
  if(!SAOScoutPendingStepUp(transaction))return catalog;
  NSDictionary *selection=transaction[@"selection"],*step=transaction[@"receipt"][@"step_up"];
  NSMutableArray *pool=[NSMutableArray array];
  for(NSDictionary *row in selection[@"pool"]){
    NSMutableDictionary *entry=[row mutableCopy];entry[@"weight"]=@1;[pool addObject:entry];
  }
  // This is a saved-result button, never a quote sent to the draw endpoint.
  NSMutableArray *banners=[NSMutableArray array];
  for(NSDictionary *banner in catalog[@"banners"]){
    if([banner[@"mode"]isEqual:@"step_up"])continue;
    NSMutableDictionary *row=[banner mutableCopy];row[@"displayOrder"]=@(banners.count);[banners addObject:row];
  }
  if(![catalog[@"drawsEnabled"]boolValue]||![catalog[@"pilotMaxCount"]isEqual:@11])return catalog;
  [banners addObject:@{@"backendBannerId":@"personal-client555",@"clientId":selection[@"client_id"],
    @"catalogDigest":selection[@"catalog_digest"],@"mode":@"step_up",@"stepUp":step,
    @"drawsEnabled":@YES,@"isDefault":@NO,@"displayOrder":@(banners.count),
    @"name":@"Resume Promised Sword Scout",@"description":@"Your saved result is ready to collect.",
    @"scheduledSourceBannerId":@"personal-stepup-archive-21181-v3",
    @"art":@{@"kind":@"scheduled-original",@"key":@"21181_scout_top_s.png"},
    @"pool":pool,@"poolCount":@(pool.count),@"totalWeight":@(pool.count),
    @"prices":@[@{@"count":@11,@"cost":@0}],@"savedStepUpResult":@YES}];
  NSMutableDictionary *next=[catalog mutableCopy];next[@"banners"]=banners;return next;
}
NSDictionary *SAOScoutCatalogData(NSDictionary *c,NSDictionary *images){
  require([c isKindOfClass:NSDictionary.class] && [images isKindOfClass:NSDictionary.class]);
  require([c[@"scope"] isEqual:@"registered-live-scout-catalog"] && [c[@"defaultBannerId"] isEqual:@"personal-client555"] &&
    [c[@"refresh"] isEqual:@"on-every-scout-open"] && digest(c[@"catalogDigest"]));
  integer(c[@"version"],1,1);integer(c[@"build"],555,555);integer(c[@"defaultClientId"],555001,555001);
  id enabled=c[@"drawsEnabled"];
  require([enabled isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)enabled)==CFBooleanGetTypeID());
  auto maximum=integer(c[@"pilotMaxCount"],0,11);require([enabled boolValue]?(maximum==1||maximum==11):maximum==0);
  id banners=c[@"banners"];require([banners isKindOfClass:NSArray.class] && [banners count]>0 && [banners count]<=128);
  NSMutableSet *ids=[NSMutableSet set],*digests=[NSMutableSet set];NSMutableArray *list=[NSMutableArray array];
  NSUInteger order=0;
  for(id b in banners){
    require([b isKindOfClass:NSDictionary.class]);NSNumber *client=b[@"clientId"];integer(client,1,INT32_MAX);
    require(![ids containsObject:client]);[ids addObject:client];
    require(digest(b[@"catalogDigest"]) && ![digests containsObject:b[@"catalogDigest"]]);[digests addObject:b[@"catalogDigest"]];
    const bool stepUp=[b[@"mode"] isEqual:@"step_up"];
    require([b[@"backendBannerId"] isEqual:@"personal-client555"] && (stepUp || [b[@"mode"] isEqual:@"normal"]) &&
      [b[@"drawsEnabled"] isEqual:enabled] && [b[@"isDefault"] isEqual:@(order==0)]);
    auto step=stepUp?integer(b[@"stepUp"][@"step"],1,6):0;
    if(stepUp){
      auto sequence=integer(b[@"stepUp"][@"sequence"],1,100000);
      require(order>0&&maximum==11&&[client longLongValue]==1600000000+sequence&&
        [b[@"scheduledSourceBannerId"]isEqual:@"personal-stepup-archive-21181-v3"]);
    }
    integer(b[@"displayOrder"],order,order);if(!order)integer(client,555001,555001);else require(![client isEqual:@555001]);
    for(NSString *field in @[@"name",@"description"])require([b[field] isKindOfClass:NSString.class] && [b[field] length] <= ([field isEqual:@"name"]?96:255));
    require([b[@"name"] length]>0);
    id art=b[@"art"];require([art isKindOfClass:NSDictionary.class]);id key=art[@"key"];
    bool bundled=[art[@"kind"] isEqual:@"bundled-default"] && [key isEqual:@"dream_stage_default.jpg"];
    bool scheduled=[art[@"kind"] isEqual:@"scheduled-original"] && [key isKindOfClass:NSString.class] &&
      [key rangeOfString:@"^[A-Za-z0-9_.-]+\\.png$" options:NSRegularExpressionSearch].location!=NSNotFound;
    require(bundled||scheduled);
    id pool=b[@"pool"]?:([banners count]==1?c[@"pool"]:nil);require([pool isKindOfClass:NSArray.class] && [pool count]>0 && [pool count]<=4096);
    NSMutableSet *masters=[NSMutableSet set];long long weight=0;
    for(id row in pool){require([row isKindOfClass:NSDictionary.class]);integer(row[@"characterId"],1,INT32_MAX);
      require(![masters containsObject:row[@"characterId"]]);[masters addObject:row[@"characterId"]];
      integer(row[@"rarity"],1,6);weight+=integer(row[@"weight"],1,INT32_MAX);require(weight<=INT32_MAX);}
    integer(b[@"poolCount"],[pool count],[pool count]);integer(b[@"totalWeight"],weight,weight);
    id prices=b[@"prices"];require([prices isKindOfClass:NSArray.class] && [prices count]==(stepUp?1:2));
    NSMutableArray *nativePrices=[NSMutableArray array];NSUInteger i=0;
    for(id option in prices){require([option isKindOfClass:NSDictionary.class]);int count=(stepUp||i)?11:1;
      integer(option[@"count"],count,count);
      if(stepUp&&[b[@"savedStepUpResult"]isEqual:@YES])integer(option[@"cost"],0,0);
      else integer(option[@"cost"],1,INT32_MAX);
      [nativePrices addObject:@{@"consume_type":@1,@"consume_master_item_id":@0,@"remain_limit_count":@0,
        @"count_type":@(count==11?2:1),@"price":option[@"cost"],@"bonus_item_id":@0}];++i;}
    // Validate the permanent server row for compatibility, but keep it out of the in-game rotation.
    if(bundled&&[client isEqual:@555001]){++order;continue;}
    NSString *image=images[key];
    require([image isKindOfClass:NSString.class] && image.isAbsolutePath && image.length<=4096 &&
      [image isEqual:image.stringByStandardizingPath] && [image rangeOfString:@"://"].location==NSNotFound);
    [list addObject:@{@"info":@{@"id":client,@"type":@2,@"name":b[@"name"],@"description":b[@"description"],
      // Build609's original Lottery parser reads this from info while
      // constructing each price button. It never reads preview_image_path.
      @"button_image_path":image,@"opened_at":@0,@"closed_at":@2147483647,@"step":@(step),@"step_type":stepUp?@[@1]:@[],@"label_image":@[]},
      @"item":@[],@"price_list":nativePrices}];++order;
  }
  return @{@"lottery_list":list,@"function_lock":@[]};
}
NSDictionary *SAOScoutSelectionData(NSDictionary *catalog,NSDictionary *images,NSString *owner,std::uint32_t client,std::uint32_t count){
  SAOScoutCatalogData(catalog,images); // Validate the entire current catalogue.
  require([owner isKindOfClass:NSString.class]&&[owner rangeOfString:@"^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$" options:NSRegularExpressionSearch].location!=NSNotFound);
  require((count==1||count==11)&&[catalog[@"drawsEnabled"] boolValue]&&count<=[catalog[@"pilotMaxCount"] unsignedIntValue]);
  NSDictionary *chosen=nil;
  for(NSDictionary *banner in catalog[@"banners"])if([banner[@"clientId"] unsignedIntValue]==client){require(!chosen);chosen=banner;}
  require(chosen!=nil&&![chosen[@"savedStepUpResult"]isEqual:@YES]);
  NSNumber *cost=nil;for(NSDictionary *price in chosen[@"prices"])if([price[@"count"] unsignedIntValue]==count)cost=price[@"cost"];
  require(cost!=nil);NSMutableArray *pool=[NSMutableArray array];
  NSArray *rows=chosen[@"pool"]?:catalog[@"pool"];
  for(NSDictionary *row in rows)[pool addObject:@{@"characterId":row[@"characterId"],@"rarity":row[@"rarity"]}];
  return @{@"owner":owner,@"client_id":@(client),@"catalog_digest":chosen[@"catalogDigest"],@"count":@(count),@"cost":cost,@"pool":pool};
}
