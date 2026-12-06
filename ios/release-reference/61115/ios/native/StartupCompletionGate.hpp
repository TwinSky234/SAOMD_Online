#pragma once
#include "NativeCallback.hpp"
#include <functional>
namespace saomd {
// Native completion and recovered UI readiness are separate prerequisites.
// The native-complete signal comes ONLY from the original dialog callback.
// This gate does not create a Cocos asset event or declare a release complete.
class StartupCompletionGate final {
  NativeCallback original_;std::function<bool()> current_;
  bool native_=false,resources_=false,used_=false,cancelled_=false;
  bool deliver(){
    if(used_||cancelled_||!native_||!resources_)return false;
    if(!current_()){cancelled_=true;return false;}
    used_=true; // Set before entering the original callback; it may reenter.
    original_.invoke<>();return true;
  }
public:
  StartupCompletionGate(const void *container,const void *table,std::function<bool()> current):
    original_(container,table),current_(std::move(current)){
    if(!current_||!current_())throw std::invalid_argument("Startup scene is no longer current");
  }
  bool nativeCompleted(){if(used_||cancelled_||native_)return false;native_=true;return deliver();}
  bool resourcesVerified(){if(used_||cancelled_)return false;resources_=true;return deliver();}
  void cancel(){cancelled_=true;}
  bool delivered()const{return used_;}
};
}
