#import "../backend/SAOStartupCallbacks.h"
#include "StartupDelivery.hpp"
#include "StartupService.hpp"
#include "ScoutRoster.hpp"
#import "../backend/SAOFreshEnrollment.h"
#include <memory>
// No registration request or native save access originates here. The startup
// coordinator must first finish fresh enrollment/resource/ownership checks.
extern "C" int sao_ack_original_registration(SAOStartupLedger *ledger,NSString *owner,
    NSDictionary *registered,const void *container,std::uintptr_t image) noexcept {
  if(!ledger||!container||!image||!NSThread.isMainThread||![ledger snapshotForOwner:owner])return 0;
  try{
    saomd::RegistrationDelivery callback(container,reinterpret_cast<void *>(image+0x11b8818));
    NSError *error=nil;bool saved=[ledger recordOriginalRegistration:registered owner:owner error:&error];
    callback.complete(saved);return saved?1:-1;
  }catch(...){return 0;}
}
extern "C" bool sao_register_original_fresh_player(SAOBackendClient *client,SAOStartupLedger *ledger,
    const void *container,std::uintptr_t image,BOOL(^current)(void),SAOReply completion) noexcept {
  if(!client||!ledger||!container||!image||!current||!completion||!NSThread.isMainThread)return false;
  try{
    NSDictionary *state=[ledger freshRegistrationState];NSString *enrollment=[state[@"enrollment"] copy];
    BOOL transferred=[state[@"device_transfer"]isEqual:@YES]&&
      [[client existingPublicOwner:nil]isEqual:state[@"original_registration"]];
    if(!enrollment||([state[@"phase"]isEqual:@"COMPLETE"]&&!transferred)||!current())return false;
    auto reply=std::shared_ptr<saomd::RegistrationDelivery>(new saomd::RegistrationDelivery(container,reinterpret_cast<void *>(image+0x11b8818)),[](saomd::RegistrationDelivery *p){
      if(NSThread.isMainThread)delete p;else dispatch_async(dispatch_get_main_queue(),^{delete p;});
    });
    auto original=saomd::scoutRead<const void *>(container,24);auto api=saomd::scoutRead<const void *>(original,8);
    if(!api||reinterpret_cast<void *(*)()>(image+0x3fbe0c)()!=api)return false;
    auto uid=saomd::scoutRead<std::uint64_t>(api,0x80);
    [client registerFreshPlayerWithLedger:ledger completion:^(NSDictionary *registered,NSError *error){
      BOOL live=NSThread.isMainThread&&current()&&reinterpret_cast<void *(*)()>(image+0x3fbe0c)()==api&&
        saomd::scoutRead<std::uint64_t>(api,0x80)==uid&&[[ledger freshRegistrationState][@"enrollment"] isEqual:enrollment];
      NSString *owner=registered[@"player_id"];NSError *failure=error;
      if(!failure&&live&&[[client existingPublicOwner:nil][@"player_id"] isEqual:owner]&&
         [ledger recordOriginalRegistration:registered owner:owner error:&failure]){
        BOOL delivered=NO;
        try{delivered=reply->settle(true,true);}catch(...){/* Retain the saved account on callback failure. */}
        if(delivered){completion(registered,nil);return;}
      }
      // A real transport/persistence failure must release the original loading
      // UI through its failure branch. That branch emits the native error
      // event without setting register_user. No backend text/token is passed.
      // If success already entered the callback and threw, settle is a no-op.
      try{reply->settle(false,live);}catch(...){/* Never replay a throwing callback. */}
      completion(nil,failure?:[NSError errorWithDomain:@"org.saomd.startup.registration" code:1 userInfo:nil]);
    }];return true;
  }catch(...){return false;}
}
