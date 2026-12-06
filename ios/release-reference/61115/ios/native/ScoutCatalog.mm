#include "ScoutCatalog.hpp"
#include <stdexcept>
#include "ScoutDrawData.hpp"
#include "ScoutDisplaySchedule.hpp"
#include "WeaponStepQuote.hpp"
#include <algorithm>
static void require(bool value){if(!value)throw std::invalid_argument("Invalid registered Scout catalogue");}
static bool integerInRange(id n,long long low,long long high){
  return [n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&
    [n doubleValue]>=low&&[n doubleValue]<=high&&[n doubleValue]==[n longLongValue];
}
static long long integer(id n,long long low,long long high){
  require(integerInRange(n,low,high));return [n longLongValue];
}
static bool digest(id value){return [value isKindOfClass:NSString.class] && [value rangeOfString:@"^[a-f0-9]{64}$" options:NSRegularExpressionSearch].location!=NSNotFound;}
static NSArray *featuredItems(NSArray *featured,NSArray *pool,NSString *masterKey){
  NSMutableArray *items=[NSMutableArray array];
  for(NSNumber *master in featured){
    for(NSDictionary *row in pool)if([row[masterKey]isEqual:master]){
      [items addObject:@{@"item_id":master,@"item_type":@1,@"amount":@1,
        @"animation_rarity":row[@"rarity"],@"slot_skill":@[]}];
      break;
    }
  }
  return items;
}
NSArray *SAOScoutFeaturedItems(NSNumber *source,NSArray *pool,NSString *masterKey){
  NSArray *featured=@{
    @20023:@[@34002,@164002,@84003,@104002,@144001],
    @20033:@[@164004,@64002,@24005,@84004,@104003],
    @21181:@[@16005,@26006],
    @110085:@[@34004,@64005],@110086:@[@34004,@64005],@110087:@[@34004,@64005]
  }[source?:@0];
  return featuredItems(featured,pool,masterKey);
}
NSArray *SAOEventScoutFeaturedItems(NSDictionary *banner){
  NSArray *pool=banner[@"pool"];
  if(![pool isKindOfClass:NSArray.class]||pool.count>128)return @[];
  for(id row in pool)
    if(![row isKindOfClass:NSDictionary.class]||!integerInRange(row[@"id"],1,INT32_MAX)||
       !integerInRange(row[@"rarity"],2,6))return @[];
  if(banner[@"medal_id"])return SAOScoutFeaturedItems(banner[@"id"],pool,@"id");
  NSArray *featured=banner[@"featured_character_ids"];
  if(!banner[@"item_id"]||![featured isKindOfClass:NSArray.class]||featured.count>24)return @[];
  NSMutableSet *unique=[NSMutableSet setWithCapacity:featured.count];
  for(id master in featured){
    if(!integerInRange(master,1,INT32_MAX)||[unique containsObject:master])return @[];
    [unique addObject:master];
  }
  NSArray *items=featuredItems(featured,pool,@"id");
  return items.count==featured.count?items:@[];
}
static NSArray *characterFeaturedItems(NSDictionary *banner,NSArray *pool){
  NSArray *featured=banner[@"featuredCharacterIds"];
  return [featured isKindOfClass:NSArray.class]?featuredItems(featured,pool,@"characterId"):
    SAOScoutFeaturedItems(banner[@"scheduledSourceTargetId"],pool,@"characterId");
}

static NSString *escapeHTML(NSString *value){
  value=[value stringByReplacingOccurrencesOfString:@"&" withString:@"&amp;"];
  value=[value stringByReplacingOccurrencesOfString:@"<" withString:@"&lt;"];
  return [value stringByReplacingOccurrencesOfString:@">" withString:@"&gt;"];
}

static NSString *scoutClosingTime(NSDictionary *banner){
  auto schedule=saomd::scoutDisplaySchedule(banner);
  if(!schedule.scheduled)return nil;
  NSDateFormatter *formatter=[NSDateFormatter new];
  formatter.locale=[NSLocale localeWithLocaleIdentifier:@"en_SG"];
  formatter.timeZone=[NSTimeZone timeZoneWithName:@"Asia/Singapore"];
  formatter.dateFormat=@"d MMM yyyy, HH:mm";
  NSDate *closes=[NSDate dateWithTimeIntervalSince1970:schedule.closes];
  return [formatter stringFromDate:closes];
}

static NSDictionary *archivedCharacterNames(){
  static NSDictionary *names;
  static dispatch_once_t once;
  dispatch_once(&once,^{
    NSURL *url=[NSBundle.mainBundle URLForResource:@"SAOMDScoutCharacterNames" withExtension:@"json"];
    NSData *data=url?[NSData dataWithContentsOfURL:url]:nil;
    names=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;
  });
  return names;
}

static void appendRates(NSMutableString *html,NSArray *pool,NSSet *featured,NSString *idKey,NSString *fallbackName){
  double total=0;
  double byRarity[7]{};
  for(NSDictionary *row in pool){
    const auto rarity=[row[@"rarity"]unsignedIntValue];
    const double weight=[row[@"weight"]doubleValue];
    if(rarity>=1&&rarity<=6&&weight>0){total+=weight;byRarity[rarity]+=weight;}
  }
  if(total<=0)return;
  [html appendString:@"<table><thead><tr><th>Rarity</th><th>Rate</th></tr></thead><tbody>"];
  for(int rarity=6;rarity>0;--rarity)if(byRarity[rarity]>0)
    [html appendFormat:@"<tr><td>%d★</td><td>%.6g%%</td></tr>",rarity,100*byRarity[rarity]/total];
  [html appendString:@"</tbody></table><h3>Individual rates</h3><table><tbody>"];
  NSDictionary *names=archivedCharacterNames();
  for(int rarity=6;rarity>0;--rarity)for(NSDictionary *row in pool){
    if([row[@"rarity"]intValue]!=rarity||[row[@"weight"]doubleValue]<=0)continue;
    NSNumber *master=row[idKey];
    NSString *name=row[@"name"];
    if(![name isKindOfClass:NSString.class]&&![idKey isEqual:@"equipmentId"])name=names[master.stringValue];
    if(![name isKindOfClass:NSString.class])name=[NSString stringWithFormat:@"%@ %@",fallbackName,master];
    [html appendFormat:@"<tr><td>%d★ %@%@</td><td>%.6g%%</td></tr>",rarity,escapeHTML(name),
      [featured containsObject:master]?@" <small>Featured</small>":@"",100*[row[@"weight"]doubleValue]/total];
  }
  [html appendString:@"</tbody></table>"];
}

NSString *SAOScoutDetailsHTML(NSDictionary *banner){
  if(!banner)return nil;
  NSString *name=banner[@"name"];
  NSArray *pool=banner[@"pool"];
  NSString *currency=@"Memory Diamonds",*idKey=@"characterId",*fallbackName=@"Character";
  NSArray *prices=banner[@"prices"];
  NSArray *featured=characterFeaturedItems(banner,pool);
  if(banner[@"groups"]){
    idKey=@"equipmentId";fallbackName=@"Weapon";
    NSMutableArray *weapons=[NSMutableArray array];
    for(NSDictionary *group in banner[@"groups"]){
      NSArray *rows=group[@"weapons"];
      const BOOL weighted=[group[@"withinTier"]isEqual:@"weighted"];
      double total=rows.count;
      if(weighted){
        total=0;
        for(NSDictionary *row in rows)total+=[row[@"weight"]doubleValue];
      }
      if(total<=0)continue;
      for(NSDictionary *row in rows){
        NSMutableDictionary *weapon=[row mutableCopy];
        const double tierWeight=weighted?[row[@"weight"]doubleValue]:1;
        weapon[@"tierWeight"]=@(tierWeight);
        weapon[@"weight"]=@([group[@"basisPoints"]doubleValue]*tierWeight/total);
        [weapons addObject:weapon];
      }
    }
    pool=weapons;
  }else if(banner[@"medal_id"]){
    idKey=@"id";currency=[NSString stringWithFormat:@"%@ medals",[banner[@"tier"] capitalizedString]];
    prices=@[@{@"count":@1,@"cost":banner[@"cost"]}];
    featured=SAOEventScoutFeaturedItems(banner);
  }else if(banner[@"item_id"]){
    idKey=@"id";
    currency=[banner[@"currency_name"]isKindOfClass:NSString.class]?banner[@"currency_name"]:
      [banner[@"item_id"]isEqual:@30006]?@"Assault Team Record Crystals":@"Scout tickets";
    prices=@[@{@"count":@1,@"cost":banner[@"cost"]}];
    featured=SAOEventScoutFeaturedItems(banner);
  }
  if(![name isKindOfClass:NSString.class]||!pool.count||!prices.count)return nil;
  NSMutableString *html=[NSMutableString stringWithString:
    @"<!doctype html><html><head><meta name='viewport' content='width=device-width,initial-scale=1'>"
     "<style>body{font:16px -apple-system,sans-serif;color:#202830;background:#ededed;margin:16px}"
     "h1{font-size:24px;margin:0 0 12px}h2{font-size:19px}h3{font-size:16px}"
     "table{width:100%;border-collapse:collapse;background:#fff}td,th{padding:8px;text-align:left;border-bottom:1px solid #ddd}"
     "td:last-child,th:last-child{text-align:right;white-space:nowrap}small{color:#35606b}</style></head><body>"];
  [html appendFormat:@"<h1>%@</h1>",escapeHTML(name)];
  if(NSString *closes=scoutClosingTime(banner))[html appendFormat:@"<p>Closes %@ SGT</p>",escapeHTML(closes)];
  [html appendString:@"<h2>Scout cost</h2><table><tbody>"];
  for(NSDictionary *price in prices)
    [html appendFormat:@"<tr><td>×%@</td><td>%@ %@</td></tr>",price[@"count"],price[@"cost"],escapeHTML(currency)];
  [html appendString:@"</tbody></table>"];
  if([banner[@"approximate_odds"]boolValue]||banner[@"groups"]||[banner[@"mode"]isEqual:@"step_up"])
    [html appendString:@"<p>Rates used by SAOMD-Revive for this Scout.</p>"];
  NSDictionary *step=[banner[@"stepUp"]isKindOfClass:NSDictionary.class]?banner[@"stepUp"]:nil;
  const unsigned guaranteed=[step[@"guaranteedCount"]unsignedIntValue];
  NSArray *ids=[step[@"guaranteedIds"]isKindOfClass:NSArray.class]?step[@"guaranteedIds"]:@[];
  NSSet *guaranteedIDs=[NSSet setWithArray:ids];
  NSMutableArray *guaranteedPool=[NSMutableArray array];
  for(NSDictionary *row in pool)if([guaranteedIDs containsObject:row[idKey]])[guaranteedPool addObject:row];
  NSSet *featuredIDs=[NSSet setWithArray:[featured valueForKey:@"item_id"]];
  if(banner[@"groups"]){
    const auto rotation=saomd::archivedWeaponRotation([banner[@"clientId"]unsignedIntValue]);
    if(const auto weaponStep=saomd::validatedWeaponStep(banner[@"step_up"],rotation)){
      NSMutableSet *weaponFeatures=[NSMutableSet set];
      for(std::size_t index=0;index<rotation->stepFeaturedCount;++index)[weaponFeatures addObject:@(rotation->stepFeatured[index])];
      featuredIDs=weaponFeatures;
      [html appendFormat:@"<p>Step %@</p>",banner[@"step_up"][@"step"]];
      if(weaponStep->maxR4)[html appendFormat:@"<p>Up to %u ★4 in this draw.</p>",weaponStep->maxR4];
      if(weaponStep->guaranteedCount){
        NSMutableArray *tier=[NSMutableArray array];
        for(NSDictionary *row in pool)if([row[@"rarity"]isEqual:@4]){
          auto master=[row[@"equipmentId"]unsignedIntValue];
          const auto first=weaponStep->guaranteedEquipmentIds;
          if(!weaponStep->guaranteedEquipmentCount||std::find(first,first+weaponStep->guaranteedEquipmentCount,master)!=first+weaponStep->guaranteedEquipmentCount){
            NSMutableDictionary *guaranteedWeapon=[row mutableCopy];
            guaranteedWeapon[@"weight"]=row[@"tierWeight"];
            [tier addObject:guaranteedWeapon];
          }
        }
        [html appendFormat:@"<h2>Guaranteed slots (%u)</h2><p>Applies to the final %u slot(s) of this step.</p>",weaponStep->guaranteedCount,weaponStep->guaranteedCount];
        appendRates(html,tier,featuredIDs,idKey,fallbackName);
      }
    }
  }
  [html appendString:@"<h2>Standard slots</h2>"];
  appendRates(html,pool,featuredIDs,idKey,fallbackName);
  if(guaranteed&&guaranteedPool.count){
    [html appendFormat:@"<h2>Guaranteed slots (%u)</h2><p>Applies to the final %u slot(s) of this step.</p>",guaranteed,guaranteed];
    appendRates(html,guaranteedPool,featuredIDs,idKey,fallbackName);
  }
  [html appendString:@"</body></html>"];
  return html;
}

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
static NSDictionary *catalogData(NSDictionary *c,NSDictionary *images,bool allowMissingArt){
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
    if(id featured=b[@"featuredCharacterIds"]){
      require([featured isKindOfClass:NSArray.class]&&[featured count]<=24);
      NSSet *featuredSet=[NSSet setWithArray:featured];
      require(featuredSet.count==[featured count]&&[featuredSet isSubsetOfSet:masters]);
    }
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
    if(!image&&allowMissingArt){++order;continue;}
    require([image isKindOfClass:NSString.class] && image.isAbsolutePath && image.length<=4096 &&
      [image isEqual:image.stringByStandardizingPath] && [image rangeOfString:@"://"].location==NSNotFound);
    const auto schedule=saomd::scoutDisplaySchedule(b);
    [list addObject:@{@"info":@{@"id":client,@"type":@2,@"name":b[@"name"],@"description":b[@"description"],
      // Build609's original Lottery parser reads this from info while
      // constructing each price button. It never reads preview_image_path.
      @"button_image_path":image,@"opened_at":@(schedule.opens),@"closed_at":@(schedule.closes),@"step":@(step),@"step_type":stepUp?@[@1]:@[],@"label_image":@[]},
      @"item":[b[@"savedStepUpResult"]isEqual:@YES]?@[]:characterFeaturedItems(b,pool),
      @"price_list":nativePrices}];++order;
  }
  return @{@"lottery_list":list,@"function_lock":@[]};
}
NSDictionary *SAOScoutCatalogData(NSDictionary *catalog,NSDictionary *images){
  return catalogData(catalog,images,false);
}
NSDictionary *SAOScoutCatalogAvailableData(NSDictionary *catalog,NSDictionary *images){
  return catalogData(catalog,images,true);
}
NSDictionary *SAOScoutSelectionData(NSDictionary *catalog,NSString *owner,std::uint32_t client,std::uint32_t count){
  SAOScoutCatalogAvailableData(catalog,@{}); // The quote depends on catalogue metadata, not the local poster cache.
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
