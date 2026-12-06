#pragma once
#include "NativeCallback.hpp"
#include "NativeValue.hpp"
#include <functional>
namespace saomd {
// Original create/fetch Party success parsers use this same pointer/bool/int
// continuation. The parser allocates an ORIGINAL Party; the GameApi callback
// takes ownership. This is unrelated to the selected combat formation.
struct CoopPartyHTTPClosure {
  void *unused=nullptr,*driver=nullptr;
  std::function<void(void *,bool,std::int32_t)> completion;
};
static_assert(sizeof(CoopPartyHTTPClosure)==48);
static_assert(offsetof(CoopPartyHTTPClosure,completion)==16);
using CoopPartyParser=void(*)(void *,void *,const NativeValueMap *,const std::int32_t *);
class CoopPartyDelivery final {
  NativeCallback callback_;bool consumed_=false,transferred_=false;
public:
  CoopPartyDelivery(const void *container,const void *table):callback_(container,table){}
  bool transferred()const{return transferred_;}
  bool fail(bool current){
    if(consumed_)return false;consumed_=true;
    if(!current)return false;
    callback_.invoke<void *,bool,std::int32_t>(nullptr,false,-1);return true;
  }
  bool deliver(const NativeValueMap &map,CoopPartyParser parser,
      const std::function<bool(const void *)> &accept,const std::function<void(void *)> &destroy){
    if(consumed_||!parser||!accept||!destroy)throw std::invalid_argument("Co-op Party delivery unavailable");
    // Both original parsers assert when data is missing. Check its type before
    // entering game code; the service validates every individual field too.
    map.at("data").asMap();
    consumed_=true;bool called=false,transferred=false,finished=false;CoopPartyHTTPClosure closure;
    auto failure=[&]{if(!finished){finished=true;callback_.invoke<void *,bool,std::int32_t>(nullptr,false,-1);}};
    closure.completion=[&](void *party,bool ok,std::int32_t code){
      if(called)throw std::runtime_error("Repeated original Party parser callback");called=true;
      if(!party)return;
      bool accepted=false;
      try{accepted=ok&&code==0&&accept(party);}catch(...){destroy(party);throw;}
      if(!accepted){destroy(party);return;}
      // Mark ownership BEFORE the callback. It may notify a scene synchronously
      // or throw after storing Party in GameApi; never free it a second time.
      transferred=true;transferred_=true;finished=true;
      callback_.invoke<void *,bool,std::int32_t>(party,true,code);
    };
    const std::int32_t code=0; // Native ResponseValue::success, not an HTTP status.
    try{parser(&closure,nullptr,&map,&code);}catch(...){failure();throw;}
    if(!transferred)failure();
    return transferred;
  }
};
}
