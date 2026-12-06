#pragma once
#include "NativeCallback.hpp"
#include <cstddef>
#include <functional>
#include <string>
namespace saomd {
// Original RealDriver5a5d14 / GameApi426350 UserAllData. Payloads are borrowed
// during their synchronous callback; the GameApi consumer adopts the objects.
// In particular, characters are +50, not +68 (which is equipment).
struct StartupUserAllView {
 void *user=nullptr;
 std::uintptr_t titles[3]{},parties[3]{},extraParties[3]{},characters[3]{},equipment[3]{},items[3]{},functionLocks[3]{};
};
static_assert(offsetof(StartupUserAllView,parties)==0x20);
static_assert(offsetof(StartupUserAllView,characters)==0x50);
static_assert(offsetof(StartupUserAllView,equipment)==0x68);
static_assert(offsetof(StartupUserAllView,items)==0x80);
static_assert(offsetof(StartupUserAllView,functionLocks)==0x98);
static_assert(sizeof(StartupUserAllView)==0xb0);
using StartupUserAllReply=std::function<void(const StartupUserAllView &,bool,const std::string &)>;
using StartupProfileDelegate=void(*)(void *,const std::string &,const std::string &,std::uint64_t,StartupUserAllReply);
class StartupProfileDelivery final {
  NativeCallback original_;bool used_=false,transferred_=false;
public:
  StartupProfileDelivery(const void *container,const void *table):original_(container,table){}
  bool transferred()const{return transferred_;}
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
      transferred_=true; // Original consumer may adopt/free objects then throw.
      original_.invoke<const StartupUserAllView &,bool,const std::string &>(data,true,message);return true;
    }
    // A borrowed, partially prepared payload is never forwarded as success.
    // The original GameApi failure branch reads no UserAllData fields.
    StartupUserAllView empty;std::string error;
    original_.invoke<const StartupUserAllView &,bool,const std::string &>(empty,false,error);return false;
  }
};
}
