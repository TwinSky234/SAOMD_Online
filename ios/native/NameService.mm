#import "../backend/SAOStartupCallbacks.h"
#include "NameDelivery.hpp"
#include "ScoutRoster.hpp"
#include <string>
// Fresh-player success acknowledgement only. ownedProfile must come from the
// authenticated profile refresh AFTER a real saved-name response. There is no
// username mutation endpoint/HTTP call implemented here; a local UI value alone
// cannot acknowledge the name or change an existing player's profile.
extern "C" bool sao_ack_original_saved_name(SAOStartupLedger *ledger,NSString *owner,
    NSDictionary *ownedProfile,const void *container,std::uintptr_t image) noexcept {
  if(!ledger||!owner||!container||!image||!NSThread.isMainThread)return false;
  try{
    NSDictionary *fresh=[ledger snapshotForOwner:owner];
    if(![fresh[@"phase"] isEqual:@"ACCOUNT_BOUND"]||
       ![fresh[@"original_registration"][@"player_id"] isEqual:owner]||
       ![ownedProfile isKindOfClass:NSDictionary.class]||
       ![ownedProfile[@"player"] isKindOfClass:NSDictionary.class]||
       ![ownedProfile[@"scope"] isEqual:@"registered-owned-profile"]||
       ![ownedProfile[@"player"][@"id"] isEqual:owner])return false;
    saomd::NameDelivery reply(container,reinterpret_cast<void *>(image+0x11b8ab8));
    const void *original=saomd::scoutRead<const void *>(container,24);
    auto api=saomd::scoutRead<const void *>(original,8);
    if(!api||reinterpret_cast<void *(*)()>(image+0x3fbe0c)()!=api)return false;
    auto user=saomd::scoutRead<const void *>(api,0x60);if(!user)return false;
    // Clone retains its captured name/comment. Read these verified Darwin
    // strings only while the original callback container is still alive.
    const auto &name=*reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(original)+0x10);
    const auto &comment=*reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(original)+0x28);
    if(name.empty()||name.size()>128||name.find('\0')!=std::string::npos)return false;
    NSString *requested=[[NSString alloc] initWithBytes:name.data() length:name.size() encoding:NSUTF8StringEncoding];
    if(!requested||![ownedProfile[@"player"][@"display_name"] isEqual:requested])return false;
    // Startup naming must not replace the player's existing comment.
    if(comment!=*reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(user)+0x20))return false;
    if(!reply.acknowledgeSavedName(true))return false;
    return name==*reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(user)+8);
  }catch(...){return false;}
}
