#pragma once
#include <cstdint>
#include <climits>
namespace saomd {
// Original callbacks42732c/14af9c/6f7f24 write integer1 to register_user.
// It is a completed-registration marker, not the uint64 GameApi/Photon UID.
// The third accepted value repairs only this bridge's earlier same-owner UID
// write; authorization and native ownership must already be proved by caller.
enum class RegistrationMarkerPlan {Reject,KeepRegistered,WriteRegistered};
inline RegistrationMarkerPlan registrationMarkerPlan(std::int64_t current,std::uint64_t ownedWire){
 if(ownedWire<100000000||ownedWire>INT32_MAX||current<0)return RegistrationMarkerPlan::Reject;
 if(current==1)return RegistrationMarkerPlan::KeepRegistered;
 if(current==0||std::uint64_t(current)==ownedWire)return RegistrationMarkerPlan::WriteRegistered;
 return RegistrationMarkerPlan::Reject;
}
}
