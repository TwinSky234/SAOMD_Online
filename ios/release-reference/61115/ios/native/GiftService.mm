#import "../backend/SAOBackendClient.h"
#include "GiftDelivery.hpp"
#include "MenuRequestContext.hpp"

static long long giftNumber(NSDictionary *row, NSString *key, long long low, long long high) {
  id v=row[key];
  if (![v isKindOfClass:NSNumber.class] || CFGetTypeID((__bridge CFTypeRef)v)==CFBooleanGetTypeID() ||
      [v doubleValue]<low || [v doubleValue]>high || [v doubleValue]!=[v longLongValue])
    throw std::invalid_argument("Invalid Gift integer");
  return [v longLongValue];
}
// Called by the account-bound AccountMenuRuntime Gift Box driver hook.
// Its captured bool at+0x14 requests count-only mode when set. The original
// callback then updates the badge count without consuming any list records.
extern "C" bool sao_request_original_gift_page(SAOBackendClient *client, const void *container,
                                               std::uintptr_t image, std::int32_t page) noexcept {
  if (!client || !container || !image || !NSThread.isMainThread || page<0 || page>100000) return false;
  try {
    void *original=nullptr;
    std::memcpy(&original,static_cast<const unsigned char *>(container)+24,8);
    if (!original || *static_cast<void **>(original)!=reinterpret_cast<void *>(image+0x11ba448)) return false;
    auto mode=*(static_cast<const unsigned char *>(original)+0x14);
    if(mode>1)return false;
    bool countOnly=mode==1;
    auto callback=std::make_shared<saomd::GiftDelivery>(container,reinterpret_cast<void *>(image+0x11ba448));
    auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();
    auto current=SAOMenuRequestContext(client,image,api);if(!current)return false;
    [client readGiftPage:page completion:^(NSDictionary *reply, NSError *error) {
      try {
        if (!current() || error || ![reply[@"data"] isKindOfClass:NSArray.class] || [reply[@"data"] count]>100) { callback->fail(); return; }
        auto total=static_cast<std::int32_t>(giftNumber(reply,@"count",0,INT32_MAX));
        if(countOnly){callback->deliver({},total);return;}
        std::vector<saomd::GiftRow> rows;
        for (id r in reply[@"data"]) {
          if (![r isKindOfClass:NSDictionary.class]) throw std::invalid_argument("Invalid Gift record");
          rows.push_back({static_cast<std::uint32_t>(giftNumber(r,@"id",1,UINT32_MAX)),
            static_cast<std::uint32_t>(giftNumber(r,@"item_id",0,UINT32_MAX)),
            static_cast<std::uint32_t>(giftNumber(r,@"master_reason_id",1,UINT32_MAX)),
            static_cast<std::uint8_t>(giftNumber(r,@"type",1,UINT8_MAX)),
            static_cast<std::int32_t>(giftNumber(r,@"level",0,INT32_MAX)),
            static_cast<std::int32_t>(giftNumber(r,@"amount",1,INT32_MAX)),
            static_cast<std::int32_t>(giftNumber(r,@"expire_date",-1,INT32_MAX))});
        }
        callback->deliver(rows,total);
      } catch (...) { callback->fail(); }
    }];
    return true;
  } catch (...) { return false; }
}
