#import "../backend/SAOStartupCallbacks.h"
#import "../backend/SAOBackendClient.h"
#include "NameDelivery.hpp"
#include "NameService.hpp"
#include "ScoutRoster.hpp"
#include "StartupProfileImport.hpp"
#include <string>
#include <memory>
// Fresh-player success acknowledgement only. ownedProfile must come from the
// authenticated profile refresh AFTER a real saved-name response. This
// acknowledgement entry makes no HTTP request; the guarded action below saves
// and confirms the name first. A local UI value alone cannot acknowledge it.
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
namespace {
class CapturedName final {
  saomd::NameDelivery reply;std::uintptr_t image;const void *api,*user;
  std::string name,comment,previous,previousComment;
public:
  CapturedName(const void *container,std::uintptr_t base,bool allowEmpty,bool editProfile=false):reply(container,reinterpret_cast<void *>(base+0x11b8ab8)),image(base){
    auto original=saomd::scoutRead<const void *>(container,24);api=saomd::scoutRead<const void *>(original,8);
    if(!api||reinterpret_cast<void *(*)()>(base+0x3fbe0c)()!=api)throw std::invalid_argument("Name API owner unavailable");
    user=saomd::scoutRead<const void *>(api,0x60);
    if(!user&&(!allowEmpty||!saomd::emptyStartupProfile(api)))throw std::invalid_argument("Name native user unavailable");
    name=*reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(original)+0x10);
    comment=*reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(original)+0x28);
    if(user){
      previous=*reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(user)+8);
      previousComment=*reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(user)+0x20);
    }
    if(name.empty()||name.size()>128||name.find('\0')!=std::string::npos||
       comment.size()>256||comment.find('\0')!=std::string::npos||(!editProfile&&comment!=previousComment))
      throw std::invalid_argument("Name/comment context changed");
  }
  NSString *requested(){return [[NSString alloc]initWithBytes:name.data() length:name.size() encoding:NSUTF8StringEncoding];}
  NSString *expected(){return [[NSString alloc] initWithBytes:previous.data() length:previous.size() encoding:NSUTF8StringEncoding];}
  NSString *requestedComment(){return [[NSString alloc] initWithBytes:comment.data() length:comment.size() encoding:NSUTF8StringEncoding];}
  NSString *expectedComment(){return [[NSString alloc] initWithBytes:previousComment.data() length:previousComment.size() encoding:NSUTF8StringEncoding];}
  bool applySavedName(NSString *saved){
    if(!NSThread.isMainThread||![saved isEqual:requested()]||
      reinterpret_cast<void *(*)()>(image+0x3fbe0c)()!=api||saomd::scoutRead<const void *>(api,0x60)!=user||
      (user?(previous!=*reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(user)+8)||
       previousComment!=*reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(user)+0x20)):!saomd::emptyStartupProfile(api)))return false;
    if(!reply.acknowledgeSavedName(true))return false;
    // The original427d48 explicitly tolerates no UserInfo and dispatches the
    // same successful event with null data. Init names the player BEFORE the
    // first profile import. That later import hydrates the saved backend name.
    if(!user)return saomd::emptyStartupProfile(api);
    return name==*reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(user)+8)&&
      comment==*reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(user)+0x20);
  }
};
}
// Capture at the actual name DRIVER entry, before the original stack container
// expires. No native failure callback: the original also writes on false.
extern "C" bool sao_save_original_startup_name_guarded(SAOBackendClient *client,SAOStartupLedger *ledger,NSString *owner,
    const void *container,std::uintptr_t image,BOOL(^current)(void),void (^completion)(BOOL,NSError *)) noexcept {
  if(!client||!ledger||!owner||!container||!image||!current||!completion||!NSThread.isMainThread||!current())return false;
  NSDictionary *fresh=[ledger snapshotForOwner:owner];
  if(![fresh[@"phase"] isEqual:@"ACCOUNT_BOUND"]||![fresh[@"original_registration"][@"player_id"] isEqual:owner])return false;
  try{
    bool allowEmpty=[fresh[@"original_flow_revision"]isEqual:@1]&&[fresh[@"owner"]isEqual:owner];
    auto pending=std::shared_ptr<CapturedName>(new CapturedName(container,image,allowEmpty),[](CapturedName *p){
      if(NSThread.isMainThread)delete p;else dispatch_async(dispatch_get_main_queue(),^{delete p;});
    });
    NSString *name=pending->requested();if(!name)return false;
    [client saveFreshStartupName:name owner:owner ledger:ledger completion:^(NSDictionary *profile,NSError *error){
      BOOL applied=NO;
      if(!error&&current()&&[[client existingPublicOwner:nil][@"player_id"] isEqual:owner]&&
        [[ledger snapshotForOwner:owner][@"phase"] isEqual:@"ACCOUNT_BOUND"]){
        try{applied=[profile[@"player"][@"id"]isEqual:owner]&&pending->applySavedName(profile[@"player"][@"display_name"]);}catch(...){applied=NO;}
      }
      completion(applied,error?:(!applied?[NSError errorWithDomain:@"org.saomd.startup.name" code:1 userInfo:nil]:nil));
    }];return true;
  }catch(...){return false;}
}
extern "C" bool sao_save_original_startup_name(SAOBackendClient *client,SAOStartupLedger *ledger,NSString *owner,
    const void *container,std::uintptr_t image,void (^completion)(BOOL,NSError *)) noexcept {
  return sao_save_original_startup_name_guarded(client,ledger,owner,container,image,^BOOL{return YES;},completion);
}
extern "C" bool sao_save_original_established_name(SAOBackendClient *client,NSString *owner,
    const void *container,std::uintptr_t image,BOOL(^current)(void),void(^completion)(BOOL)) noexcept {
  if(!client||!owner||!container||!image||!current||!completion||!NSThread.isMainThread||!current())return false;
  try{
    auto pending=std::shared_ptr<CapturedName>(new CapturedName(container,image,false,true),[](CapturedName *p){
      if(NSThread.isMainThread)delete p;else dispatch_async(dispatch_get_main_queue(),^{delete p;});
    });
    NSString *name=pending->requested(),*previous=pending->expected();
    NSString *comment=pending->requestedComment(),*previousComment=pending->expectedComment();
    if(!name||!previous.length||!comment||!previousComment)return false;
    [client saveEstablishedName:name expectedName:previous comment:comment expectedComment:previousComment owner:owner completion:^(NSDictionary *receipt,NSError *error){
      if(!current()||![[client existingPublicOwner:nil][@"player_id"]isEqual:owner]){completion(NO);return;}
      BOOL applied=NO;
      try{applied=!error&&pending->applySavedName(receipt[@"display_name"]);}catch(...){}
      if(!applied)sao_report_original_established_name_failure(image);
      completion(applied);
    }];
    return true;
  }catch(...){return false;}
}
extern "C" void sao_report_original_established_name_failure(std::uintptr_t image) noexcept {
  try{
    auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();
    auto user=api?saomd::scoutRead<const void *>(api,0x60):nullptr;
    if(!user)return;
    // Emit the native error event directly. The original reply object writes
    // both strings even when its success flag is false.
    const std::string event="GameApiEvent::editUserInformation",message;
    reinterpret_cast<void(*)(void *,const std::string &,const void *,bool,bool,const std::string &,std::int32_t)>(image+0x4026a4)(api,event,user,false,false,message,500);
  }catch(...){}
}
