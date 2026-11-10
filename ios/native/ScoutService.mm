#import "../backend/SAOBackendClient.h"
#include "ScoutCatalog.hpp"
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
#include <memory>
static NSString *scoutPhase=@"not-requested";
static unsigned scoutLists=0,scoutMissingArt=0,scoutFailures=0;
extern "C" NSDictionary *sao_scout_list_status(){
 return @{@"phase":scoutPhase,@"catalogues":@(scoutLists),@"missing_art":@(scoutMissingArt),@"failures":@(scoutFailures)};
}
// No charged draw is submitted here. Activation waits for owned-character
// hydration, resource preparation and native result/readback integration.
extern "C" bool sao_request_original_scout_list(SAOBackendClient *client,const void *container,
                                                std::uintptr_t image,NSDictionary *localImages,SAOStartupLedger *ledger) noexcept {
  if(!client||!container||!image||!NSThread.isMainThread)return false;
  try{
    auto reply=std::make_shared<saomd::ScoutListDelivery>(container,reinterpret_cast<void *>(image+0x11bace8));
    // The exact original GameApi lambda captures the process-lived GameApi
    // pointer at+8. Capture it while the caller's container is still alive.
    void *original=nullptr,*api=nullptr;
    std::memcpy(&original,static_cast<const unsigned char *>(container)+24,8);
    std::memcpy(&api,static_cast<const unsigned char *>(original)+8,8);
    if(!api)return false;
    auto current=SAOMenuRequestContext(client,image,api);if(!current)return false;
    // Warm shared animation files while the catalogue loads, before a draw is
    // pressed. Failures remain observable by the draw's original error path.
    sao_prepare_scout_resources(^(BOOL){});
    NSDictionary *images=[localImages copy];
    NSString *owner=[[client existingPublicOwner:nil][@"player_id"]copy];
    NSDictionary *enrollment=SAOTutorialScoutEnrollment(ledger,owner);
    void(^load)(NSDictionary *,NSDictionary *)=^(NSDictionary *tutorial,NSDictionary *medalCatalog){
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
        [client readPath:@"/saomd-weapon-scout/catalog" completion:^(NSDictionary *weapon,NSError *weaponError){
         try{
        if(!current()){scoutPhase=@"stale-screen";++scoutFailures;reply->fail();return;}
        ++scoutLists;
        auto manager=saomd::scoutRead<const void *>(reinterpret_cast<const void *>(image),0x139d758);
        bool equipmentGuide=enrollment&&manager&&saomd::scoutRead<std::uint32_t>(manager,0x18)==15;
        NSMutableArray *keys=[SAOScoutArtworkPlan(catalog,equipmentGuide)mutableCopy];
        NSDictionary *wind=weapon[@"rotation"];
        NSString *windKey=!equipmentGuide&&!weaponError&&SAOWeaponScoutIsWind(wind,owner)?wind[@"art"][@"key"]:nil;
        if(windKey&&![keys containsObject:windKey])[keys addObject:windKey];
        NSString *startDashKey=@"10011_weapon_top_s.png";
        NSString *startDashPath=equipmentGuide?nil:SAOScoutArtPath(startDashKey);
        NSArray *medalRows=!equipmentGuide&&!tutorial&&[medalCatalog[@"scope"]isEqual:@"registered-medal-scout"]&&
           [medalCatalog[@"player_id"]isEqual:owner]&&[medalCatalog[@"banners"]isKindOfClass:NSArray.class]&&
           [medalCatalog[@"banners"]count]<=3?medalCatalog[@"banners"]:@[];
        for(NSDictionary *entry in medalRows)
          if(SAOMedalScoutSelection(entry,owner)&&![keys containsObject:entry[@"artwork"]])[keys addObject:entry[@"artwork"]];
        for(NSString *key in keys)if(!SAOScoutArtPath(key))++scoutMissingArt;
        scoutPhase=@"download-art";
        __block void *downloadUI=nullptr;
        SAOScoutArtPrepareKeysWithProgress(keys,current,^(NSDictionary *progress){
          if(![progress[@"downloaded_files"]unsignedIntegerValue]&&sao_original_download_ui_resources_ready())
            downloadUI=sao_open_download_progress(image);
          sao_update_download_progress(image,downloadUI,progress);
        },^(NSDictionary *paths,NSError *artError){
        sao_close_download_progress(image,downloadUI);
         try{
        if(!current()){scoutPhase=@"art-download-failed";++scoutFailures;reply->fail();return;}
        NSMutableDictionary *resolved=[images mutableCopy];
        if(!artError)[resolved addEntriesFromDictionary:paths];
        else for(NSString *key in keys){
          NSString *verified=SAOScoutArtPath(key);
          if(!verified){scoutPhase=@"art-download-failed";++scoutFailures;reply->fail();return;}
          resolved[key]=verified;
        }
        if(startDashPath)resolved[startDashKey]=startDashPath;
        scoutPhase=@"validate-catalogue";
        NSMutableDictionary *native=equipmentGuide?[@{@"lottery_list":@[],@"function_lock":@[]}mutableCopy]:[SAOScoutCatalogData(catalog,resolved)mutableCopy];
        if(tutorial){
          if(![SAOTutorialScoutEnrollment(ledger,owner)[@"enrollment"]isEqual:enrollment[@"enrollment"]])throw std::invalid_argument("Stale beginner guide");
          NSString *poster=sao_original_startup_resource_path(@"images/lottery/image_lottery_tutorial_4005_s.png");
          NSDictionary *entry=SAOTutorialScoutCatalogEntry(tutorial,owner,poster);
          NSMutableArray *rows=[native[@"lottery_list"]mutableCopy];[rows addObject:entry];native[@"lottery_list"]=rows;
        }
        NSMutableArray *posters=equipmentGuide?[NSMutableArray array]:[catalog[@"banners"]mutableCopy];
        if(equipmentGuide&&(weaponError||!weapon)){
         ++scoutFailures;scoutPhase=@"equipment-tutorial-unavailable";reply->fail();return;
        }
        NSArray *weaponCatalogs=equipmentGuide?@[weapon]:
          (!weaponError&&weapon?(windKey?@[weapon,wind]:@[weapon]):@[]);
        for(NSDictionary *weaponCatalog in weaponCatalogs){
         try{
          auto entry=equipmentGuide?SAOEquipmentTutorialCatalogData(weaponCatalog,owner,resolved):SAOWeaponScoutCatalogData(weaponCatalog,owner,resolved);
          NSMutableArray *list=[native[@"lottery_list"]mutableCopy];
          if(entry&&list.count<128){
           [list addObject:entry];native[@"lottery_list"]=list;
           NSDictionary *art=weaponCatalog[@"art"];
           if([entry[@"info"][@"id"]isEqual:@555101])art=@{@"key":startDashKey};
           [posters addObject:@{@"clientId":entry[@"info"][@"id"],@"art":art}];
          }
          else if(equipmentGuide)throw std::invalid_argument("Free equipment tutorial unavailable");
         }catch(...){if(equipmentGuide){++scoutFailures;scoutPhase=@"equipment-tutorial-unavailable";reply->fail();return;}}
        }
        if(medalRows.count){
          NSMutableArray *rows=[native[@"lottery_list"]mutableCopy];NSMutableSet *seen=[NSMutableSet set];
          for(NSDictionary *entry in medalRows){
           auto selection=SAOMedalScoutSelection(entry,owner);
           if(!selection||[seen containsObject:entry[@"id"]]||rows.count>=128||![entry[@"name"]isKindOfClass:NSString.class])continue;
           auto path=SAOMedalArtwork(entry[@"artwork"]);if(!path)continue;
           [seen addObject:entry[@"id"]];
           [posters addObject:@{@"clientId":entry[@"id"],@"art":@{@"key":entry[@"artwork"]}}];
           [rows addObject:@{@"info":@{@"id":entry[@"id"],@"type":@11,@"name":entry[@"name"],
            @"description":@"Sword Dance Medal Scout. Reconstructed rates.",
            @"button_image_path":path,@"opened_at":@0,@"closed_at":@2147483647,@"step":@0,@"step_type":@[],@"label_image":@[]},
            @"item":@[],@"price_list":@[@{@"consume_type":@11,@"consume_master_item_id":entry[@"medal_id"],
             @"remain_limit_count":@0,@"count_type":@1,@"price":@10,@"bonus_item_id":@0}]}];
          }
          native[@"lottery_list"]=rows;
        }
        // Scout refresh must not clear the account's original progression locks.
        NSMutableArray *locks=[NSMutableArray array];NSDictionary *preferences=SAONativeAppDefaults(image);
        if(!preferences){scoutPhase=@"preferences-unavailable";++scoutFailures;reply->fail();return;}
        for(NSString *key in preferences)if([key hasPrefix:@"function_lock_"]&&[preferences[key]boolValue]){
          NSString *suffix=[key substringFromIndex:14];NSScanner *scanner=[NSScanner scannerWithString:suffix];long long id=0;
          if(![scanner scanLongLong:&id]||!scanner.isAtEnd||id<=0||id>UINT32_MAX){reply->fail();return;}[locks addObject:@(id)];}
        [locks sortUsingSelector:@selector(compare:)];native[@"function_lock"]=locks;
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
            // TopLotteryUI ignores info.button_image_path for the central
            // poster. It derives a filename from lottery ID/step at1fc264.
            // Register that EXACT original output before the parser notifies
            // the UI; resolve only through the signed/hash-verified art cache.
            NSMutableDictionary *aliases=[NSMutableDictionary dictionary];
            for(NSDictionary *banner in posters){
              if([banner[@"clientId"]isEqual:@555001]&&[banner[@"art"][@"kind"]isEqual:@"bundled-default"])continue;
              auto name=reinterpret_cast<std::string(*)(std::uint32_t,std::uint32_t)>(image+0x1fc264)([banner[@"clientId"]unsignedIntValue],[banner[@"stepUp"][@"step"]unsignedIntValue]);
              NSString *logical=[[NSString alloc]initWithBytes:name.data()length:name.size()encoding:NSUTF8StringEncoding];
              NSString *key=banner[@"art"][@"key"];
              if(!logical||!key||aliases[logical]||!SAOScoutArtPath(key)){scoutPhase=@"poster-alias-rejected";++scoutFailures;reply->fail();return;}
              aliases[logical]=key;
            }
            if(!SAOScoutArtSetAliases(aliases)){scoutPhase=@"poster-alias-rejected";++scoutFailures;reply->fail();return;}
            scoutPhase=@"native-parser";
            reply->deliver(payload->asMap(),reinterpret_cast<saomd::ScoutListParser>(image+0x5c2c40));
            scoutPhase=@"delivered";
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
    void(^loadOrdinary)(void)=^{
      [client readPath:SAOMedalCatalogPath() completion:^(NSDictionary *medal,NSError *error){
        if(!current()){++scoutFailures;reply->fail();return;}
        load(nil,error?nil:medal);
      }];
    };
    // Eligible beginners receive ONLY the mandatory free draw. Do not fetch
    // paid/weapon catalogues, pending paid transactions or a wallet merely to
    // construct this zero-cost guide; those serial calls also delayed entry.
    void(^readTutorial)(void)=^{[client readPath:@"/saomd-tutorial-scout/catalog" completion:^(NSDictionary *tutorial,NSError *error){
      if(error||!current()){++scoutFailures;scoutPhase=@"tutorial-catalogue-pending";reply->fail();return;}
      try{
       auto manager=saomd::scoutRead<const void *>(reinterpret_cast<const void *>(image),0x139d758);
       auto guide=manager?saomd::scoutRead<std::uint32_t>(manager,0x18):0;
       if(!SAOTutorialScoutGuideOnly(tutorial,guide)){loadOrdinary();return;}
       if(![SAOTutorialScoutEnrollment(ledger,owner)[@"enrollment"]isEqual:enrollment[@"enrollment"]])
        throw std::invalid_argument("Stale beginner guide");
       NSString *poster=sao_original_startup_resource_path(@"images/lottery/image_lottery_tutorial_4005_s.png");
       auto native=saomd::nativeJSONMap(SAOTutorialScoutOnlyCatalog(tutorial,owner,poster,SAONativeAppDefaults(image)));
       scoutPhase=@"beginner-only-native-parser";
       reply->deliver(native.asMap(),reinterpret_cast<saomd::ScoutListParser>(image+0x5c2c40));
       ++scoutLists;scoutPhase=@"beginner-only-delivered";
      }catch(...){++scoutFailures;scoutPhase=@"beginner-only-rejected";reply->fail();}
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
