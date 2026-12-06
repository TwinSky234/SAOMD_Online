#pragma once
#include <cstdint>
#include <functional>
#include <stdexcept>
namespace saomd {
class StartupProfileActivation;
inline thread_local StartupProfileActivation *pendingStartupProfileActivation=nullptr;
// A profile's original consumer updates GameApi BEFORE notifying its scene.
// That notification may synchronously construct/connect the Town SDK. Activate
// the verified owned profile in that exact gap, not after the scene returns.
class StartupProfileActivation final {
 StartupProfileActivation *previous_;std::uintptr_t image_;const void *api_;
 std::function<bool()> current_,activate_;bool attempted_=false,activated_=false;
public:
 StartupProfileActivation(std::uintptr_t image,const void *api,std::function<bool()> current,std::function<bool()> activate):
  previous_(pendingStartupProfileActivation),image_(image),api_(api),current_(std::move(current)),activate_(std::move(activate)){
  if(!image||!api||!current_||!activate_)throw std::invalid_argument("Owned profile activation scope unavailable");
  pendingStartupProfileActivation=this;
 }
 StartupProfileActivation(const StartupProfileActivation &)=delete;
 StartupProfileActivation &operator=(const StartupProfileActivation &)=delete;
 ~StartupProfileActivation(){pendingStartupProfileActivation=previous_;}
 bool activated()const{return activated_;}
 static bool originalProfileEvent(std::uintptr_t image,const void *api,std::uintptr_t caller,bool success)noexcept{
  auto scope=pendingStartupProfileActivation;
  if(!scope||scope->attempted_||scope->image_!=image||scope->api_!=api||caller!=image+0x426544||!success)return false;
  scope->attempted_=true; // Reentrant notifications must never install twice.
  try{if(scope->current_())scope->activated_=scope->activate_();}catch(...){scope->activated_=false;}
  return scope->activated_;
 }
};
}
