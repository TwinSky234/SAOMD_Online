#import "../backend/SAOBackendClient.h"
#import "../backend/SAOScoutArt.h"
#include "TownPromoData.hpp"
#include "TownPromoDelivery.hpp"
#include "MenuRequestContext.hpp"
#include "NativeJSON.hpp"
#include <memory>
extern "C" bool sao_request_original_town_promos(SAOBackendClient *client,const void *container,std::uintptr_t image,void(^prepared)(NSArray *),void(^completion)(BOOL)) noexcept{
 if(!client||!container||!image||!NSThread.isMainThread||!prepared||!completion)return false;
 try{
  auto reply=std::make_shared<saomd::TownPromoDelivery>(container,reinterpret_cast<void *>(image+0x11bb828));
  auto original=saomd::scoutRead<const void *>(container,24);auto api=saomd::scoutRead<void *>(original,8);
  auto current=SAOMenuRequestContext(client,image,api);if(!current)return false;
  [client readPath:@"/saomd-api/v1/town/hub" completion:^(NSDictionary *hub,NSError *error){
   try{
    if(error||!current()){reply->fail();completion(NO);return;}
    [client readPath:@"/saomd-api/v1/scout/catalog" completion:^(NSDictionary *catalog,NSError *catalogError){
     try{
      if(catalogError||!current()){reply->fail();completion(NO);return;}
      auto routes=SAOTownScoutRoutes(hub,catalog,static_cast<NSInteger>(NSDate.date.timeIntervalSince1970));
    auto keys=SAOTownPromoKeys(hub,static_cast<NSInteger>(NSDate.date.timeIntervalSince1970));
    SAOScoutArtPrepareKeys(keys,current,^(NSDictionary *paths,NSError *artError){
     try{
      if(artError||!current()){reply->fail();completion(NO);return;}
      NSDictionary *data=SAOTownPromoData(hub,paths,static_cast<NSInteger>(NSDate.date.timeIntervalSince1970));
      if(!SAOScoutArtSetTownAliases(data[@"aliases"]))throw std::runtime_error("Town artwork aliases rejected");
      SAOSetTownScoutRoutes([client existingPublicOwner:nil],routes);
      auto payload=saomd::nativeJSONMap(data[@"payload"]);
      // Publish the verified presentation cache before the original callback
      // can emit a reentrant event that constructs another Town Widget.
      prepared(data[@"payload"][@"banners"]);
      reply->deliver(payload.asMap(),reinterpret_cast<saomd::BannerParser>(image+0x5d0afc));completion(YES);
     }catch(...){reply->fail();completion(NO);}
    });
     }catch(...){reply->fail();completion(NO);}
    }];
   }catch(...){reply->fail();completion(NO);}
  }];return true;
 }catch(...){return false;}
}
