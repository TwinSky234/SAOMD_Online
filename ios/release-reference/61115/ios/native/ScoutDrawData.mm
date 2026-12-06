#include "ScoutDrawData.hpp"
#include "ScoutStableIDs.hpp"
#include "MedalScoutData.hpp"
#include <stdexcept>
static void require(bool b){if(!b)throw std::invalid_argument("Scout receipt/owned roster mismatch");}
static long long number(id n,long long low,long long high){
  require([n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&
    [n doubleValue]>=low&&[n doubleValue]<=high&&[n doubleValue]==[n longLongValue]);return [n longLongValue];
}
static bool pattern(id s,NSString *p){return [s isKindOfClass:NSString.class]&&[s rangeOfString:p options:NSRegularExpressionSearch].location!=NSNotFound;}
static NSMutableDictionary *inventory(NSDictionary *p){
  require([p isKindOfClass:NSDictionary.class]&&[p[@"scope"] isEqual:@"registered-owned-profile"]&&[p[@"complete"] isKindOfClass:NSNumber.class]&&
    CFGetTypeID((__bridge CFTypeRef)p[@"complete"])==CFBooleanGetTypeID()&&[p[@"complete"] boolValue]);
  number(p[@"version"],1,1);number(p[@"build"],555,555);number(p[@"formation_revision"],1,INT32_MAX);
  require([p[@"player"] isKindOfClass:NSDictionary.class]&&pattern(p[@"player"][@"id"],@"^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$"));
  number(p[@"player"][@"diamonds"],0,INT32_MAX);
  NSArray *rows=p[@"inventory"];require([rows isKindOfClass:NSArray.class]&&rows.count>0&&rows.count<=10000);
  NSMutableDictionary *out=[NSMutableDictionary dictionary];NSMutableSet *owned=[NSMutableSet set];
  for(id r in rows){require([r isKindOfClass:NSDictionary.class]);number(r[@"character_id"],1,INT32_MAX);number(r[@"backend_owned_id"],1,INT32_MAX);
    number(r[@"copies"],1,INT32_MAX);number(r[@"level"],1,INT32_MAX);number(r[@"rarity"],1,6);
    require(!out[r[@"character_id"]]&&![owned containsObject:r[@"backend_owned_id"]]);out[r[@"character_id"]]=r;[owned addObject:r[@"backend_owned_id"]];}
  NSArray *party=p[@"party"];require([party isKindOfClass:NSArray.class]&&party.count>0&&party.count<=3);
  NSMutableSet *slots=[NSMutableSet set],*members=[NSMutableSet set];
  for(id r in party){require([r isKindOfClass:NSDictionary.class]);number(r[@"slot"],1,3);number(r[@"character_id"],1,INT32_MAX);number(r[@"backend_owned_id"],1,INT32_MAX);NSDictionary *own=out[r[@"character_id"]];
    require(own&&[own[@"backend_owned_id"] isEqual:r[@"backend_owned_id"]]&&![slots containsObject:r[@"slot"]]&&![members containsObject:r[@"character_id"]]);
    [slots addObject:r[@"slot"]];[members addObject:r[@"character_id"]];}
  require([slots containsObject:@1]);
  id favorite=p[@"favorite_character_id"];require(favorite&&([favorite isEqual:NSNull.null]||out[favorite]!=nil));return out;
}
static NSDictionary *nativeIDs(NSArray *rows,NSDictionary *owned){
  require([rows isKindOfClass:NSArray.class]&&rows.count==owned.count);NSMutableDictionary *out=[NSMutableDictionary dictionary];NSMutableSet *ids=[NSMutableSet set];
  for(id r in rows){require([r isKindOfClass:NSDictionary.class]);number(r[@"native_user_id"],1,INT32_MAX);number(r[@"character_id"],1,INT32_MAX);
    NSDictionary *own=owned[r[@"character_id"]];require(own&&[own[@"backend_owned_id"] isEqual:r[@"backend_owned_id"]]&&
      !out[r[@"character_id"]]&&![ids containsObject:r[@"native_user_id"]]);out[r[@"character_id"]]=r[@"native_user_id"];[ids addObject:r[@"native_user_id"]];}
  return out;
}
NSArray *SAOScoutNativeMapping(NSArray *before,NSDictionary *profile){
  NSDictionary *owned=inventory(profile);
  require([before isKindOfClass:NSArray.class]&&before.count<=10000);
  std::vector<saomd::ScoutNativeID> previous;std::vector<saomd::ScoutOwnedID> refreshed;
  for(id row in before){require([row isKindOfClass:NSDictionary.class]&&[row count]==3);
    previous.push_back({static_cast<std::uint32_t>(number(row[@"character_id"],1,INT32_MAX)),
      static_cast<std::uint32_t>(number(row[@"backend_owned_id"],1,INT32_MAX)),
      static_cast<std::uint32_t>(number(row[@"native_user_id"],1,INT32_MAX))});}
  for(NSNumber *master in owned)refreshed.push_back({master.unsignedIntValue,[owned[master][@"backend_owned_id"] unsignedIntValue]});
  NSMutableArray *result=[NSMutableArray array];
  for(auto row:saomd::scoutStableIDs(previous,std::move(refreshed)))
    [result addObject:@{@"character_id":@(row.master),@"backend_owned_id":@(row.backend),@"native_user_id":@(row.native)}];
  return result;
}
bool SAOScoutStepUpReceipt(NSDictionary *r,NSDictionary *s){
  id step=r[@"step_up"];
  if(![step isKindOfClass:NSDictionary.class]||[step count]!=4||
     ![step[@"request"]isEqual:NSNull.null]||
     ![r[@"scheduled_source_banner_id"]isEqual:@"personal-stepup-archive-21181-v3"]||
     ![r[@"scheduled_source_target_id"]isEqual:@21181]||![s[@"count"]isEqual:@11])return false;
  try{
    auto sequence=number(step[@"sequence"],1,100000);
    number(s[@"client_id"],1600000000+sequence,1600000000+sequence);
    number(step[@"revision"],1,INT32_MAX);
    auto index=sequence<6?sequence:6;
    number(step[@"step"],index,index);
    return index!=5||([r[@"results"]isKindOfClass:NSArray.class]&&
      [@[@16005,@26006]containsObject:[r[@"results"]lastObject][@"character_id"]]);
  }catch(...){return false;}
}
bool SAOScoutPendingStepUp(NSDictionary *transaction){
  return ([@[@"RECEIPT",@"HYDRATED"]containsObject:transaction[@"phase"]])&&
    SAOScoutStepUpReceipt(transaction[@"receipt"],transaction[@"selection"]);
}
NSDictionary *SAOScoutDrawData(NSDictionary *r,NSDictionary *s,NSDictionary *before,NSDictionary *after,NSArray *nativeBefore,NSArray *nativeAfter){
  require([r isKindOfClass:NSDictionary.class]&&[s isKindOfClass:NSDictionary.class]);
  const bool medal=s[@"medal"]!=nil;
  require(pattern(r[@"draw_id"],@"^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$"));
  if(medal)require(SAOMedalReceipt(r,s));
  else{
   require([r[@"banner_id"]isEqual:@"personal-client555"]&&pattern(s[@"catalog_digest"],@"^[a-f0-9]{64}$")&&
    [s[@"catalog_digest"]isEqual:r[@"expected_catalog_digest"]]);
   number(r[@"balance"],0,INT32_MAX);
  }
  long long count=number(s[@"count"],1,11);require(count==1||count==11);number(s[@"client_id"],1,INT32_MAX);
  number(s[@"cost"],1,INT32_MAX);number(r[@"cost"],1,INT32_MAX);require([r[@"cost"] isEqual:s[@"cost"]]);
  NSArray *pool=s[@"pool"];require([pool isKindOfClass:NSArray.class]&&pool.count>0&&pool.count<=4096);
  NSMutableDictionary *rarities=[NSMutableDictionary dictionary];
  for(id entry in pool){require([entry isKindOfClass:NSDictionary.class]);number(entry[@"characterId"],1,INT32_MAX);number(entry[@"rarity"],1,6);
    require(!rarities[entry[@"characterId"]]);rarities[entry[@"characterId"]]=entry[@"rarity"];}
  NSDictionary *old=inventory(before),*now=inventory(after),*oldIDs=nativeIDs(nativeBefore,old),*nowIDs=nativeIDs(nativeAfter,now);
  if(medal)require(count==1&&[before[@"player"][@"diamonds"]isEqual:r[@"diamonds"]]&&
    [after[@"player"][@"diamonds"]isEqual:r[@"diamonds"]]);
  else require([before[@"player"][@"diamonds"] longLongValue]-[s[@"cost"] longLongValue]==[r[@"balance"] longLongValue]);
  require([before[@"player"][@"id"] isEqual:after[@"player"][@"id"]]&&[s[@"owner"] isEqual:after[@"player"][@"id"]]);
  // Refreshes may change the wallet. They must not replace formation/members.
  require([before[@"formation_revision"] isEqual:after[@"formation_revision"]]&&[before[@"party"] isEqual:after[@"party"]]&&
    [before[@"favorite_character_id"] isEqual:after[@"favorite_character_id"]]);
  for(NSNumber *master in old)require(now[master]&&[old[master][@"backend_owned_id"] isEqual:now[master][@"backend_owned_id"]]&&
    [old[master][@"level"] isEqual:now[master][@"level"]]&&[oldIDs[master] isEqual:nowIDs[master]]);
  NSArray *results=medal?@[r[@"result"]]:r[@"results"];require([results isKindOfClass:NSArray.class]&&results.count==count);
  NSMutableDictionary *copies=[NSMutableDictionary dictionary];for(NSNumber *master in old)copies[master]=old[master][@"copies"];
  NSMutableArray *items=[NSMutableArray array];
  for(id result in results){require([result isKindOfClass:NSDictionary.class]);NSNumber *master=result[@"character_id"];number(master,1,INT32_MAX);
    number(result[@"rarity"],1,6);NSDictionary *own=now[master];require(own&&[rarities[master] isEqual:result[@"rarity"]]&&[own[@"rarity"] isEqual:result[@"rarity"]]);
    long long previous=[copies[master] longLongValue];number(result[@"copies"],previous+1,previous+1);
    require([result[@"is_new"] isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)result[@"is_new"])==CFBooleanGetTypeID()&&[result[@"is_new"] boolValue]==(previous==0));
    long long replace=number(result[@"replace_item_id"],0,INT32_MAX),amount=number(result[@"replace_item_amount"],0,INT32_MAX);
    require((replace==0)==(amount==0)&&(!previous?replace==0:true));
    if(!old[master])number(own[@"level"],1,1);
    copies[master]=result[@"copies"];
    [items addObject:@{@"master_data_id":master,@"master_character_id":master,@"user_data_id":nowIDs[master],@"id":nowIDs[master],
      @"character_replace_item_id":@(replace),@"replace_item_amount":@(amount),@"item_type":@(medal?5:1),@"amount":@1,@"total":result[@"copies"],
      @"animation_rarity":result[@"rarity"],@"level":own[@"level"],@"is_new":result[@"is_new"],@"is_evolution":@NO}];
  }
  require(copies.count==now.count);for(NSNumber *master in now)require([copies[master] isEqual:now[master][@"copies"]]);
  // Only original LotteryResult fields; never any profile/formation payload.
  return @{@"data":@{@"items":items,@"remain_resource":medal?SAOItemScoutAfterBalance(r,s):after[@"player"][@"diamonds"]}};
}
NSDictionary *SAOTutorialScoutDrawData(NSDictionary *r,NSDictionary *before,NSDictionary *after,NSArray *nativeBefore,NSArray *nativeAfter){
  require([r isKindOfClass:NSDictionary.class]&&[r[@"scope"]isEqual:@"reconstructed-free-tutorial-scout"]&&
    [r[@"revision"]isEqual:@"approximate-seven-v1"]);
  number(r[@"version"],1,1);number(r[@"build"],555,555);number(r[@"cost"],0,0);
  require(pattern(r[@"player_id"],@"^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$")&&
    pattern(r[@"claim_id"],@"^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$"));
  require([r[@"replayed"]isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)r[@"replayed"])==CFBooleanGetTypeID());
  NSNumber *master=r[@"master_id"];number(master,1,INT32_MAX);
  require([@[@35001,@65001,@25001,@25002,@85001,@145001,@105003]containsObject:master]);
  number(r[@"diamonds"],0,INT32_MAX);number(r[@"backend_owned_id"],1,INT32_MAX);
  number(r[@"starter_backend_id"],1,INT32_MAX);number(r[@"starter_level"],1,INT32_MAX);
  NSDictionary *old=inventory(before),*now=inventory(after),*oldIDs=nativeIDs(nativeBefore,old),*nowIDs=nativeIDs(nativeAfter,now);
  require(old.count==1&&old[@11001]&&now.count==2&&now[@11001]&&now[master]);
  require([r[@"player_id"]isEqual:before[@"player"][@"id"]]&&[r[@"player_id"]isEqual:after[@"player"][@"id"]]&&
    [before[@"player"][@"diamonds"]isEqual:r[@"diamonds"]]);
  require([before[@"formation_revision"]isEqual:after[@"formation_revision"]]&&[before[@"party"]isEqual:after[@"party"]]&&
    [before[@"favorite_character_id"]isEqual:after[@"favorite_character_id"]]);
  NSDictionary *starter=old[@11001],*kept=now[@11001],*reward=now[master];
  number(starter[@"rarity"],1,1);number(starter[@"copies"],1,1);
  require([starter[@"backend_owned_id"]isEqual:r[@"starter_backend_id"]]&&[starter[@"level"]isEqual:r[@"starter_level"]]);
  for(NSString *key in @[@"backend_owned_id",@"character_id",@"level",@"copies",@"rarity"])
    require([starter[key]isEqual:kept[key]]);
  require([oldIDs[@11001]isEqual:nowIDs[@11001]]&&[reward[@"backend_owned_id"]isEqual:r[@"backend_owned_id"]]);
  number(reward[@"rarity"],5,5);number(reward[@"copies"],1,1);number(reward[@"level"],1,1);
  // The refreshed wallet is authoritative, including an unrelated top-up. The
  // receipt proves this claim had zero cost; no balance is set from a constant.
  return @{@"data":@{@"items":@[@{@"master_data_id":master,@"master_character_id":master,
    @"user_data_id":nowIDs[master],@"id":nowIDs[master],@"character_replace_item_id":@0,@"replace_item_amount":@0,
    @"item_type":@1,@"amount":@1,@"total":@1,@"animation_rarity":@5,@"level":@1,@"is_new":@YES,@"is_evolution":@NO}],
    @"remain_resource":after[@"player"][@"diamonds"]}};
}
