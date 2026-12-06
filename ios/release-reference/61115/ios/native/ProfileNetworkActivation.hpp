#pragma once
#include <functional>
#include <cstdint>
#include <climits>
namespace saomd {
// Cleared/transient or foreign APIs must not invalidate a saved owned checkpoint.
inline bool canCaptureOwnedProfile(bool nativeUserPresent,std::uint64_t apiOwner,std::uint64_t boundOwner){
 return nativeUserPresent&&boundOwner>=100000000&&boundOwner<=INT32_MAX&&apiOwner==boundOwner;
}
// Native ownership is verified and retained by the caller. A later network
// installation failure must not become a false UserAll/profile failure.
class ProfileNetworkActivation final {
 unsigned attempts_=0;bool busy_=false,ready_=false;
public:
 unsigned attempts()const{return attempts_;}
 bool ready()const{return ready_;}
 void refreshRequired(){if(ready_){ready_=false;attempts_=0;}}
 bool attempt(const std::function<bool()> &verifiedCurrent,const std::function<bool()> &install){
  if(ready_)return verifiedCurrent&&verifiedCurrent();
  if(busy_||attempts_>=3||!verifiedCurrent||!install||!verifiedCurrent())return false;
  busy_=true;++attempts_;bool ok=false;
  try{ok=install()&&verifiedCurrent();}catch(...){ok=false;}
  busy_=false;ready_=ok;return ready_;
 }
};
// An authenticated native profile may be acknowledged only after its critical
// ownership/persistence check. This result is independent of SDK availability.
inline bool acceptOwnedProfile(const std::function<bool()> &verifyAndRetain,
 const std::function<void()> &tryNetwork){
 if(!verifyAndRetain||!verifyAndRetain())return false;
 if(tryNetwork)try{tryNetwork();}catch(...){/* Separate network diagnostics. */}
 return true;
}
}
