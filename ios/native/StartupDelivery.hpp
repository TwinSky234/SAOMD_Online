#pragma once
#include "NativeCallback.hpp"
#include <string>
namespace saomd {
class RegistrationDelivery final {
  NativeCallback callback_;bool used_=false;
public:
  RegistrationDelivery(const void *container,const void *fingerprint):callback_(container,fingerprint){}
  void complete(bool saved){
    if(used_)throw std::runtime_error("Duplicate original registration callback");used_=true;
    // The original RealDriver sends an EMPTY message by VALUE on success.
    // GameApi moves from that value. Passing a const string reference corrupts
    // ownership; do not put UUIDs, bearer tokens or usernames in this message.
    callback_.invoke<bool,std::string,std::int32_t>(saved,std::string(),saved?200:-1);
  }
};
}
