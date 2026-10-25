#import "../backend/SAOBackendClient.h"
#include "ScoutCatalog.hpp"
#include "ScoutListDelivery.hpp"
#include "NativeJSON.hpp"
#include <memory>
// No charged draw is submitted here. Activation waits for owned-character
// hydration, resource preparation and native result/readback integration.
extern "C" bool sao_request_original_scout_list(SAOBackendClient *client,const void *container,
                                                std::uintptr_t image,NSDictionary *localImages) noexcept {
  if(!client||!container||!image||!NSThread.isMainThread)return false;
  try{
    auto reply=std::make_shared<saomd::ScoutListDelivery>(container,reinterpret_cast<void *>(image+0x11bace8));
    // The exact original GameApi lambda captures the process-lived GameApi
    // pointer at+8. Capture it while the caller's container is still alive.
    void *original=nullptr,*api=nullptr;
    std::memcpy(&original,static_cast<const unsigned char *>(container)+24,8);
    std::memcpy(&api,static_cast<const unsigned char *>(original)+8,8);
    if(!api)return false;
    NSDictionary *images=[localImages copy];
    [client readPath:@"/saomd-api/v1/scout/catalog" completion:^(NSDictionary *catalog,NSError *error){
      try{
        if(error){reply->fail();return;}
        NSDictionary *native=SAOScoutCatalogData(catalog,images);auto payload=std::make_shared<saomd::NativeValue>(saomd::nativeJSONMap(native));
        [client readPath:@"/saomd-api/v1/me" completion:^(NSDictionary *wallet,NSError *walletError){
          try{
            id n=wallet[@"diamonds"];
            if(walletError||![n isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)n)==CFBooleanGetTypeID()||
               [n doubleValue]<0||[n doubleValue]>INT32_MAX||[n doubleValue]!=[n longLongValue]){reply->fail();return;}
            // Original setter stores only the wallet and emits its change
            // event. Raw memory stores leave already-created labels stale.
            reinterpret_cast<void(*)(void *,std::int32_t)>(image+0x407734)(api,[n intValue]);
            reply->deliver(payload->asMap(),reinterpret_cast<saomd::ScoutListParser>(image+0x5c2c40));
          }catch(...){reply->fail();}
        }];
      }catch(...){reply->fail();}
    }];return true;
  }catch(...){return false;}
}
