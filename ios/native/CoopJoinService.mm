#import "../backend/SAOBackendClient.h"
#include "CoopJoinDelivery.hpp"
#include "NativeJSON.hpp"
#include <memory>
namespace {
template<class T>T read(const void *p,std::size_t offset){T v;std::memcpy(&v,static_cast<const unsigned char *>(p)+offset,sizeof(v));return v;}
class CapturedJoin final {
  saomd::CoopJoinDelivery reply_;std::uintptr_t image_;const void *api_;std::uint64_t uid_;
  std::string previous_,room_;std::uint32_t previousSlot_,previousQuest_,quest_;std::uint8_t previousDifficulty_,difficulty_;
  SAOBackendClient *__strong client_;NSDictionary *__strong owner_;BOOL(^__strong current_)(void);
public:
  CapturedJoin(SAOBackendClient *client,const void *container,std::uintptr_t image,bool byKey,
      const std::string &room,std::uint32_t quest,std::uint8_t difficulty,BOOL(^current)(void)):
    reply_(container,reinterpret_cast<void *>(image+(byKey?0x11b9e68:0x11b9d58))),image_(image),room_(room),quest_(quest),difficulty_(difficulty),client_(client),current_([current copy]){
    owner_=[[client existingPublicOwner:nil] copy];
    if(!owner_||!current_||!current_()||room.size()!=5||room.find_first_not_of("0123456789")!=std::string::npos||!quest||!difficulty)
      throw std::invalid_argument("Co-op join owner/selection unavailable");
    auto original=read<const void *>(container,24);api_=read<const void *>(original,8);
    if(!api_||reinterpret_cast<void *(*)()>(image+0x3fbe0c)()!=api_)throw std::invalid_argument("Co-op join API unavailable");
    uid_=read<std::uint64_t>(api_,0x80);
    previous_=*reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(api_)+0x5d0);
    previousSlot_=read<std::uint32_t>(api_,0x5e8);previousQuest_=read<std::uint32_t>(api_,0x5ec);previousDifficulty_=read<std::uint8_t>(api_,0x5f0);
  }
  bool deliver(NSDictionary *response,const saomd::CoopJoinAdmission &admission){
    if(!NSThread.isMainThread||!current_()||![[client_ existingPublicOwner:nil]isEqual:owner_]||
       reinterpret_cast<void *(*)()>(image_+0x3fbe0c)()!=api_||read<std::uint64_t>(api_,0x80)!=uid_||
       previous_!=*reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(api_)+0x5d0)||
       previousSlot_!=read<std::uint32_t>(api_,0x5e8)||previousQuest_!=read<std::uint32_t>(api_,0x5ec)||previousDifficulty_!=read<std::uint8_t>(api_,0x5f0)||
       admission.room!=room_||admission.quest!=quest_||static_cast<std::uint8_t>(admission.difficulty)!=difficulty_)return false;
    auto value=saomd::nativeJSONMap(response);
    // Runs the original RealDriver parser and original GameApi consumer. This
    // acknowledgement does NOT synthesize a Photon room-joined/ready event.
    return reply_.deliver(value.asMap(),admission,reinterpret_cast<saomd::CoopJoinParser>(image_+0x5b7c7c));
  }
};
}
// Inactive until the actual native driver dispatcher and room authority are
// wired. Capture BEFORE HTTP; current must verify that same request generation
// and native peer are still active. Never derive admission.slot from party_id,
// member count or a directory reservation.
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
