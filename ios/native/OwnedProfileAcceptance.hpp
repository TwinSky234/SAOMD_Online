#pragma once
#include "PhotonOwnership.hpp"
#import "../backend/SAOCoopContract.h"
// Profile adoption is already complete here. Authenticate the actual current
// models, not an older scene generation/driver. Routing still checks its driver.
inline bool SAOAcceptNativeProfileBinding(NSDictionary *reply,NSDictionary *owner,NSDictionary *state,NSString *enrollment,
 std::uint64_t apiOwner,const std::vector<saomd::ScoutRosterRow> &roster,NSDictionary *user,NSDictionary *formation,unsigned *rejection=nullptr)noexcept{
 if(rejection)*rejection=1;
 @try{try{
  auto flag=[](id value){return [value isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)value)==CFBooleanGetTypeID()&&[value boolValue];};
  if(![reply[@"scope"]isEqual:@"native-owned-startup-activation"]||!flag(reply[@"native_ownership_bound"])||!flag(reply[@"numeric_uid_bound"]))return false;
  if(rejection)*rejection=2;
  if(
   ![state[@"enrollment"]isEqual:enrollment]||![@[@"ACCOUNT_BOUND",@"COMPLETE"]containsObject:state[@"phase"]]||
   ![state[@"owner"]isEqual:owner[@"player_id"]]||![state[@"original_registration"][@"player_id"]isEqual:owner[@"player_id"]]||
   ![state[@"original_registration"][@"player_code"]isEqual:owner[@"player_code"]]||!SAOValidMultiplayerIdentity(reply[@"identity"],owner))return false;
  if(rejection)*rejection=3;
  auto wire=SAOMultiplayerWireUserID(reply[@"identity"],owner);NSDictionary *player=reply[@"owned_profile"][@"player"];
  if(![user[@"native_owner"]isEqual:reply[@"identity"][@"native_user_id"]]||![user[@"name"]isEqual:player[@"display_name"]]||
   ![user[@"rank"]isEqual:player[@"rank"]]||![user[@"rank_point"]isEqual:player[@"rank_exp"]]||
   ![formation isEqual:reply[@"formation"]]||![formation[@"native_owner"]isEqual:user[@"native_owner"]])return false;
  if(rejection)*rejection=4;
  if(!SAOPhotonOwnedRoster(reply[@"owned_profile"],reply[@"native_mapping"],owner,apiOwner,wire,roster))return false;
  if(rejection)*rejection=0;return true;
 }catch(...){return false;}}@catch(NSException *e){return false;}
}
