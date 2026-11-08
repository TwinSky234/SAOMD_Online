#include "WeaponScoutCatalog.hpp"
#include "ArchivedWeaponCatalog.hpp"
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
 const bool wind=[c[@"clientId"]isEqual:@(saomd::WindWeaponClientId)];
 require([c[@"scope"]isEqual:@"registered-weapon-scout-catalog"]&&[c[@"owner"]isEqual:owner]&&
  [c[@"catalogDigest"]isEqual:[NSString stringWithUTF8String:wind?saomd::WindWeaponCatalogueDigest:saomd::ArchivedWeaponCatalogueDigest]]&&
  [c[@"ruleStatus"]isEqual:@"archived-reconstruction-not-verified-official-server"]);
 number(c[@"version"],1,1);number(c[@"build"],555,555);number(c[@"clientId"],wind?saomd::WindWeaponClientId:555101,wind?saomd::WindWeaponClientId:555101);
 id enabled=c[@"drawsEnabled"];require([enabled isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)enabled)==CFBooleanGetTypeID());
 unsigned maximum=(unsigned)number(c[@"maxCount"],0,11);require([enabled boolValue]?(maximum==1||maximum==11):maximum==0);
 require([c[@"prices"]isEqual:@[@{@"count":@1,@"cost":@15},@{@"count":@11,@"cost":@150}]]&&
  [c[@"art"]isEqual:(wind?@{@"kind":@"scheduled-original",@"key":[NSString stringWithUTF8String:saomd::WindWeaponArtwork]}:
                          @{@"kind":@"bundled-default",@"key":@"dream_stage_default.jpg"})]);
 for(unsigned i=0;i<2;++i){NSDictionary *price=c[@"prices"][i];number(price[@"count"],i?11:1,i?11:1);number(price[@"cost"],i?150:15,i?150:15);}
 NSArray *groups=c[@"groups"];require([groups isKindOfClass:NSArray.class]&&groups.count==3);std::set<unsigned> masters;
 for(unsigned i=0;i<3;++i){NSDictionary *group=groups[i];require([group isKindOfClass:NSDictionary.class]);
  number(group[@"rarity"],i+2,i+2);number(group[@"basisPoints"],i==0?7100:(i==1?2500:400),i==0?7100:(i==1?2500:400));
  require([group[@"withinTier"]isEqual:@"uniform"]&&[group[@"weapons"]isKindOfClass:NSArray.class]&&[group[@"weapons"]count]==(i==0?24:(i==1?26:(wind?5:13))));
  for(NSDictionary *row in group[@"weapons"]){require([row isKindOfClass:NSDictionary.class]);unsigned master=(unsigned)number(row[@"equipmentId"],1,INT32_MAX);
   number(row[@"rarity"],i+2,i+2);bool known=saomd::archivedWeaponMatches(master,i+2,wind);
   require(known&&masters.insert(master).second);
  }
 }
 require(masters.size()==(wind?55:63));return maximum;
}
}
bool SAOWeaponScoutIsWind(NSDictionary *c,NSString *owner){
 try{return [c[@"clientId"]isEqual:@(saomd::WindWeaponClientId)]&&validate(c,owner)>0;}catch(...){return false;}
}
bool SAOWeaponScoutCatalogReady(NSDictionary *c,NSString *owner,unsigned count){return (count==1||count==11)&&count<=validate(c,owner);}
bool SAOEquipmentTutorialCatalogReady(NSDictionary *c,NSString *owner){
 validate(c,owner);NSDictionary *t=c[@"tutorial"];
 require([t isKindOfClass:NSDictionary.class]&&[t[@"version"]isEqual:@1]&&[t[@"mode"]isEqual:@"tutorial-equipment-v1"]&&
  [t[@"clientId"]isEqual:@555105]&&[t[@"type"]isEqual:@5]&&[t[@"cost"]isEqual:@0]&&[t[@"ruleStatus"]isEqual:c[@"ruleStatus"]]);
 for(NSString *key in @[@"eligible",@"claimed"])require([t[key]isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)t[key])==CFBooleanGetTypeID());
 return [t[@"eligible"]boolValue]; // A saved free result may still need its original UI.
}
NSDictionary *SAOEquipmentTutorialCatalogData(NSDictionary *c,NSString *owner,NSDictionary *images){
 if(!SAOEquipmentTutorialCatalogReady(c,owner))return nil;
 NSString *path=images[@"dream_stage_default.jpg"];
 require([path isKindOfClass:NSString.class]&&path.isAbsolutePath&&[path isEqual:path.stringByStandardizingPath]);
 return @{@"info":@{@"id":@555105,@"type":@5,@"name":@"Free Equipment Tutorial Scout",
  @"description":@"One free weapon. Archived pool reconstruction; original server pool unavailable.",@"button_image_path":path,
  @"opened_at":@0,@"closed_at":@2147483647,@"step":@0,@"step_type":@[],@"label_image":@[]},@"item":@[],
  @"price_list":@[@{@"consume_type":@1,@"consume_master_item_id":@0,@"remain_limit_count":@1,@"count_type":@1,@"price":@0,@"bonus_item_id":@0}]};
}
NSDictionary *SAOWeaponScoutCatalogData(NSDictionary *c,NSString *owner,NSDictionary *images){
 unsigned maximum=validate(c,owner);if(!maximum)return nil;
 bool wind=[c[@"clientId"]isEqual:@(saomd::WindWeaponClientId)];
 NSString *artKey=wind?c[@"art"][@"key"]:@"10011_weapon_top_s.png";
 require([images isKindOfClass:NSDictionary.class]);NSString *path=images[artKey];
 require([path isKindOfClass:NSString.class]&&path.isAbsolutePath&&path.length<=4096&&[path isEqual:path.stringByStandardizingPath]&&[path rangeOfString:@"://"].location==NSNotFound);
 NSMutableArray *prices=[NSMutableArray array];
 for(unsigned count:{1u,11u})if(count<=maximum)[prices addObject:@{@"consume_type":@1,@"consume_master_item_id":@0,@"remain_limit_count":@0,
  @"count_type":@(count==1?1:2),@"price":@(count==1?15:150),@"bonus_item_id":@0}];
 return @{@"info":@{@"id":c[@"clientId"],@"type":@1,@"name":wind?@"Refreshing Wind Bonds Weapons":@"Start Dash Weapons",
  @"description":@"Archive reconstruction: 2-star 71%, 3-star 25%, 4-star 4%. No guaranteed rarity.",
  @"button_image_path":path,@"opened_at":@0,@"closed_at":@2147483647,@"step":@0,@"step_type":@[],@"label_image":@[]},@"item":@[],@"price_list":prices};
}
