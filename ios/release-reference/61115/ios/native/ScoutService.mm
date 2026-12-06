#import "../backend/SAOBackendClient.h"
#include "ScoutCatalog.hpp"
#include "ScoutDisplaySchedule.hpp"
#include "ScoutDrawData.hpp"
#include "WeaponScoutCatalog.hpp"
#include "ScoutListDelivery.hpp"
#include "NativeJSON.hpp"
#include "MenuRequestContext.hpp"
#include "NativeAppDefaults.hpp"
#import "../backend/SAOScoutArt.h"
#include "TutorialScoutScreens.hpp"
#include "ExternalAssetRuntime.h"
#include "ScoutArtworkPlan.hpp"
#include "MedalScoutData.hpp"
#include "DownloadScreenService.hpp"
#include "PublicNoticePage.h"
#include <memory>
static NSString *scoutPhase=@"not-requested";
static unsigned scoutLists=0,scoutMissingArt=0,scoutFailures=0;
static unsigned weaponRows=0,weaponRejected=0,weaponCatalogueErrors=0;
extern "C" void sao_record_bridge_diagnostics(void);
static NSDictionary *scoutDetails;
static BOOL(^scoutDetailsCurrent)(void);
static bool ordinaryScoutCatalogReady=false;
static NSDictionary *recordCrystalQuotes;
static unsigned recordCrystalCharacterRows=0,recordCrystalWeaponRows=0;
static unsigned selectableCharacterRows=0,selectableWeaponRows=0;
static unsigned scoutDetailOpens=0;
static uint64_t scoutListGeneration=0;
NSDictionary *SAOShownWeaponStepQuote(NSString *owner,std::uint32_t clientID){
 if(!NSThread.isMainThread||!scoutDetailsCurrent||!scoutDetailsCurrent())return nil;
 NSDictionary *banner=scoutDetails[@(clientID)];
 return [banner[@"owner"]isEqual:owner]?banner[@"step_up"]:nil;
}
extern "C" BOOL sao_open_scout_details(std::uint32_t id){
 if(!NSThread.isMainThread||!scoutDetailsCurrent||!scoutDetailsCurrent())return NO;
 if(!sao_present_scout_details_page(SAOScoutDetailsHTML(scoutDetails[@(id)])))return NO;
 ++scoutDetailOpens;
 return YES;
}
extern "C" BOOL sao_ordinary_scout_catalog_ready(){
 return NSThread.isMainThread&&ordinaryScoutCatalogReady&&scoutDetailsCurrent&&scoutDetailsCurrent();
}
NSDictionary *SAOShownRecordCrystalQuote(NSString *owner,std::uint32_t banner){
 if(!NSThread.isMainThread||!scoutDetailsCurrent||!scoutDetailsCurrent())return nil;
 NSDictionary *quote=recordCrystalQuotes[@(banner)];
 return [quote[@"owner"]isEqual:owner]?quote:nil;
}
extern "C" NSDictionary *sao_scout_list_status(){
 return @{@"phase":scoutPhase,@"catalogues":@(scoutLists),@"missing_art":@(scoutMissingArt),@"failures":@(scoutFailures),
   @"detail_opens":@(scoutDetailOpens),@"weapon_rows":@(weaponRows),@"weapon_rows_rejected":@(weaponRejected),@"weapon_catalogue_errors":@(weaponCatalogueErrors),
   @"record_crystal_character_rows":@(recordCrystalCharacterRows),@"record_crystal_weapon_rows":@(recordCrystalWeaponRows),
   @"record_crystal_selectable_character_rows":@(selectableCharacterRows),@"record_crystal_selectable_weapon_rows":@(selectableWeaponRows)};
}
static NSArray *scoutLocks(std::uintptr_t image){
 NSDictionary *preferences=SAONativeAppDefaults(image);
 if(!preferences)return nil;
 NSMutableArray *locks=[NSMutableArray array];
 for(NSString *key in preferences)if([key hasPrefix:@"function_lock_"]&&[preferences[key]boolValue]){
  NSScanner *scanner=[NSScanner scannerWithString:[key substringFromIndex:14]];long long lockedID=0;
  if(![scanner scanLongLong:&lockedID]||!scanner.isAtEnd||lockedID<=0||lockedID>UINT32_MAX)return nil;
  [locks addObject:@(lockedID)];
 }
 [locks sortUsingSelector:@selector(compare:)];
 return locks;
}

static BOOL installScoutPosterAliases(std::uintptr_t image,NSArray *posters,NSDictionary *resolved){
 // TopLotteryUI derives the central poster's filename from the lottery ID and step.
 NSMutableDictionary *aliases=[NSMutableDictionary dictionary];
 for(NSDictionary *banner in posters){
  if([banner[@"clientId"]isEqual:@555001]&&[banner[@"art"][@"kind"]isEqual:@"bundled-default"])continue;
  auto name=reinterpret_cast<std::string(*)(std::uint32_t,std::uint32_t)>(image+0x1fc264)(
   [banner[@"clientId"]unsignedIntValue],[banner[@"stepUp"][@"step"]unsignedIntValue]);
  NSString *logical=[[NSString alloc]initWithBytes:name.data()length:name.size()encoding:NSUTF8StringEncoding];
  NSString *key=banner[@"art"][@"key"];
  if(!logical||!key||aliases[logical]||(!resolved[key]&&!SAOScoutArtPath(key)))return NO;
  aliases[logical]=key;
 }
 return SAOScoutArtSetAliases(aliases);
}

static NSArray *scopedScoutRows(NSDictionary *catalog,NSString *owner,uint32_t event,bool items){
 NSString *scope=items?@"registered-item-scout":@"registered-medal-scout";
 id rows=catalog[@"banners"];
 if(![catalog[@"player_id"]isEqual:owner]||![catalog[@"scope"]isEqual:scope]||
    ![catalog[@"event_id"]isEqual:@(event)]||![rows isKindOfClass:NSArray.class]||
    [rows count]>(items?24:3))return nil;
 return rows;
}

static NSString *eventScoutArtKey(NSDictionary *entry){
 id key=entry[@"artwork"];
 if(![key isKindOfClass:NSString.class]||[key length]>128||
    [key rangeOfString:@"^[A-Za-z0-9_.-]+[.]png$" options:NSRegularExpressionSearch].location==NSNotFound)return nil;
 return key;
}

static NSNumber *weaponRecordCrystalBanner(std::uint32_t event,NSString *offer){
 const char *bytes=offer.UTF8String;
 std::uint32_t hash=2166136261u^event;
 while(bytes&&*bytes){hash^=static_cast<unsigned char>(*bytes++);hash*=16777619u;}
 return @(0x71000000u|(hash&0x00ffffffu));
}

static NSArray *selectableWeaponChoices(NSDictionary *offer){
 NSMutableArray *choices=[NSMutableArray array];
 NSMutableSet *seen=[NSMutableSet set];
 for(NSDictionary *choice in offer[@"choices"]){
  NSNumber *master=choice[@"master_equipment_id"];
  if([seen containsObject:master])return nil;
  [seen addObject:master];
  [choices addObject:@{@"master_lottery_item_id":master,@"item_id":master,@"item_type":@2,@"animation_rarity":@4}];
 }
 return choices.count?choices:nil;
}

static NSDictionary *selectableCharacterChoice(NSDictionary *entry){
 NSArray *pool=entry[@"pool"];
 if(pool.count!=1||![pool.firstObject[@"weight"]isEqual:@10000])return nil;
 NSNumber *master=pool.firstObject[@"id"];
 return @{@"master_lottery_item_id":master,@"item_id":master,@"item_type":@1,
          @"animation_rarity":pool.firstObject[@"rarity"],@"quote_banner_id":entry[@"banner_id"]};
}

static NSArray *recordCrystalEntries(NSDictionary *index,NSString *owner,bool weapon){
 if(![index[@"player_id"]isEqual:owner])return @[];
 NSMutableArray *entries=[NSMutableArray array];
 for(id catalog in index[@"catalogs"]){
  if(![catalog isKindOfClass:NSDictionary.class]||!SAOMedalNumber(catalog[@"event_id"],1))continue;
  const auto event=[catalog[@"event_id"]unsignedIntValue];
  if(weapon){
   NSDictionary *checked=sao_weapon_crystal_catalog(catalog,event,owner);
   NSDictionary *window=checked[@"window"];
   id starts=window[@"starts_at_unix"],ends=window[@"ends_at_unix"];
   if(!saomd::scoutScheduleSecond(starts,1)||!saomd::scoutScheduleSecond(ends,1)||[ends intValue]<=[starts intValue])continue;
   for(NSDictionary *offer in checked[@"offers"]){
    if(entries.count>=48)break;
    const bool selectable=[offer[@"mode"]isEqual:@"selectable"];
    NSArray *choices=selectable?selectableWeaponChoices(offer):@[];
    if(!choices)continue;
    id art=offer[@"artwork"];
    NSString *key=[art isKindOfClass:NSDictionary.class]?eventScoutArtKey(@{@"artwork":art[@"key"]?:@""}):nil;
    if(!key)continue;
    [entries addObject:@{@"banner_id":weaponRecordCrystalBanner(event,offer[@"offer_id"]),
      @"event_id":@(event),@"owner":owner,@"kind":@"weapon",@"catalog":checked,@"offer":offer,
      @"name":offer[@"title"],@"artwork":key,@"cost":offer[@"cost"],@"item_id":offer[@"item_id"],
      @"startsAt":starts,@"endsAt":ends,@"lottery_type":selectable?@16:@14,@"native_choices":choices}];
   }
   continue;
  }
  NSArray *banners=catalog[@"banners"];
  if(![banners isKindOfClass:NSArray.class]||banners.count>24)continue;
  NSMutableDictionary<NSNumber *,NSMutableDictionary *> *groups=[NSMutableDictionary dictionary];
  NSMutableSet *invalidGroups=[NSMutableSet set];
  for(id banner in banners){
   if(entries.count>=48)break;
   if(![banner isKindOfClass:NSDictionary.class]||!SAOCharacterRecordCrystalBanner(banner)||
      !SAOMedalScoutSelection(banner,owner,event,true))continue;
   NSString *key=eventScoutArtKey(banner),*name=banner[@"name"];
   auto schedule=saomd::scoutDisplaySchedule(banner);
   if(!key||![name isKindOfClass:NSString.class]||!name.length||name.length>160||!schedule.scheduled)continue;
   NSMutableDictionary *entry=[banner mutableCopy];
   [entry addEntriesFromDictionary:@{@"banner_id":banner[@"id"],@"event_id":@(event),@"owner":owner,
     @"kind":@"character",@"startsAt":@(schedule.opens),@"endsAt":@(schedule.closes)}];
   if([entry[@"draw_mode"]isEqual:@"weighted-random"]){
    entry[@"lottery_type"]=@14;
    [entries addObject:entry];
    continue;
   }
   if(![entry[@"draw_mode"]isEqual:@"selectable"])continue;
   NSNumber *currency=entry[@"item_id"];
   if([invalidGroups containsObject:currency])continue;
   NSDictionary *choice=selectableCharacterChoice(entry);
   NSString *title=entry[@"currency_name"];
   if(!choice||![title isKindOfClass:NSString.class]||!title.length||title.length>160){
    [invalidGroups addObject:currency];
    continue;
   }
   NSMutableDictionary *group=groups[currency];
   if(!group){
    entry[@"lottery_type"]=@15;
    entry[@"name"]=title;
    entry[@"native_choices"]=[NSMutableArray arrayWithObject:choice];
    groups[currency]=entry;
    continue;
   }
   NSMutableArray *choices=group[@"native_choices"];
   BOOL duplicate=NO;
   for(NSDictionary *saved in choices)
    if([saved[@"item_id"]isEqual:choice[@"item_id"]]||[saved[@"quote_banner_id"]isEqual:choice[@"quote_banner_id"]])duplicate=YES;
   if(duplicate||![group[@"cost"]isEqual:entry[@"cost"]]||![group[@"revision"]isEqual:entry[@"revision"]]||
      ![group[@"artwork"]isEqual:key]||![group[@"startsAt"]isEqual:entry[@"startsAt"]]||![group[@"endsAt"]isEqual:entry[@"endsAt"]]){
    [invalidGroups addObject:currency];
    continue;
   }
   [choices addObject:choice];
  }
  for(NSNumber *currency in [groups.allKeys sortedArrayUsingSelector:@selector(compare:)]){
   if(entries.count>=48)break;
   if(![invalidGroups containsObject:currency])[entries addObject:groups[currency]];
  }
 }
 return entries;
}

static void loadRecordCrystalScoutList(SAOBackendClient *client,std::shared_ptr<saomd::ScoutListDelivery> reply,
                                       std::uintptr_t image,NSString *owner,BOOL(^current)(void)){
 scoutPhase=@"record-crystal-catalogues";
 recordCrystalCharacterRows=recordCrystalWeaponRows=selectableCharacterRows=selectableWeaponRows=0;
 dispatch_group_t requests=dispatch_group_create();
 __block NSDictionary *characterIndex=nil,*weaponIndex=nil;
 NSString *path=[@"/saomd-medal-scout/record-crystal-catalog?build=" stringByAppendingString:NSBundle.mainBundle.infoDictionary[@"CFBundleVersion"]?:@"0"];
 dispatch_group_enter(requests);
 [client readPath:path completion:^(NSDictionary *response,NSError *error){
  if(!error)characterIndex=response;
  dispatch_group_leave(requests);
 }];
 dispatch_group_enter(requests);
 [client readPath:@"/saomd-gameplay/weapon-crystal-scouts" completion:^(NSDictionary *response,NSError *error){
  if(!error)weaponIndex=response;
  dispatch_group_leave(requests);
 }];
 dispatch_group_notify(requests,dispatch_get_main_queue(),^{
  try{
   if(!current()||(!characterIndex&&!weaponIndex)){++scoutFailures;reply->fail();return;}
   NSArray *entries=[recordCrystalEntries(characterIndex,owner,false) arrayByAddingObjectsFromArray:recordCrystalEntries(weaponIndex,owner,true)];
   NSMutableSet *ids=[NSMutableSet set],*duplicates=[NSMutableSet set];
   NSMutableOrderedSet *keys=[NSMutableOrderedSet orderedSet];
   for(NSDictionary *entry in entries){
    NSNumber *banner=entry[@"banner_id"];
    if([ids containsObject:banner])[duplicates addObject:banner];
    [ids addObject:banner];
    [keys addObject:entry[@"artwork"]];
   }
   __block void *downloadUI=nullptr;
   scoutPhase=@"record-crystal-download-art";
   SAOScoutArtPrepareKeysWithProgress(keys.array,current,^(NSDictionary *progress){
    if(![progress[@"downloaded_files"]unsignedIntegerValue]&&sao_original_download_ui_resources_ready())
     downloadUI=sao_open_download_progress(image);
    sao_update_download_progress(image,downloadUI,progress);
   },^(NSDictionary *paths,__unused NSError *artError){
    sao_close_download_progress(image,downloadUI);
    try{
     NSArray *locks=current()?scoutLocks(image):nil;
     if(!locks){++scoutFailures;reply->fail();return;}
     NSMutableDictionary *quotes=[NSMutableDictionary dictionary],*details=[NSMutableDictionary dictionary];
     NSMutableArray *rows=[NSMutableArray array],*posters=[NSMutableArray array];
     for(NSDictionary *entry in entries){
      NSNumber *banner=entry[@"banner_id"];
      if([duplicates containsObject:banner])continue;
      NSString *key=entry[@"artwork"];
      NSString *poster=paths[key]?:SAOScoutArtPath(key);
      if(!poster){++scoutMissingArt;continue;}
      const bool weapon=[entry[@"kind"]isEqual:@"weapon"];
      const bool selectable=[entry[@"lottery_type"]intValue]!=14;
      if(weapon)++recordCrystalWeaponRows;else ++recordCrystalCharacterRows;
      if(selectable){if(weapon)++selectableWeaponRows;else ++selectableCharacterRows;}
      [posters addObject:@{@"clientId":banner,@"art":@{@"key":key}}];
      quotes[banner]=entry;
      if(!weapon&&!selectable)details[banner]=entry;
      [rows addObject:@{@"info":@{@"id":banner,@"type":entry[@"lottery_type"],@"name":entry[@"name"],
       @"description":@"Record Crystal Scout.",@"button_image_path":poster,
       @"opened_at":entry[@"startsAt"],@"closed_at":entry[@"endsAt"],@"step":@0,@"step_type":@[],@"label_image":@[]},
       // In native Record Crystal mode, this vector selects character animation and results.
       // Weapon pools stay in their verified quote and the award becomes an equipment result.
       @"item":weapon||selectable?@[]:SAOEventScoutFeaturedItems(entry),
       @"price_list":@[@{@"consume_type":entry[@"lottery_type"],@"consume_master_item_id":entry[@"item_id"],
        @"remain_limit_count":@0,@"count_type":@1,@"price":entry[@"cost"],@"bonus_item_id":@0}]}];
     }
     if(!installScoutPosterAliases(image,posters,paths)){++scoutFailures;reply->fail();return;}
     auto native=saomd::nativeJSONMap(@{@"lottery_list":rows,@"function_lock":locks});
     recordCrystalQuotes=[quotes copy];scoutDetails=[details copy];scoutDetailsCurrent=[current copy];
     ++scoutLists;
     scoutPhase=reply->deliver(native.asMap(),reinterpret_cast<saomd::ScoutListParser>(image+0x5c2c40))?
      @"record-crystal-delivered":@"record-crystal-native-parser-rejected";
     sao_record_bridge_diagnostics();
    }catch(...){++scoutFailures;reply->fail();}
   });
  }catch(...){++scoutFailures;reply->fail();}
 });
}

static void loadEventScoutList(SAOBackendClient *client,std::shared_ptr<saomd::ScoutListDelivery> reply,
                               std::uintptr_t image,NSString *owner,uint32_t event,BOOL(^current)(void)){
 scoutPhase=@"event-catalogue-request";
 [client readPath:SAOEventScoutCatalogPath(event,false) completion:^(NSDictionary *medal,NSError *medalError){
   if(!current()){++scoutFailures;reply->fail();return;}
   [client readPath:SAOEventScoutCatalogPath(event,true) completion:^(NSDictionary *item,NSError *itemError){
    try{
     if(!current()){++scoutFailures;reply->fail();return;}
     NSArray *medals=medalError?nil:scopedScoutRows(medal,owner,event,false);
     NSArray *items=itemError?nil:scopedScoutRows(item,owner,event,true);
     if(!medals&&!items){scoutPhase=@"event-catalogue-unavailable";++scoutFailures;reply->fail();return;}
     NSMutableArray *quotes=[NSMutableArray array];
     NSMutableOrderedSet *keys=[NSMutableOrderedSet orderedSet];
     NSMutableSet *seen=[NSMutableSet set];
     for(id entry in [(medals?:@[]) arrayByAddingObjectsFromArray:(items?:@[])]){
      if(![entry isKindOfClass:NSDictionary.class])continue;
      NSNumber *banner=entry[@"id"];
      bool itemScout=SAOItemScoutForBanner(banner)!=nil;
      NSString *name=entry[@"name"];
      if(!SAOMedalScoutSelection(entry,owner,event,itemScout)||![name isKindOfClass:NSString.class]||
         !name.length||name.length>96||[seen containsObject:banner]||
         ![(itemScout?items:medals) containsObject:entry])continue;
      auto schedule=saomd::scoutDisplaySchedule(entry);
      if(!schedule.scheduled)continue;
      [seen addObject:banner];
      NSMutableDictionary *quote=[entry mutableCopy];
      quote[@"startsAt"]=@(schedule.opens);quote[@"endsAt"]=@(schedule.closes);
      [quotes addObject:quote];
      if(NSString *key=eventScoutArtKey(quote))[keys addObject:key];
     }
     ++scoutLists;
     for(NSString *key in keys)if(!SAOScoutArtPath(key))++scoutMissingArt;
     __block void *downloadUI=nullptr;
     scoutPhase=@"event-download-art";
     SAOScoutArtPrepareKeysWithProgress(keys.array,current,^(NSDictionary *progress){
      if(![progress[@"downloaded_files"]unsignedIntegerValue]&&sao_original_download_ui_resources_ready())
       downloadUI=sao_open_download_progress(image);
      sao_update_download_progress(image,downloadUI,progress);
     },^(NSDictionary *paths,__unused NSError *artError){
      sao_close_download_progress(image,downloadUI);
      try{
       if(!current()){++scoutFailures;reply->fail();return;}
       NSArray *locks=scoutLocks(image);
       if(!locks){scoutPhase=@"preferences-unavailable";++scoutFailures;reply->fail();return;}
       NSMutableArray *rows=[NSMutableArray array],*posters=[NSMutableArray array];
       NSMutableDictionary *details=[NSMutableDictionary dictionary];
       for(NSDictionary *quote in quotes){
        NSNumber *banner=quote[@"id"];
        BOOL itemScout=SAOItemScoutForBanner(banner)!=nil;
        NSString *key=eventScoutArtKey(quote);
        NSString *poster=key?(itemScout?SAOScoutArtPath(key):SAOMedalArtwork(key)):nil;
        if(itemScout&&!poster){
         key=@"SAOMDEventScout.png";poster=SAOScoutArtStaticPath(key);
        }
        if(!poster)continue;
        [posters addObject:@{@"clientId":banner,@"art":@{@"key":key}}];
        details[banner]=quote;
        NSString *description=[quote[@"approximate_odds"]isEqual:@NO]?@"Event Scout.":@"Event Scout. Reconstructed rates.";
        [rows addObject:@{@"info":@{@"id":banner,@"type":@11,@"name":quote[@"name"],
         @"description":description,@"button_image_path":poster,
         @"opened_at":quote[@"startsAt"],@"closed_at":quote[@"endsAt"],@"step":@0,@"step_type":@[],@"label_image":@[]},
         @"item":SAOEventScoutFeaturedItems(quote),
         @"price_list":@[@{@"consume_type":@11,@"consume_master_item_id":quote[itemScout?@"item_id":@"medal_id"],
          @"remain_limit_count":@0,@"count_type":@1,@"price":quote[@"cost"],@"bonus_item_id":@0}]}];
       }
       if(!installScoutPosterAliases(image,posters,paths)){
        scoutPhase=@"poster-alias-rejected";++scoutFailures;reply->fail();return;
       }
       auto native=saomd::nativeJSONMap(@{@"lottery_list":rows,@"function_lock":locks});
       scoutDetails=[details copy];scoutDetailsCurrent=[current copy];
       if(reply->deliver(native.asMap(),reinterpret_cast<saomd::ScoutListParser>(image+0x5c2c40)))
        scoutPhase=@"event-delivered";
       else{scoutPhase=@"event-native-parser-rejected";++scoutFailures;}
       sao_record_bridge_diagnostics();
      }catch(...){++scoutFailures;reply->fail();}
     });
    }catch(...){++scoutFailures;reply->fail();}
   }];
 }];
}
// No charged draw is submitted here. Activation waits for owned-character
// hydration, resource preparation and native result/readback integration.
extern "C" bool sao_request_original_scout_list(SAOBackendClient *client,const void *container,
                                                std::uintptr_t image,NSDictionary *localImages,SAOStartupLedger *ledger,
                                                uint32_t event,bool recordCrystalsOnly) noexcept {
  if(!client||!container||!image||event>INT32_MAX||!NSThread.isMainThread)return false;
  try{
    auto reply=std::make_shared<saomd::ScoutListDelivery>(container,reinterpret_cast<void *>(image+0x11bace8));
    // The exact original GameApi lambda captures the process-lived GameApi
    // pointer at+8. Capture it while the caller's container is still alive.
    void *original=nullptr,*api=nullptr;
    std::memcpy(&original,static_cast<const unsigned char *>(container)+24,8);
    if(!original)return false;
    std::memcpy(&api,static_cast<const unsigned char *>(original)+8,8);
    if(!api)return false;
    auto ownerCurrent=SAOMenuRequestContext(client,image,api);if(!ownerCurrent)return false;
    const auto generation=++scoutListGeneration;
    BOOL(^current)(void)=^BOOL{return ownerCurrent()&&scoutListGeneration==generation;};
    scoutDetails=nil;scoutDetailsCurrent=nil;recordCrystalQuotes=nil;ordinaryScoutCatalogReady=false;
    // Warm shared animation files while the catalogue loads, before a draw is
    // pressed. Failures remain observable by the draw's original error path.
    sao_prepare_scout_resources(^(BOOL){});
    NSDictionary *images=[localImages copy];
    NSString *owner=[[client existingPublicOwner:nil][@"player_id"]copy];
    if(recordCrystalsOnly&&!event){loadRecordCrystalScoutList(client,reply,image,owner,current);return true;}
    if(event){loadEventScoutList(client,reply,image,owner,event,current);return true;}
    NSDictionary *enrollment=SAOTutorialScoutEnrollment(ledger,owner);
    void(^loadOrdinary)(void)=^{
    scoutPhase=@"catalogue-request";
    [client readPath:@"/saomd-api/v1/scout/catalog?capability=step_up_v1" completion:^(NSDictionary *liveCatalog,NSError *error){
      try{
        if(error||!current()){scoutPhase=error?@"catalogue-request-failed":@"stale-screen";++scoutFailures;reply->fail();return;}
        [client pendingScoutWithCompletion:^(NSDictionary *pendingScout,NSError *pendingError){
         try{
        if(!current()){++scoutFailures;reply->fail();return;}
        NSDictionary *transaction=pendingError?nil:pendingScout[@"transaction"];
        BOOL resumeStepUp=SAOScoutPendingStepUp(transaction);
        NSDictionary *catalog=SAOScoutCatalogForPendingStepUp(liveCatalog,transaction);
        // Optional weapon capability: a missing/disabled endpoint does not
        // hide the existing character menu. Draws still revalidate the owner
        // gate, signed pool, funds, resources and native delivery path.
        auto manager=saomd::scoutRead<const void *>(reinterpret_cast<const void *>(image),0x139d758);
        bool equipmentGuide=enrollment&&manager&&saomd::scoutRead<std::uint32_t>(manager,0x18)==15;
        [client readPath:@"/saomd-weapon-scout/catalog" completion:^(NSDictionary *weapon,NSError *weaponError){
         try{
        if(!current()){scoutPhase=@"stale-screen";++scoutFailures;reply->fail();return;}
        ++scoutLists;weaponRows=0;weaponRejected=0;if(weaponError)++weaponCatalogueErrors;
        NSMutableArray *keys=[SAOScoutArtworkPlan(catalog,equipmentGuide)mutableCopy];
        NSArray *rotations=!equipmentGuide&&!weaponError?SAOWeaponScoutRotations(weapon,owner):@[];
        for(NSDictionary *rotation in rotations){
         NSString *key=rotation[@"art"][@"key"];
         if(![keys containsObject:key])[keys addObject:key];
        }
        NSString *startDashKey=@"10011_weapon_top_s.png";
        if(!equipmentGuide&&!weaponError&&[weapon[@"drawsEnabled"]isEqual:@YES]&&![keys containsObject:startDashKey])
         [keys addObject:startDashKey];
        for(NSString *key in keys)if(!SAOScoutArtPath(key))++scoutMissingArt;
        scoutPhase=@"download-art";
        __block void *downloadUI=nullptr;
        SAOScoutArtPrepareKeysWithProgress(keys,current,^(NSDictionary *progress){
          if(![progress[@"downloaded_files"]unsignedIntegerValue]&&sao_original_download_ui_resources_ready())
            downloadUI=sao_open_download_progress(image);
          sao_update_download_progress(image,downloadUI,progress);
        },^(NSDictionary *paths,__unused NSError *artError){
        sao_close_download_progress(image,downloadUI);
         try{
        if(!current()){scoutPhase=@"art-download-failed";++scoutFailures;reply->fail();return;}
        NSMutableDictionary *resolved=[images mutableCopy];
        if(paths)[resolved addEntriesFromDictionary:paths];
        NSString *equipmentPoster=equipmentGuide?[[NSBundle.mainBundle.resourceURL
          URLByAppendingPathComponent:[@"en/" stringByAppendingString:SAOEquipmentTutorialPoster]] path]:nil;
        if(equipmentGuide&&(!equipmentPoster||![NSFileManager.defaultManager isReadableFileAtPath:equipmentPoster])){
         scoutPhase=@"equipment-tutorial-art-missing";++scoutFailures;reply->fail();return;
        }
        scoutPhase=@"validate-catalogue";
        NSMutableDictionary *native=equipmentGuide?[@{@"lottery_list":@[],@"function_lock":@[]}mutableCopy]:[SAOScoutCatalogAvailableData(catalog,resolved)mutableCopy];
        NSMutableSet *visible=[NSMutableSet set];
        for(NSDictionary *entry in native[@"lottery_list"])[visible addObject:entry[@"info"][@"id"]];
        NSMutableArray *posters=[NSMutableArray array];
        NSMutableDictionary *details=[NSMutableDictionary dictionary];
        if(!equipmentGuide)for(NSDictionary *banner in catalog[@"banners"]){
         if(![visible containsObject:banner[@"clientId"]])continue;
         [posters addObject:banner];
         if([banner[@"savedStepUpResult"]isEqual:@YES])continue;
         NSMutableDictionary *quote=[banner mutableCopy];
         if(!quote[@"pool"])quote[@"pool"]=catalog[@"pool"];
         if([catalog[@"pilotMaxCount"]intValue]==1&&[quote[@"prices"]count]>1)quote[@"prices"]=@[quote[@"prices"][0]];
         details[banner[@"clientId"]]=quote;
        }
        if(equipmentGuide&&(weaponError||!weapon)){
         ++scoutFailures;scoutPhase=@"equipment-tutorial-unavailable";reply->fail();return;
        }
        NSArray *weaponCatalogs=equipmentGuide?@[weapon]:
          (!weaponError&&weapon?[@[weapon] arrayByAddingObjectsFromArray:rotations]:@[]);
        for(NSDictionary *weaponCatalog in weaponCatalogs){
         try{
          auto entry=equipmentGuide?SAOEquipmentTutorialCatalogData(weaponCatalog,owner,equipmentPoster):SAOWeaponScoutCatalogData(weaponCatalog,owner,resolved);
          NSMutableArray *list=[native[@"lottery_list"]mutableCopy];
          if(entry&&list.count<128){
           ++weaponRows;[list addObject:entry];native[@"lottery_list"]=list;
           if(!equipmentGuide){
            NSDictionary *art=[entry[@"info"][@"id"]isEqual:@555101]?@{@"key":startDashKey}:weaponCatalog[@"art"];
            NSDictionary *step=weaponCatalog[@"step_up"];
            [posters addObject:step?@{@"clientId":entry[@"info"][@"id"],@"art":art,@"stepUp":step}:
              @{@"clientId":entry[@"info"][@"id"],@"art":art}];
            NSMutableDictionary *quote=[weaponCatalog mutableCopy];
            quote[@"name"]=entry[@"info"][@"name"];
            if([quote[@"maxCount"]intValue]==1)quote[@"prices"]=@[quote[@"prices"][0]];
            details[entry[@"info"][@"id"]]=quote;
           }
          }
          else if(equipmentGuide){
           ++weaponRejected;++scoutFailures;scoutPhase=@"equipment-tutorial-ineligible";reply->fail();return;
          }
         }catch(const std::invalid_argument &error){
          ++weaponRejected;
          if(equipmentGuide){
           ++scoutFailures;
           scoutPhase=std::strcmp(error.what(),"Invalid equipment tutorial poster path")==0?
             @"equipment-tutorial-art-rejected":@"equipment-tutorial-catalogue-rejected";
           reply->fail();return;
          }
         }
        }
        NSArray *locks=scoutLocks(image);
        if(!locks){scoutPhase=@"preferences-unavailable";++scoutFailures;reply->fail();return;}
        native[@"function_lock"]=locks;
        auto payload=std::make_shared<saomd::NativeValue>(saomd::nativeJSONMap(native));
        // Do not merge a charged server wallet over the before-state of an
        // interrupted weapon delivery. Cold startup owns that recovery.
        [client pendingWeaponScoutWithCompletion:^(NSDictionary *pending,NSError *pendingError){
         if(pendingError||!current()||[pending[@"pending"]boolValue]){scoutPhase=@"weapon-delivery-pending";++scoutFailures;reply->fail();return;}
        scoutPhase=@"wallet-request";
        [client readPath:@"/saomd-api/v1/me" completion:^(NSDictionary *wallet,NSError *walletError){
          try{
            id n=wallet[@"diamonds"];
            if(!current()||walletError||![n isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)n)==CFBooleanGetTypeID()||
               [n doubleValue]<0||[n doubleValue]>INT32_MAX||[n doubleValue]!=[n longLongValue]){scoutPhase=@"wallet-rejected";++scoutFailures;reply->fail();return;}
            // Original setter stores only the wallet and emits its change
            // event. Raw memory stores leave already-created labels stale.
            if(!resumeStepUp)reinterpret_cast<void(*)(void *,std::int32_t)>(image+0x407734)(api,[n intValue]);
            if(!installScoutPosterAliases(image,posters,resolved)){scoutPhase=@"poster-alias-rejected";++scoutFailures;reply->fail();return;}
            scoutPhase=@"native-parser";
            scoutDetails=[details copy];scoutDetailsCurrent=[current copy];
            // Stock Scout attaches the button during the original list callback.
            ordinaryScoutCatalogReady=!equipmentGuide;
            if(!reply->deliver(payload->asMap(),reinterpret_cast<saomd::ScoutListParser>(image+0x5c2c40))&&current())
             ordinaryScoutCatalogReady=false;
            scoutPhase=@"delivered";sao_record_bridge_diagnostics();
          }catch(...){++scoutFailures;reply->fail();}
        }];
        }];
         }catch(...){++scoutFailures;reply->fail();}
        });
         }catch(...){++scoutFailures;reply->fail();}
        }];
         }catch(...){++scoutFailures;reply->fail();}
        }];
      }catch(...){++scoutFailures;reply->fail();}
    }];
    };
    // Eligible beginners receive ONLY the mandatory free draw. Do not fetch
    // paid/weapon catalogues, pending paid transactions or a wallet merely to
    // construct this zero-cost guide; those serial calls also delayed entry.
    void(^readTutorial)(void)=^{[client readPath:@"/saomd-tutorial-scout/catalog" completion:^(NSDictionary *tutorial,NSError *error){
      if(error||!current()){++scoutFailures;scoutPhase=@"tutorial-catalogue-pending";reply->fail();return;}
      NSString *step=@"beginner-guide-validation";
      try{
       auto manager=saomd::scoutRead<const void *>(reinterpret_cast<const void *>(image),0x139d758);
       auto guide=manager?saomd::scoutRead<std::uint32_t>(manager,0x18):0;
       if(!SAOTutorialScoutGuideOnly(tutorial,guide)){loadOrdinary();return;}
       if(![SAOTutorialScoutEnrollment(ledger,owner)[@"enrollment"]isEqual:enrollment[@"enrollment"]])
        throw std::invalid_argument("Stale beginner guide");
       step=@"beginner-poster-unavailable";
       NSString *poster=sao_original_startup_resource_path(@"images/lottery/image_lottery_tutorial_4005_s.png");
       if(!poster){++scoutFailures;scoutPhase=step;reply->fail();sao_record_bridge_diagnostics();return;}
       step=@"beginner-catalogue-shape";
       auto native=saomd::nativeJSONMap(SAOTutorialScoutOnlyCatalog(tutorial,owner,poster,SAONativeAppDefaults(image)));
       step=@"beginner-native-parser";
       if(reply->deliver(native.asMap(),reinterpret_cast<saomd::ScoutListParser>(image+0x5c2c40))){
        ++scoutLists;scoutPhase=@"beginner-only-delivered";
       }else{++scoutFailures;scoutPhase=step;}
      }catch(...){++scoutFailures;scoutPhase=step;reply->fail();}
      sao_record_bridge_diagnostics();
    }];};
    if(enrollment){
      if(sao_original_startup_resource_path(@"images/lottery/image_lottery_tutorial_4005_s.png"))readTutorial();
      else sao_prepare_fresh_startup_ui(ledger,owner,^BOOL{return current()&&
        [SAOTutorialScoutEnrollment(ledger,owner)[@"enrollment"]isEqual:enrollment[@"enrollment"]];},^(BOOL ready,NSError *error){
          if(!ready||error||!current()){++scoutFailures;scoutPhase=@"tutorial-art-pending";reply->fail();return;}readTutorial();
        });
    }else loadOrdinary();
    return true;
  }catch(...){return false;}
}
