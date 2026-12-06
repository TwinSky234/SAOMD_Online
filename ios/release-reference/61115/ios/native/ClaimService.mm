#include "ClaimService.h"
#include "NativeOwnedSaveData.hpp"
#include "NativeEquipmentData.hpp"
#include "NativeUserInfo.hpp"
#import "../backend/SAOClaimNativeJournal.h"
#import "../backend/SAORequestContract.h"
#include "ClaimDelivery.hpp"
#include "ClaimData.hpp"
#include "NativeJSON.hpp"
#include "ScoutRoster.hpp"
#include <memory>
namespace {bool applyingClaim=false;struct ClaimOperation {ClaimOperation(){if(applyingClaim)throw std::runtime_error("Native claim reentered");applyingClaim=true;}~ClaimOperation(){applyingClaim=false;}};}

// Inactive until driver/account activation and the original claim-consumer
// wallet/popup/restart validation pass. ACK requires the original callback
// and native balance readback; unresolved receipts stay in the saved journal.
extern "C" bool sao_request_original_claim(SAOBackendClient *client,const void *container,
    std::uintptr_t image,NSString *kind,NSArray *ids,bool all,BOOL(^current)(void),BOOL(^resumeUI)(NSDictionary *receipt)) noexcept {
  if(!NSThread.isMainThread || applyingClaim || !client || !container || !image || !current || ![ids isKindOfClass:NSArray.class])return false;
  std::uintptr_t callback=0,parser=0;
  if([kind isEqual:@"normal"]){callback=all?0x11bb2c8:0x11bb1b8;parser=all?0x5cc3b4:0x5cb484;}
  else if([kind isEqual:@"daily"]){callback=all?0x11bb4e8:0x11bb248;parser=all?0x5cc3b4:0x5cb484;}
  else if([kind isEqual:@"gifts"]){callback=0x11b9908;parser=0x5b549c;}
  else return false;
  try {
    kind=[kind copy];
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
    BOOL giftClaim=[kind isEqual:@"gifts"];
    NSDictionary *(^witness)(BOOL,BOOL)=^NSDictionary *(BOOL col,BOOL gear){
      NSDictionary *native=sao_read_original_claim_witness(image);
      if(!native||(!col&&!gear))return native;
      NSMutableDictionary *state=[native mutableCopy];
      if(col){
       auto number=reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74);
       state[@"gold"]=@(number(static_cast<const unsigned char *>(user)+0xc0));
      }
      if(gear){
       NSDictionary *equipment=sao_read_original_equipment_witness(image);
       if(![equipment[@"native_owner"]isEqual:state[@"native_owner"]])return nil;
       state[@"equipment"]=equipment[@"records"];
      }
      return state;
    };
    auto observed=witness(giftClaim,giftClaim);
    NSDictionary *before=SAOClaimWitness(observed?:witness(giftClaim,NO));
    NSString *support=NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory,NSUserDomainMask,YES).firstObject;if(!support)return false;
    support=[NSURL fileURLWithPath:support isDirectory:YES].URLByResolvingSymlinksInPath.path;
    auto journal=[[SAOClaimNativeJournal alloc]initWithDirectory:[NSURL fileURLWithPath:[support stringByAppendingPathComponent:@"SAOMDNativeClaimIntents"] isDirectory:YES]];
    BOOL(^resume)(NSDictionary *)=[resumeUI copy];
    auto delivery=std::make_shared<saomd::ClaimDelivery>(container,reinterpret_cast<void *>(image+callback));
    // Snapshot Objective-C selection before crossing the asynchronous boundary.
    NSData *encoded=[NSJSONSerialization dataWithJSONObject:ids options:0 error:nil];
    if(!encoded || encoded.length>2048)return false;
    NSArray *selection=[NSJSONSerialization JSONObjectWithData:encoded options:0 error:nil];
    if(!all && selection.count!=1)return false;
    NSMutableDictionary *request=[@{@"version":@1,@"build":@555,@"operation":@"claim",@"kind":kind,@"ids":selection}mutableCopy];
    if(giftClaim&&before[@"equipment"]){
      auto capacity=reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74)(static_cast<const unsigned char *>(user)+0x98);
      NSArray *gear=before[@"equipment"];
      if(capacity>=1&&capacity<=10000&&static_cast<NSUInteger>(capacity)>=gear.count)
       request[@"equipment"]=@{@"count":@(gear.count),@"capacity":@(capacity),@"max_id":gear.lastObject[@"id"]?:@0};
    }
    if(!SAOValidMutation(@"/saomd-missions/action",request))return false;
    if([kind isEqual:@"gifts"]){
      auto first=saomd::scoutRead<std::uintptr_t>(original,0x10),last=saomd::scoutRead<std::uintptr_t>(original,0x18),cap=saomd::scoutRead<std::uintptr_t>(original,0x20);
      if((!first&&(last||cap))||(first&&(first%4||last%4||cap%4||last<first||cap<last))||(last-first)/4!=selection.count)return false;
      for(NSUInteger i=0;i<selection.count;++i)if(saomd::scoutRead<std::uint32_t>(reinterpret_cast<const void *>(first),i*4)!=[selection[i]unsignedIntValue])return false;
    }else if(!all&&saomd::scoutRead<std::uint32_t>(original,0x10)!=[selection[0]unsignedIntValue])return false;
    [client mutatePath:@"/saomd-missions/action" body:request expectedScope:@"registered-mission-gift-reply"
      completion:^(NSDictionary *reply,NSError *error){
        try {
          if(!sameContext()){delivery->fail();return;}
          if(error){delivery->fail();return;}
          ClaimOperation operation;
          NSDictionary *native=SAOClaimNativeData(reply,kind,selection,all);
          NSDictionary *rewards=[kind isEqual:@"gifts"]?native:native[@"received_rewards"];
          // Missing original title masters must not reach native UI consumers.
          if([rewards[@"title"]count]){auto master=reinterpret_cast<void *(*)()>(image+0x66409c)();if(!master){delivery->fail();return;}
            for(NSDictionary *title in rewards[@"title"])if(!reinterpret_cast<void *(*)(void *,std::uint32_t)>(image+0xb65c)(master,[title[@"master_title_id"]unsignedIntValue])){delivery->fail();return;}}
          const bool emptyReceipt=![reply[@"ids"]count]&&![reply[@"received_diamonds"]unsignedIntegerValue]&&
             ![rewards[@"item"]count]&&![rewards[@"title"]count]&&!rewards[@"equipment"]&&!rewards[@"gold"];
          if(emptyReceipt&&(giftClaim||all)){
           auto data=saomd::nativeJSONMap(native);
           if(delivery->deliver(data.asMap(),reinterpret_cast<saomd::ClaimParser>(image+parser))&&sameContext())
            [client acknowledgePath:@"/saomd-missions/action" requestKey:reply[@"ios_request_key"] completion:^(NSDictionary *,NSError *){}];
           return;
          }
          BOOL hasGear=rewards[@"equipment"]!=nil;
          if(hasGear){
           auto master=reinterpret_cast<void *(*)()>(image+0x66409c)();if(!master){delivery->fail();return;}
           auto find=reinterpret_cast<void *(*)(void *,std::uint32_t)>(image+0xca94);
           for(NSDictionary *row in rewards[@"equipment"])
            if(!find(master,[row[@"master_equipment_id"]unsignedIntValue])){delivery->fail();return;}
          }
          BOOL hasCol=rewards[@"gold"]!=nil;
          NSMutableDictionary *initial=[before mutableCopy];
          if(!hasCol)[initial removeObjectForKey:@"gold"];
          if(!hasGear)[initial removeObjectForKey:@"equipment"];
          NSError *journalError=nil;
          NSDictionary *intent=[journal prepareOwner:owner[@"player_id"] key:reply[@"ios_request_key"] kind:kind selection:selection all:all receipt:reply before:initial error:&journalError];
          if(!intent||!sameContext()){delivery->fail();return;}
          NSString *decision=[journal decision:intent observed:witness(hasCol,hasGear) error:&journalError];
          if(!decision){delivery->fail();return;}
          if([decision isEqual:@"apply"]){
            auto data=saomd::nativeJSONMap(native);
            if(!delivery->deliver(data.asMap(),reinterpret_cast<saomd::ClaimParser>(image+parser)))return;
          }else{
            // Native resources/statuses already match the saved expected state.
            // The separate UI-only continuation must not apply rewards again.
            if(!resume||!resume(reply)){
             delivery->fail();
             if(giftClaim&&!hasGear)return;
            }
          }
          if(!sameContext()||![[journal decision:intent observed:witness(hasCol,hasGear) error:&journalError]isEqual:@"confirm"])return;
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
