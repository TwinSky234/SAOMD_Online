#include "ClaimService.h"
#include "NativeOwnedSaveData.hpp"
#include "ClaimDelivery.hpp"
#include "ClaimData.hpp"
#include "NativeJSON.hpp"
#include <memory>

// Inactive until driver/account activation and the original claim-consumer
// wallet/popup/restart validation pass. ACK requires the original callback
// and native balance readback; unresolved receipts stay in the saved journal.
extern "C" bool sao_request_original_claim(SAOBackendClient *client,const void *container,
    std::uintptr_t image,NSString *kind,NSArray *ids,bool all,BOOL(^current)(void)) noexcept {
  if(!client || !container || !image || !current || !NSThread.isMainThread || ![ids isKindOfClass:NSArray.class])return false;
  std::uintptr_t callback=0,parser=0;
  if([kind isEqual:@"normal"]){callback=all?0x11bb2c8:0x11bb1b8;parser=all?0x5cc3b4:0x5cb484;}
  else if([kind isEqual:@"daily"]){callback=all?0x11bb4e8:0x11bb248;parser=all?0x5cc3b4:0x5cb484;}
  else if([kind isEqual:@"gifts"]){callback=0x11b9908;parser=0x5b549c;}
  else return false;
  try {
    NSDictionary *owner=[[client existingPublicOwner:nil]copy];BOOL(^active)(void)=[current copy];
    if(!owner||!active())return false;
    const void *original=nullptr,*api=nullptr,*user=nullptr;
    std::memcpy(&original,static_cast<const unsigned char *>(container)+24,8);if(!original)return false;
    std::memcpy(&api,static_cast<const unsigned char *>(original)+8,8);
    if(!api||reinterpret_cast<void *(*)()>(image+0x3fbe0c)()!=api)return false;
    std::memcpy(&user,static_cast<const unsigned char *>(api)+0x60,8);if(!user)return false;
    std::uint64_t nativeOwner=0;std::uint32_t formation=0;
    std::memcpy(&nativeOwner,static_cast<const unsigned char *>(api)+0x80,8);std::memcpy(&formation,static_cast<const unsigned char *>(user)+0x90,4);
    std::uint64_t profileOwner=0;std::memcpy(&profileOwner,user,8);
    if(!formation||profileOwner!=nativeOwner)return false;
    BOOL(^sameContext)(void)=^BOOL{
      if(!NSThread.isMainThread||!active()||![[client existingPublicOwner:nil]isEqual:owner]||reinterpret_cast<void *(*)()>(image+0x3fbe0c)()!=api)return NO;
      const void *nowUser=nullptr;std::uint64_t nowOwner=0;std::uint32_t selected=0;
      std::memcpy(&nowUser,static_cast<const unsigned char *>(api)+0x60,8);if(nowUser!=user)return NO;
      std::memcpy(&nowOwner,static_cast<const unsigned char *>(api)+0x80,8);std::memcpy(&selected,static_cast<const unsigned char *>(user)+0x90,4);
      return nowOwner==nativeOwner&&selected==formation;
    };
    auto delivery=std::make_shared<saomd::ClaimDelivery>(container,reinterpret_cast<void *>(image+callback));
    // Snapshot Objective-C selection before crossing the asynchronous boundary.
    NSData *encoded=[NSJSONSerialization dataWithJSONObject:ids options:0 error:nil];
    if(!encoded || encoded.length>2048)return false;
    NSArray *selection=[NSJSONSerialization JSONObjectWithData:encoded options:0 error:nil];
    if(!all && selection.count!=1)return false;
    NSDictionary *request=@{@"version":@1,@"build":@555,@"operation":@"claim",@"kind":kind,@"ids":selection};
    [client mutatePath:@"/saomd-missions/action" body:request expectedScope:@"registered-mission-gift-reply"
      completion:^(NSDictionary *reply,NSError *error){
        try {
          if(!sameContext())return;
          if(error){delivery->fail();return;}
          NSDictionary *native=SAOClaimNativeData(reply,kind,selection,all);
          auto data=saomd::nativeJSONMap(native);
          if(!delivery->deliver(data.asMap(),reinterpret_cast<saomd::ClaimParser>(image+parser)))return;
          // A parser/consumer returning is not sufficient evidence of delivery.
          // Original409d80 updates positive wallet balances; read back instead
          // of acknowledging a zero/partial application or changed owner.
          if(!sameContext())return;
          NSDictionary *observed=sao_read_original_inventory_witness(image);
          if(!observed||![observed[@"diamonds"]isEqual:reply[@"ios_authoritative_diamonds"]])return;
          NSMutableDictionary *amounts=[NSMutableDictionary dictionary];for(NSDictionary *item in observed[@"items"])amounts[item[@"master_item_id"]]=item[@"amount"];
          for(NSDictionary *item in reply[@"ios_authoritative_items"])if(![amounts[item[@"master_item_id"]]isEqual:item[@"amount"]])return;
          // Title application/restart reconciliation is not yet proven. Retain
          // that receipt pending rather than treating a callback return as ACK.
          if([reply[@"current"][@"title"]count])return;
          [client acknowledgePath:@"/saomd-missions/action" requestKey:reply[@"ios_request_key"]
            completion:^(NSDictionary *ack,NSError *ackError){
              // A failed acknowledgement stays on disk. Never issue a new
              // claim key here or retry a native callback in the same turn.
              (void)ack;(void)ackError;
            }];
        } catch (...) {if(sameContext())delivery->fail();}
      }];
    return true;
  } catch (...) {return false;}
}
