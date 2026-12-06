#import "../backend/SAOBackendClient.h"
#include "CoopJoinDelivery.hpp"
#include "NativeJSON.hpp"
#include "NativeFormationData.hpp"
#include "CoopJoinService.hpp"
#include "CoopFreeCatalog.hpp"
#include "PhotonRuntime.h"
#import "../backend/SAOCoopContract.h"
#import "../backend/SAOCoopAbandon.h"
#include <memory>
namespace {
template<class T>T read(const void *p,std::size_t offset){T v;std::memcpy(&v,static_cast<const unsigned char *>(p)+offset,sizeof(v));return v;}
class CapturedJoin final {
  saomd::CoopJoinDelivery reply_;std::uintptr_t image_;const void *api_;std::uint64_t uid_;
  std::string previous_,room_;std::uint32_t previousSlot_,previousQuest_,quest_;std::uint8_t previousDifficulty_,difficulty_;
  SAOBackendClient *__strong client_;NSDictionary *__strong owner_;NSDictionary *__strong formation_;
  const void *previousParty_;BOOL(^__strong current_)(void);
public:
  CapturedJoin(SAOBackendClient *client,const void *container,std::uintptr_t image,bool byKey,
      const std::string &room,std::uint32_t quest,std::uint8_t difficulty,BOOL(^current)(void)):
    reply_(container,reinterpret_cast<void *>(image+(byKey?0x11b9e68:0x11b9d58))),image_(image),room_(room),quest_(quest),difficulty_(difficulty),client_(client),current_([current copy]){
    owner_=[[client existingPublicOwner:nil] copy];
    if(!owner_||!current_||!current_()||room.size()!=5||room.find_first_not_of("0123456789")!=std::string::npos||bool(quest)!=bool(difficulty))
      throw std::invalid_argument("Co-op join owner/selection unavailable");
    auto original=read<const void *>(container,24);api_=read<const void *>(original,8);
    if(!api_||reinterpret_cast<void *(*)()>(image+0x3fbe0c)()!=api_)throw std::invalid_argument("Co-op join API unavailable");
    uid_=read<std::uint64_t>(api_,0x80);
    if(uid_<100000000||uid_>INT32_MAX)throw std::invalid_argument("Join native owner not hydrated");
    previous_=*reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(api_)+0x5d0);
    previousSlot_=read<std::uint32_t>(api_,0x5e8);previousQuest_=read<std::uint32_t>(api_,0x5ec);previousDifficulty_=read<std::uint8_t>(api_,0x5f0);
    previousParty_=read<const void *>(api_,0xb8);formation_=[sao_read_original_formation_witness(image) copy];
    if(!formation_)throw std::invalid_argument("Co-op formation witness unavailable");
  }
  bool current(){
    return NSThread.isMainThread&&current_()&&[[client_ existingPublicOwner:nil]isEqual:owner_]&&
       reinterpret_cast<void *(*)()>(image_+0x3fbe0c)()==api_&&read<std::uint64_t>(api_,0x80)==uid_&&
       previous_==*reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(api_)+0x5d0)&&
       previousSlot_==read<std::uint32_t>(api_,0x5e8)&&previousQuest_==read<std::uint32_t>(api_,0x5ec)&&previousDifficulty_==read<std::uint8_t>(api_,0x5f0)&&
       read<const void *>(api_,0xb8)==previousParty_&&[sao_read_original_formation_witness(image_)isEqual:formation_];
  }
  void fail(){try{reply_.fail(current());}catch(...){}}
  bool accepted()const{return reply_.accepted();}
  bool identityMatches(NSDictionary *identity){return SAOValidMultiplayerIdentity(identity,owner_)&&SAOMultiplayerWireUserID(identity,owner_)==uid_;}
  void abandon(NSDictionary *reply,NSDictionary *request,NSDictionary *identity){
    if(reply_.accepted())return;
    NSDictionary *cleanup=SAOCoopAbandonRequest(request,reply,identity,owner_,[client_ existingPublicOwner:nil]);
    if(cleanup)[client_ requestCoopDirectory:cleanup completion:^(NSDictionary *,NSError *){}];
  }
  bool deliver(NSDictionary *response,const saomd::CoopJoinAdmission &admission){
    if(!current()||admission.room!=room_||(quest_&&admission.quest!=quest_)||(difficulty_&&static_cast<std::uint8_t>(admission.difficulty)!=difficulty_)||
       !saomd::originalCoopDifficulty(admission.quest,static_cast<std::uint8_t>(admission.difficulty)))return false;
    auto value=saomd::nativeJSONMap(response);
    // Runs the original RealDriver parser and original GameApi consumer. This
    // acknowledgement does NOT synthesize a Photon room-joined/ready event.
    return sao_prepare_guild_castle_formation(admission.quest)&&
      reply_.deliver(value.asMap(),admission,reinterpret_cast<saomd::CoopJoinParser>(image_+0x5b7c7c));
  }
};
}
// Inactive until the actual native driver dispatcher and room authority are
// wired. Capture BEFORE HTTP; current must verify that same request generation
// and native peer are still active. A reservation can acknowledge pending slot0,
// but never derive a positive slot from party_id or directory member count.
extern "C" void *sao_capture_original_coop_join(SAOBackendClient *client,const void *container,std::uintptr_t image,bool byRoomKey,
    const std::string *room,std::uint32_t quest,std::uint8_t difficulty,BOOL(^current)(void)) noexcept {
 if(!client||!container||!image||!room||!current||!NSThread.isMainThread)return nullptr;
 try{return new CapturedJoin(client,container,image,byRoomKey,*room,quest,difficulty,current);}catch(...){return nullptr;}
}
extern "C" bool sao_deliver_original_coop_join(void *handle,NSDictionary *response,const saomd::CoopJoinAdmission *admission) noexcept {
 if(!handle||!response||!admission||!NSThread.isMainThread)return false;
 try{return static_cast<CapturedJoin *>(handle)->deliver(response,*admission);}catch(...){return false;}
}
extern "C" void sao_release_original_coop_join(void *handle) noexcept {
 if(handle&&NSThread.isMainThread)delete static_cast<CapturedJoin *>(handle);
}
extern "C" bool sao_request_original_coop_join(SAOBackendClient *client,const void *container,
    std::uintptr_t image,bool byRoomKey,NSString *session,NSString *room,std::uint32_t quest,
    std::uint8_t nativeDifficulty,BOOL(^current)(void),SAOReply completion) noexcept {
 if(!client||!container||!image||!session||!room||!current||!completion||!NSThread.isMainThread)return false;
 NSDictionary *request=@{@"protocol":@1,@"client_build":@555,@"action":@"join",@"session_id":session,@"room_number":room,@"castle_support":@YES};
 if(!SAOValidCoopRequest(request))return false;
 try{
  const char *utf8=room.UTF8String;if(!utf8)return false;std::string selectedRoom(utf8);
  auto pending=std::shared_ptr<CapturedJoin>(new CapturedJoin(client,container,image,byRoomKey,selectedRoom,quest,nativeDifficulty,current),[](CapturedJoin *p){
   if(NSThread.isMainThread)delete p;else dispatch_async(dispatch_get_main_queue(),^{delete p;});
  });
  [client ensureMultiplayerIdentityWithCompletion:^(NSDictionary *identity,NSError *identityError){
   if(identityError||!pending->current()||!pending->identityMatches(identity)){pending->fail();completion(nil,identityError?:[NSError errorWithDomain:@"org.saomd.coop.join" code:1 userInfo:nil]);return;}
   [client requestCoopDirectory:request completion:^(NSDictionary *reply,NSError *error){
    BOOL applied=NO;
    if(!error&&SAOValidCoopReply(reply,request))try{
     NSDictionary *party=reply[@"party"];
     auto selectedQuest=[party[@"quest_id"]unsignedIntValue];
     auto selectedLevel=saomd::originalCoopLevelFromDirectory(selectedQuest,[party[@"native_difficulty"]unsignedIntValue],[party[@"difficulty"]unsignedIntValue]);
     if(selectedLevel&&(!quest||selectedQuest==quest)&&(!nativeDifficulty||selectedLevel==nativeDifficulty)){
      NSDictionary *response=@{@"data":@{@"room_name":room,@"slot_no":@0,@"quest_key":@(selectedQuest),@"quest_level":@(selectedLevel)}};
      saomd::CoopJoinAdmission selection{selectedRoom,0,selectedQuest,saomd::CoopDifficulty(selectedLevel)};
      applied=pending->deliver(response,selection);
     }
    }catch(...){applied=pending->accepted();}
    if(!applied){pending->fail();pending->abandon(reply,request,identity);}
    completion(applied?reply:nil,error?:(!applied?[NSError errorWithDomain:@"org.saomd.coop.join" code:2 userInfo:nil]:nil));
   }];
  }];return true;
 }catch(...){return false;}
}
