#pragma once
#include "NativeCallback.hpp"
#include "NativeValue.hpp"
#include <functional>
namespace saomd {
// The original DifficultyLevel is one byte, not an Android-sized enum.
enum class CoopDifficulty:std::uint8_t {};
struct CoopJoinHTTPClosure {
  void *unused=nullptr,*driver=nullptr;
  std::function<void(std::string *,std::int32_t,std::uint32_t,CoopDifficulty,bool,std::int32_t)> completion;
};
static_assert(sizeof(CoopJoinHTTPClosure)==48);
static_assert(offsetof(CoopJoinHTTPClosure,completion)==16);
using CoopJoinParser=void(*)(void *,void *,const NativeValueMap *,const std::int32_t *);
struct CoopJoinAdmission {
  std::string room;std::int32_t slot;std::uint32_t quest;CoopDifficulty difficulty;
};
// Captured at the original join DRIVER entry, not after asynchronous transport.
// Positive slots must come from room authority. Slot0 is the original native
// pending state: it acknowledges the selected room so the SDK can join it, but
// does NOT admit a member or assign a slot. The host still assigns slots1..3.
class CoopJoinDelivery final {
  NativeCallback callback_;bool consumed_=false,accepted_=false;
public:
  CoopJoinDelivery(const void *container,const void *vtable):callback_(container,vtable){}
  bool accepted()const{return accepted_;}
  bool fail(bool current){
    if(consumed_)return false;consumed_=true;if(!current)return false;
    std::string empty;
    callback_.invoke<std::string *,std::int32_t,std::uint32_t,CoopDifficulty,bool,std::int32_t>(&empty,0,0,CoopDifficulty(0),false,-1);return true;
  }
  bool deliver(const NativeValueMap &map,const CoopJoinAdmission &admission,CoopJoinParser parser){
    if(consumed_||!parser)throw std::invalid_argument("Co-op join callback unavailable");
    if(admission.room.size()!=5||admission.room.find_first_not_of("0123456789")!=std::string::npos||
       admission.slot<0||admission.slot>3||!admission.quest||!static_cast<std::uint8_t>(admission.difficulty))
      throw std::invalid_argument("Co-op admission identity unavailable");
    // Validate before entering the original parser: missing data asserts there.
    const auto &data=map.at("data").asMap();
    auto integer=[](const NativeValue &v){
      if(v.tag()!=2&&v.tag()!=3)throw std::invalid_argument("Co-op join integer type");
      std::uint32_t bits=0;std::memcpy(&bits,&v,4);return bits;
    };
    const auto &room=data.at("room_name");
    if(room.tag()!=9||*static_cast<const std::string *>(room.data())!=admission.room||
       integer(data.at("slot_no"))!=static_cast<std::uint32_t>(admission.slot)||
       integer(data.at("quest_key"))!=admission.quest||
       integer(data.at("quest_level"))!=static_cast<std::uint8_t>(admission.difficulty))
      throw std::invalid_argument("Co-op join response differs from admission");
    consumed_=true;bool called=false,accepted=false,finished=false;CoopJoinHTTPClosure closure;
    auto failure=[&]{if(!finished){finished=true;std::string empty;
      callback_.invoke<std::string *,std::int32_t,std::uint32_t,CoopDifficulty,bool,std::int32_t>(&empty,0,0,CoopDifficulty(0),false,-1);}};
    closure.completion=[&](std::string *room,std::int32_t slot,std::uint32_t quest,CoopDifficulty difficulty,bool ok,std::int32_t code){
      if(called)throw std::runtime_error("Duplicate co-op join parser callback");called=true;
      if(!room||!ok||code!=0||*room!=admission.room||slot!=admission.slot||quest!=admission.quest||difficulty!=admission.difficulty)return;
      // Original parser owns this stack string and destroys it after return.
      // The GameApi consumer copies it; no pointer escapes this invocation.
      accepted=true;accepted_=true;finished=true;
      callback_.invoke<std::string *,std::int32_t,std::uint32_t,CoopDifficulty,bool,std::int32_t>(room,slot,quest,difficulty,true,code);
    };
    const std::int32_t code=0;
    try{parser(&closure,nullptr,&map,&code);}catch(...){failure();throw;}
    if(!accepted)failure();
    return accepted;
  }
};
}
