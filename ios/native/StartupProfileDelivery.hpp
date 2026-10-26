#pragma once
#include "NativeCallback.hpp"
#include <cstddef>
#include <functional>
#include <string>
namespace saomd {
// Only this verified prefix is viewed. The full original UserAllData remains
// owned by DummyDriver; it is forwarded BY REFERENCE, never copied here.
struct StartupUserAllView {void *user=nullptr;std::uintptr_t titles[3]{},parties[3]{};};
static_assert(offsetof(StartupUserAllView,parties)==0x20);
using StartupUserAllReply=std::function<void(const StartupUserAllView &,bool,const std::string &)>;
using StartupProfileDelegate=void(*)(void *,const std::string &,const std::string &,std::uint64_t,StartupUserAllReply);
class StartupProfileDelivery final {
  NativeCallback original_;bool used_=false;
public:
  StartupProfileDelivery(const void *container,const void *table):original_(container,table){}
  bool fail(bool current){
    if(used_)return false;used_=true;if(!current)return false;
    StartupUserAllView empty;std::string error;
    original_.invoke<const StartupUserAllView &,bool,const std::string &>(empty,false,error);return true;
  }
  bool complete(const StartupUserAllView &data,bool ok,const std::string &message,bool current,
      const std::function<bool(void *)> &prepare){
    if(used_)return false;used_=true;if(!current)return false;
    bool prepared=false;
    if(ok&&data.user&&prepare)try{prepared=prepare(data.user);}catch(...){prepared=false;}
    if(prepared){
      original_.invoke<const StartupUserAllView &,bool,const std::string &>(data,true,message);return true;
    }
    // A borrowed, partially prepared payload is never forwarded as success.
    // The original GameApi failure branch reads no UserAllData fields.
    StartupUserAllView empty;std::string error;
    original_.invoke<const StartupUserAllView &,bool,const std::string &>(empty,false,error);return false;
  }
};
}
