#import "../backend/SAOStartupCallbacks.h"
#include "StartupDelivery.hpp"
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
