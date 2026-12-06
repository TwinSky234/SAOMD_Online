#include "CoopPartyService.hpp"
#include "CoopPartyDelivery.hpp"
#include "NativeJSON.hpp"
#include "NativeFormationData.hpp"
#include "ScoutRoster.hpp"
#include "PhotonRuntime.h"
#import "../backend/SAOCoopContract.h"
#import "../backend/SAOCoopAbandon.h"
#include <memory>
namespace {
class HostAction final {
  saomd::CoopPartyDelivery callback_;SAOBackendClient *__strong client_;
  NSDictionary *__strong owner_;NSDictionary *__strong formation_;BOOL(^__strong current_)(void);
  std::uintptr_t image_;const void *api_;std::uint64_t local_;
  NSString *__strong room_;std::uint32_t quest_;std::uint8_t difficulty_,nativeDifficulty_;
  saomd::CoopCreateSelection selection_;
public:
  HostAction(SAOBackendClient *client,const void *container,std::uintptr_t image,NSString *room,
      std::uint32_t quest,std::uint8_t difficulty,std::uint8_t nativeDifficulty,const saomd::CoopCreateSelection &selection,BOOL(^current)(void)):
    callback_(container,reinterpret_cast<void *>(image+0x11b9998)),client_(client),current_([current copy]),
    image_(image),room_([room copy]),quest_(quest),difficulty_(difficulty),nativeDifficulty_(nativeDifficulty),selection_(selection){
    if(selection.quest!=quest||selection.level!=nativeDifficulty||selection.difficulty!=difficulty)throw std::invalid_argument("Original create selection mismatch");
    if(![[NSString alloc]initWithBytes:selection.comment.data() length:selection.comment.size() encoding:NSUTF8StringEncoding]||
       ![[NSString alloc]initWithBytes:selection.assets.data() length:selection.assets.size() encoding:NSUTF8StringEncoding])throw std::invalid_argument("Original create text is not UTF8");
    owner_=[[client existingPublicOwner:nil] copy];
    auto original=saomd::scoutRead<const void *>(container,24);api_=saomd::scoutRead<const void *>(original,8);
    if(!owner_||!api_||!current_()||reinterpret_cast<void *(*)()>(image+0x3fbe0c)()!=api_||
      saomd::scoutRead<const void *>(api_,0xb8))throw std::invalid_argument("Original create Party context unavailable");
    local_=saomd::scoutRead<std::uint64_t>(api_,0x80);
    if(local_<100000000||local_>INT32_MAX||!quest||quest>INT32_MAX||!difficulty||!nativeDifficulty)
      throw std::invalid_argument("Original create Party identity unavailable");
    formation_=[sao_read_original_formation_witness(image) copy];if(!formation_)throw std::invalid_argument("Formation witness unavailable");
  }
  bool current(){
    return NSThread.isMainThread&&current_()&&[[client_ existingPublicOwner:nil]isEqual:owner_]&&
      reinterpret_cast<void *(*)()>(image_+0x3fbe0c)()==api_&&saomd::scoutRead<std::uint64_t>(api_,0x80)==local_&&
      !saomd::scoutRead<const void *>(api_,0xb8)&&[sao_read_original_formation_witness(image_)isEqual:formation_];
  }
  void fail(){try{callback_.fail(current());}catch(...){/* No callback replay. */}}
  bool transferred()const{return callback_.transferred();}
  void abandon(NSDictionary *reply,NSDictionary *request,NSDictionary *identity){
    if(callback_.transferred())return; // A throwing scene may already own Party.
    NSDictionary *cleanup=SAOCoopAbandonRequest(request,reply,identity,owner_,[client_ existingPublicOwner:nil]);
    if(cleanup)[client_ requestCoopDirectory:cleanup completion:^(NSDictionary *,NSError *){}];
  }
  bool deliver(NSDictionary *reply,NSDictionary *request,NSDictionary *identity){
    if(!current()||!SAOValidMultiplayerIdentity(identity,owner_)||SAOMultiplayerWireUserID(identity,owner_)!=local_||!SAOValidCoopReply(reply,request))return false;
    NSDictionary *party=reply[@"party"];
    if(![party[@"host_user_id"]isEqual:identity[@"native_user_id"]]||![party[@"room_number"]isEqual:room_]||
      [party[@"quest_id"]unsignedIntValue]!=quest_||[party[@"difficulty"]unsignedIntValue]!=difficulty_||
      [party[@"native_difficulty"]unsignedIntValue]!=saomd::directoryCoopLevel(quest_,nativeDifficulty_))return false;
    // Same reconstructed open-host record used by the working Android path.
    // Build609's own constructor initializes status1 too. No server reservation
    // is represented as a native admitted guest or an assigned slot.
    NSDictionary *record=@{@"id":@([room_ intValue]),@"user_id":@(local_),@"room_name":@"",@"room_key":room_,
      @"status":@1,@"quest_key":@(quest_),@"quest_level":@(nativeDifficulty_),@"assets_version":@(selection_.assets.c_str()),
      @"user_slot1":@(local_),@"user_slot2":@0,@"user_slot3":@0,
      @"user_slot1_lock":@(selection_.locks[0]),@"user_slot2_lock":@(selection_.locks[1]),@"user_slot3_lock":@(selection_.locks[2]),
      @"comment":@(selection_.comment.c_str()),@"master_event_id":@(selection_.event)};
    auto map=saomd::nativeJSONMap(@{@"data":record});
    auto accepted=[&](const void *native){
      if(!current()||saomd::scoutRead<std::uintptr_t>(native,0)!=image_+0x11b7ad0||
        saomd::scoutRead<std::uint32_t>(native,0x20)!=[room_ intValue]||
        saomd::scoutRead<std::uint64_t>(native,0x28)!=local_||saomd::scoutRead<std::uint8_t>(native,0x30)!=1||
        saomd::scoutRead<std::uint32_t>(native,0x80)!=quest_||saomd::scoutRead<std::uint8_t>(native,0x84)!=nativeDifficulty_||
        saomd::scoutRead<std::uint64_t>(native,0xa0)!=local_||saomd::scoutRead<std::uint64_t>(native,0xa8)||
        saomd::scoutRead<std::uint64_t>(native,0xb0))return false;
      return *reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(native)+0x50)==room_.UTF8String&&
        sao_prepare_guild_castle_formation(quest_);
    };
    auto destroy=[&](void *native){
      // Original GameApi::clearCooperativeParty inlines Party destruction. Give
      // it a private holder so it cannot clear any live API/account object.
      alignas(8) unsigned char holder[0xc0]{};std::memcpy(holder+0xb8,&native,8);
      reinterpret_cast<void (*)(void *)>(image_+0x402528)(holder);
    };
    return callback_.deliver(map.asMap(),reinterpret_cast<saomd::CoopPartyParser>(image_+0x5b5af4),accepted,destroy);
  }
};
}
extern "C" bool sao_request_original_host_party(SAOBackendClient *client,const void *container,
    std::uintptr_t image,NSString *session,NSString *room,std::uint32_t quest,
    std::uint8_t difficulty,std::uint8_t nativeDifficulty,const saomd::CoopCreateSelection *selection,BOOL(^current)(void),SAOReply completion) noexcept {
  if(!client||!container||!image||!session||!room||!selection||!current||!completion||!NSThread.isMainThread)return false;
  NSDictionary *request=@{@"protocol":@1,@"client_build":@555,@"action":@"publish",@"session_id":session,
    @"room_number":room,@"quest_id":@(quest),@"difficulty":@(difficulty),@"native_difficulty":@(saomd::directoryCoopLevel(quest,nativeDifficulty)),@"castle_support":@YES};
  if(!SAOValidCoopRequest(request))return false;
  try{
    auto action=std::shared_ptr<HostAction>(new HostAction(client,container,image,room,quest,difficulty,nativeDifficulty,*selection,current),[](HostAction *p){
      if(NSThread.isMainThread)delete p;else dispatch_async(dispatch_get_main_queue(),^{delete p;});
    });
    [client ensureMultiplayerIdentityWithCompletion:^(NSDictionary *identity,NSError *error){
      if(error||!action->current()){action->fail();completion(nil,error?:[NSError errorWithDomain:@"org.saomd.coop.host" code:1 userInfo:nil]);return;}
      [client requestCoopDirectory:request completion:^(NSDictionary *reply,NSError *failure){
        BOOL applied=NO;if(!failure)try{applied=action->deliver(reply,request,identity);}catch(...){applied=action->transferred();}
        if(!applied){action->fail();action->abandon(reply,request,identity);}
        completion(applied?reply:nil,failure?:(!applied?[NSError errorWithDomain:@"org.saomd.coop.host" code:2 userInfo:nil]:nil));
      }];
    }];return true;
  }catch(...){return false;}
}
