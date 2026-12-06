#include "WeaponScoutCatalog.hpp"
#include "ArchivedWeaponCatalog.hpp"
#include "ScoutDisplaySchedule.hpp"
#include "WeaponStepQuote.hpp"
#include <algorithm>
#include <set>
#include <stdexcept>
namespace {
void require(bool value){if(!value)throw std::invalid_argument("Archived weapon catalogue rejected");}
long long number(id n,long long low,long long high){
 require([n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&
  [n doubleValue]>=low&&[n doubleValue]<=high&&[n doubleValue]==[n longLongValue]);return [n longLongValue];
}
unsigned validate(NSDictionary *c,NSString *owner){
 require([c isKindOfClass:NSDictionary.class]&&[owner isKindOfClass:NSString.class]&&
  [owner rangeOfString:@"^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$" options:NSRegularExpressionSearch].location!=NSNotFound);
 const auto clientId=(unsigned)number(c[@"clientId"],555101,1999999);
 const auto rotation=saomd::archivedWeaponRotation(clientId);
 require(rotation||clientId==555101);
 const auto r4Count=rotation?rotation->featuredCount:13;
 const auto step=saomd::validatedWeaponStep(c[@"step_up"],rotation);
 const auto r4Rate=step?step->r4BasisPoints:rotation?rotation->r4BasisPoints:400;
 require((rotation&&rotation->stepCount)?step!=nullptr:c[@"step_up"]==nil);
 if(step){
  const auto schedule=saomd::scoutDisplaySchedule(c);
  require(schedule.scheduled&&[c[@"step_up"][@"window_start"]intValue]==schedule.opens);
 }
 require([c[@"scope"]isEqual:@"registered-weapon-scout-catalog"]&&[c[@"owner"]isEqual:owner]&&
  [c[@"catalogDigest"]isEqual:[NSString stringWithUTF8String:rotation?rotation->digest:saomd::ArchivedWeaponCatalogueDigest]]&&
  [c[@"ruleStatus"]isEqual:@"archived-reconstruction-not-verified-official-server"]);
 number(c[@"version"],1,1);number(c[@"build"],555,555);
 id enabled=c[@"drawsEnabled"];require([enabled isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)enabled)==CFBooleanGetTypeID());
 unsigned maximum=(unsigned)number(c[@"maxCount"],0,11);require([enabled boolValue]?(maximum==1||maximum==11):maximum==0);
 NSArray *prices=step?@[@{@"count":@11,@"cost":@(step->cost)}]:@[@{@"count":@1,@"cost":@15},@{@"count":@11,@"cost":@150}];
 require((!step||maximum==11)&&[c[@"prices"]isEqual:prices]&&
  [c[@"art"]isEqual:(rotation?@{@"kind":@"scheduled-original",@"key":[NSString stringWithUTF8String:step?step->artwork:rotation->artwork]}:
                          @{@"kind":@"bundled-default",@"key":@"dream_stage_default.jpg"})]);
 NSArray *groups=c[@"groups"];require([groups isKindOfClass:NSArray.class]&&groups.count==3);std::set<unsigned> masters;
 for(unsigned i=0;i<3;++i){NSDictionary *group=groups[i];require([group isKindOfClass:NSDictionary.class]);
  number(group[@"rarity"],i+2,i+2);
  const auto rate=i==0?7500-r4Rate:(i==1?2500:r4Rate);
  number(group[@"basisPoints"],rate,rate);
  const bool weighted=i==2&&rotation&&rotation->r4Weights;
  require([group[@"withinTier"]isEqual:(weighted?@"weighted":@"uniform")]&&
   [group[@"weapons"]isKindOfClass:NSArray.class]&&[group[@"weapons"]count]==(i==0?24:(i==1?26:r4Count)));
  for(NSDictionary *row in group[@"weapons"]){require([row isKindOfClass:NSDictionary.class]);unsigned master=(unsigned)number(row[@"equipmentId"],1,INT32_MAX);
   number(row[@"rarity"],i+2,i+2);bool known=saomd::archivedWeaponMatches(master,i+2,rotation);
   require(known&&masters.insert(master).second);
   if(weighted){
    const auto begin=rotation->featured;
    const auto end=begin+r4Count;
    const auto pinned=std::find_if(begin,end,[master](const auto &entry){return entry.master==master;});
    require(pinned!=end);
    const auto weight=rotation->r4Weights[pinned-begin];
    number(row[@"weight"],weight,weight);
   }
  }
 }
 require(masters.size()==50+r4Count);return maximum;
}
}
NSArray *SAOWeaponScoutRotations(NSDictionary *base,NSString *owner){
 id candidates=base[@"rotations"];
 if(!candidates)candidates=base[@"rotation"]?@[base[@"rotation"]]:@[];
 if(![candidates isKindOfClass:NSArray.class]||[candidates count]>saomd::ArchivedWeaponRotationCount)return @[];
 NSMutableArray *valid=[NSMutableArray array];NSMutableSet *ids=[NSMutableSet set];
 for(id row in candidates){
  if(![row isKindOfClass:NSDictionary.class])continue;
  try{
   unsigned clientId=(unsigned)number(row[@"clientId"],1555101,1999999);
   if(saomd::archivedWeaponRotation(clientId)&&validate(row,owner)>0&&![ids containsObject:@(clientId)]){
    [ids addObject:@(clientId)];[valid addObject:row];
   }
  }catch(...){}
 }
 return valid;
}
bool SAOWeaponScoutCatalogReady(NSDictionary *c,NSString *owner,unsigned count){
 return (count==11||(count==1&&!c[@"step_up"]))&&count<=validate(c,owner);
}
bool SAOEquipmentTutorialCatalogReady(NSDictionary *c,NSString *owner){
 validate(c,owner);NSDictionary *t=c[@"tutorial"];
 require([t isKindOfClass:NSDictionary.class]&&[t[@"version"]isEqual:@1]&&[t[@"mode"]isEqual:@"tutorial-equipment-v1"]&&
  [t[@"clientId"]isEqual:@555105]&&[t[@"type"]isEqual:@5]&&[t[@"cost"]isEqual:@0]&&[t[@"ruleStatus"]isEqual:c[@"ruleStatus"]]);
 for(NSString *key in @[@"eligible",@"claimed"])require([t[key]isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)t[key])==CFBooleanGetTypeID());
 return [t[@"eligible"]boolValue]; // A saved free result may still need its original UI.
}
NSDictionary *SAOEquipmentTutorialCatalogData(NSDictionary *c,NSString *owner,NSString *path){
 if(!SAOEquipmentTutorialCatalogReady(c,owner))return nil;
 // iOS may supply the bundle path under /private/var. Foundation can
 // standardize that to /var when both paths point to the same file.
 if(![path isKindOfClass:NSString.class]||!path.isAbsolutePath||
    [path.pathComponents containsObject:@".."]||
    ![path hasSuffix:[@"/en/" stringByAppendingString:SAOEquipmentTutorialPoster]])
  throw std::invalid_argument("Invalid equipment tutorial poster path");
 path=path.stringByStandardizingPath;
 return @{@"info":@{@"id":@555105,@"type":@5,@"name":@"Free Equipment Tutorial Scout",
  @"description":@"One free weapon. Archived pool reconstruction; original server pool unavailable.",@"button_image_path":path,
  @"opened_at":@0,@"closed_at":@2147483647,@"step":@0,@"step_type":@[],@"label_image":@[]},@"item":@[],
  @"price_list":@[@{@"consume_type":@1,@"consume_master_item_id":@0,@"remain_limit_count":@1,@"count_type":@1,@"price":@0,@"bonus_item_id":@0}]};
}
NSDictionary *SAOWeaponScoutCatalogData(NSDictionary *c,NSString *owner,NSDictionary *images){
 unsigned maximum=validate(c,owner);if(!maximum)return nil;
 const auto rotation=saomd::archivedWeaponRotation([c[@"clientId"]unsignedIntValue]);
 const auto step=saomd::validatedWeaponStep(c[@"step_up"],rotation);
 NSString *artKey=rotation?c[@"art"][@"key"]:@"10011_weapon_top_s.png";
 require([images isKindOfClass:NSDictionary.class]);NSString *path=images[artKey];
 require([path isKindOfClass:NSString.class]&&path.isAbsolutePath&&path.length<=4096&&
         [path rangeOfString:@"://"].location==NSNotFound);
 path=path.stringByStandardizingPath;
 NSMutableArray *prices=[NSMutableArray array];
 for(NSDictionary *price in c[@"prices"])if([price[@"count"]unsignedIntValue]<=maximum)
  [prices addObject:@{@"consume_type":@1,@"consume_master_item_id":@0,@"remain_limit_count":@0,
    @"count_type":@([price[@"count"]isEqual:@1]?1:2),@"price":price[@"cost"],@"bonus_item_id":@0}];
 const auto schedule=saomd::scoutDisplaySchedule(c);
 const auto featuredRate=rotation?rotation->r4BasisPoints:400;
 NSString *description=[NSString stringWithFormat:@"Reconstructed rates: 2-star %u%%, 3-star 25%%, 4-star %u%%. No guaranteed rarity.",
     (7500-featuredRate)/100,featuredRate/100];
 if(step)description=[NSString stringWithFormat:@"Step %@ · %@ Memory Diamonds · %@ Reopen Scout after drawing to see the next step.",
   c[@"step_up"][@"step"],c[@"step_up"][@"cost"],step->guaranteedCount?
   [NSString stringWithFormat:@"%u guaranteed ★4.",step->guaranteedCount]:@"No guaranteed rarity."];
 return @{@"info":@{@"id":c[@"clientId"],@"type":@1,@"name":rotation?[NSString stringWithUTF8String:rotation->title]:@"Start Dash Weapons",
  @"description":description,
  @"button_image_path":path,@"opened_at":@(schedule.opens),@"closed_at":@(schedule.closes),@"step":step?c[@"step_up"][@"step"]:@0,
  @"step_type":step?@[@1]:@[],@"label_image":@[]},@"item":@[],@"price_list":prices};
}
