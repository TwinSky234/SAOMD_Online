#pragma once
#include "NativeCallback.hpp"
#include "NativeValue.hpp"
#include <functional>

namespace saomd {
// The original RealDriver success closure embeds a32B std::function at+0x10.
// Its parser reads/clones none of the surrounding HTTP closure object.
struct ClaimHTTPClosure {
  void *unused_vtable=nullptr;
  void *unused_driver=nullptr;
  std::function<void(void *,bool,std::int32_t)> completion;
};
static_assert(sizeof(ClaimHTTPClosure)==48);
static_assert(offsetof(ClaimHTTPClosure,completion)==16);
using ClaimParser=void(*)(void *,void *,const NativeValueMap *,const std::int32_t *);
class ClaimDelivery final {
  NativeCallback callback_;
  bool consumed_=false;
public:
  ClaimDelivery(const void *container,const void *expected):callback_(container,expected){}
  void fail() {
    if(consumed_)return;
    consumed_=true;
    callback_.invoke<void *,bool,std::int32_t>(nullptr,false,-1);
  }
  bool deliver(const NativeValueMap &map,ClaimParser parser) {
    if(consumed_ || !parser)throw std::invalid_argument("Invalid/already-consumed claim callback");
    unsigned calls=0;bool applied=false;
    ClaimHTTPClosure closure;
    closure.completion=[&](void *reward,bool success,std::int32_t response){
      if(++calls!=1 || consumed_)throw std::runtime_error("Repeated native claim delivery");
      if(!reward || !success || response!=200){fail();return;}
      consumed_=true;
      // Native decoder creates the original reward object. Mission ownership
      // transfers to GameApi; Gift output is temporary and destroyed by its
      // parser after this synchronous callback. Never retain/free it here.
      callback_.invoke<void *,bool,std::int32_t>(reward,true,response);
      applied=true;
    };
    const std::int32_t response=200;
    parser(&closure,nullptr,&map,&response);
    if(!calls)throw std::runtime_error("Original claim parser did not complete");
    return applied;
  }
};
}
