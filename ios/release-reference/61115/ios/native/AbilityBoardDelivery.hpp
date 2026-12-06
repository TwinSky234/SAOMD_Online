#pragma once
#include "ClaimDelivery.hpp"
namespace saomd {
// RealDriver::fetchAbilityBoardProgress delivers exactly (AbilityBoard*, bool).
// It does not pass the HTTP status through its original Board callback.
struct AbilityBoardHTTPClosure {
  void *unused_vtable=nullptr;
  void *unused_driver=nullptr;
  std::function<void(void *,bool)> completion;
};
static_assert(sizeof(AbilityBoardHTTPClosure)==48);
static_assert(offsetof(AbilityBoardHTTPClosure,completion)==16);
class AbilityBoardDelivery final {
  NativeCallback callback_;
  bool consumed_=false;
public:
  AbilityBoardDelivery(const void *container,const void *expected):callback_(container,expected){}
  bool consumed()const{return consumed_;}
  void fail(){if(consumed_)return;consumed_=true;callback_.invoke<void *,bool>(nullptr,false);}
  bool deliver(const NativeValueMap &map,ClaimParser parser){
    if(consumed_||!parser)throw std::invalid_argument("Invalid/already-consumed ability board callback");
    unsigned calls=0;bool applied=false;AbilityBoardHTTPClosure closure;
    closure.completion=[&](void *board,bool success){
      if(++calls!=1||consumed_)throw std::runtime_error("Repeated native ability board delivery");
      if(!board||!success){fail();return;}
      consumed_=true;
      // Ownership transfers to the original GameApi consumer, as in RealDriver.
      callback_.invoke<void *,bool>(board,true);applied=true;
    };
    const std::int32_t response=200;parser(&closure,nullptr,&map,&response);
    if(calls!=1)throw std::runtime_error("Original ability board parser did not complete");return applied;
  }
};
}
