#pragma once
#include "ProfileNetworkActivation.hpp"
#import "../backend/SAOCoopContract.h"
// native_user_id is a decimal NSString, not NSNumber. NSString on iOS has no
// unsignedLongLongValue selector. Always use the validated contract decoder.
inline bool SAOCanCaptureOwnedCheckpoint(NSDictionary *binding,NSDictionary *owner,bool nativeUser,std::uint64_t apiOwner){
 return SAOValidMultiplayerIdentity(binding[@"identity"],owner)&&
  saomd::canCaptureOwnedProfile(nativeUser,apiOwner,SAOMultiplayerWireUserID(binding[@"identity"],owner));
}
