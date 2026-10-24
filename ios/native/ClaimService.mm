#import "../backend/SAOBackendClient.h"
#include "ClaimDelivery.hpp"
#include "ClaimData.hpp"
#include "NativeJSON.hpp"
#include <memory>

// Inactive until driver/account activation and the original claim-consumer
// wallet/popup validation pass. Backend commits are acknowledged only AFTER
// the original GameApi callback returns; a crash leaves the journal replayable.
extern "C" bool sao_request_original_claim(SAOBackendClient *client,const void *container,
    std::uintptr_t image,NSString *kind,NSArray *ids,bool all) noexcept {
  if(!client || !container || !image || !NSThread.isMainThread || ![ids isKindOfClass:NSArray.class])return false;
  std::uintptr_t callback=0,parser=0;
  if([kind isEqual:@"normal"]){callback=all?0x11bb2c8:0x11bb1b8;parser=all?0x5cc3b4:0x5cb484;}
  else if([kind isEqual:@"daily"]){callback=all?0x11bb4e8:0x11bb248;parser=all?0x5cc3b4:0x5cb484;}
  else if([kind isEqual:@"gifts"]){callback=0x11b9908;parser=0x5b549c;}
  else return false;
  try {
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
          if(error){delivery->fail();return;}
          NSDictionary *native=SAOClaimNativeData(reply,kind,selection,all);
          auto data=saomd::nativeJSONMap(native);
          if(!delivery->deliver(data.asMap(),reinterpret_cast<saomd::ClaimParser>(image+parser)))return;
          [client acknowledgePath:@"/saomd-missions/action" requestKey:reply[@"ios_request_key"]
            completion:^(NSDictionary *ack,NSError *ackError){
              // A failed acknowledgement stays on disk. Never issue a new
              // claim key here or retry a native callback in the same turn.
              (void)ack;(void)ackError;
            }];
        } catch (...) {delivery->fail();}
      }];
    return true;
  } catch (...) {return false;}
}
