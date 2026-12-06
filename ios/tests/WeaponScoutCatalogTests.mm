#include "../native/WeaponScoutCatalog.hpp"
#include "../native/ArchivedWeaponCatalog.hpp"
#include "../native/ScoutDisplaySchedule.hpp"
#include <cassert>
#include <cstdio>
static NSMutableDictionary *clone(NSDictionary *d){return [NSJSONSerialization JSONObjectWithData:[NSJSONSerialization dataWithJSONObject:d options:0 error:nil]options:NSJSONReadingMutableContainers error:nil];}
int main(){@autoreleasepool{
 NSDictionary *archive=[NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:@"ios/data/archived-weapon-pool-v1.json"]options:0 error:nil];assert(archive);
 NSString *owner=@"11111111-1111-4111-8111-111111111111";
 NSDictionary *images=@{@"dream_stage_default.jpg":@"/private/verified/default.jpg",
  @"10011_weapon_top_s.png":@"/private/verified/start-dash.png"};
 NSMutableDictionary *c=[@{@"scope":@"registered-weapon-scout-catalog",@"owner":owner,@"version":@1,@"build":@555,@"clientId":@555101,
  @"catalogDigest":[NSString stringWithUTF8String:saomd::ArchivedWeaponCatalogueDigest],@"ruleStatus":@"archived-reconstruction-not-verified-official-server",
  @"drawsEnabled":@NO,@"maxCount":@0,@"prices":@[@{@"count":@1,@"cost":@15},@{@"count":@11,@"cost":@150}],
  @"art":@{@"kind":@"bundled-default",@"key":@"dream_stage_default.jpg"},@"groups":archive[@"groups"]}mutableCopy];
 assert(!SAOWeaponScoutCatalogData(c,owner,images)&&!SAOWeaponScoutCatalogReady(c,owner,1));
 c[@"tutorial"]=@{@"version":@1,@"mode":@"tutorial-equipment-v1",@"clientId":@555105,@"type":@5,@"cost":@0,@"eligible":@YES,@"claimed":@NO,@"ruleStatus":c[@"ruleStatus"]};
 assert(SAOEquipmentTutorialCatalogReady(c,owner));
 NSString *poster=[@"/private/verified/en/" stringByAppendingString:SAOEquipmentTutorialPoster];
 auto freeEntry=SAOEquipmentTutorialCatalogData(c,owner,poster);
 assert([freeEntry[@"info"][@"button_image_path"]isEqual:poster.stringByStandardizingPath]);
 NSString *unstandardized=[@"/private/verified/./en/" stringByAppendingString:SAOEquipmentTutorialPoster];
 assert([SAOEquipmentTutorialCatalogData(c,owner,unstandardized)[@"info"][@"button_image_path"]
  isEqual:unstandardized.stringByStandardizingPath]);
 bool rejectedIdolArt=false;
 try{SAOEquipmentTutorialCatalogData(c,owner,images[@"dream_stage_default.jpg"]);}
 catch(...){rejectedIdolArt=true;}
 assert(rejectedIdolArt);
 assert([freeEntry[@"info"][@"type"]isEqual:@5]&&[freeEntry[@"info"][@"id"]isEqual:@555105]);
 assert([freeEntry[@"price_list"]count]==1&&[freeEntry[@"price_list"][0][@"price"]isEqual:@0]);
 for(NSDictionary *change in @[@{@"eligible":@1},@{@"type":@1},@{@"cost":@15},@{@"mode":@"paid"}]){
  auto bad=clone(c);[bad[@"tutorial"]addEntriesFromDictionary:change];bool rejected=false;
  try{SAOEquipmentTutorialCatalogReady(bad,owner);}catch(...){rejected=true;}assert(rejected);
 }
 c[@"drawsEnabled"]=@YES;c[@"maxCount"]=@1;
 auto entry=SAOWeaponScoutCatalogData(c,owner,images);
 assert([entry[@"info"][@"type"]isEqual:@1]&&[entry[@"info"][@"id"]isEqual:@555101]);
 assert([entry[@"info"][@"button_image_path"]isEqual:images[@"10011_weapon_top_s.png"]]);
 assert([entry[@"info"][@"opened_at"]isEqual:@0]&&[entry[@"info"][@"closed_at"]isEqual:@2147483647]);
 assert([entry[@"price_list"]count]==1&&[entry[@"price_list"][0][@"price"]isEqual:@15]);
 assert(SAOWeaponScoutCatalogReady(c,owner,1)&&!SAOWeaponScoutCatalogReady(c,owner,11));
 c[@"maxCount"]=@11;entry=SAOWeaponScoutCatalogData(c,owner,images);
 assert([entry[@"price_list"]count]==2&&[entry[@"price_list"][1][@"price"]isEqual:@150]&&SAOWeaponScoutCatalogReady(c,owner,11));
 for(NSDictionary *change in @[@{@"owner":@"foreign"},@{@"clientId":@555001},@{@"build":@609},@{@"maxCount":@YES},@{@"drawsEnabled":@1},
   @{@"catalogDigest":@"invalid"},@{@"ruleStatus":@"verified"},@{@"prices":@[@{@"count":@1,@"cost":@0},@{@"count":@11,@"cost":@150}]}]){
  auto bad=clone(c);[bad addEntriesFromDictionary:change];bool rejected=false;try{SAOWeaponScoutCatalogData(bad,owner,images);}catch(...){rejected=true;}assert(rejected);
 }
 for(unsigned i=0;i<3;++i){auto bad=clone(c);bad[@"groups"][i][@"basisPoints"]=@10000;bool rejected=false;try{SAOWeaponScoutCatalogData(bad,owner,images);}catch(...){rejected=true;}assert(rejected);}
 auto bad=clone(c);bad[@"groups"][0][@"weapons"][0][@"equipmentId"]=@42;
 bool rejected=false;try{SAOWeaponScoutCatalogData(bad,owner,images);}catch(...){rejected=true;}assert(rejected);
 rejected=false;try{SAOWeaponScoutCatalogData(c,owner,@{@"10011_weapon_top_s.png":@"https://invalid.test/banner.jpg"});}catch(...){rejected=true;}assert(rejected);
 rejected=false;try{SAOWeaponScoutCatalogData(c,owner,@{@"dream_stage_default.jpg":images[@"dream_stage_default.jpg"]});}catch(...){rejected=true;}assert(rejected);
 NSDictionary *promo=@{@"starts_at":@1795060800,@"ends_at":@1795147200};
 auto scheduled=saomd::scoutDisplaySchedule(@{@"clientId":@1555101,@"groups":@[],@"townPromo":promo});
 assert(scheduled.scheduled&&scheduled.opens==1795060800&&scheduled.closes==1795147200);
 scheduled=saomd::scoutDisplaySchedule(@{@"clientId":@1555101,@"groups":@[],@"townPromo":promo,
   @"startsAt":@1795147200,@"endsAt":@1795233600});
 assert(scheduled.scheduled&&scheduled.opens==1795147200&&scheduled.closes==1795233600);
 assert(!saomd::scoutDisplaySchedule(@{@"clientId":@1555101,@"groups":@[],@"startsAt":@1795147200,
   @"endsAt":@1795060800}).scheduled);
 puts("PASS: weapon menu exposes only enabled same-owner signed archive entries, correct 15/150 prices and 1/11 limits; altered pools, rates, identities and remote artwork are rejected.");
}return 0;}
