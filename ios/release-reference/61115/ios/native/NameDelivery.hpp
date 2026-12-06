#pragma once
#include "NativeCallback.hpp"
namespace saomd {
// Original editUserInformation callback writes name/comment BEFORE dispatching
// the status event, including on failure. Never use it as an error notification.
class NameDelivery final {
  NativeCallback callback_;bool used_=false;
public:
  NameDelivery(const void *container,const void *table):callback_(container,table){}
  bool acknowledgeSavedName(bool verified){
    if(used_)throw std::runtime_error("Duplicate original name acknowledgement");
    if(!verified)return false;
    used_=true;callback_.invoke<bool,std::int32_t>(true,200);return true;
  }
};
}
