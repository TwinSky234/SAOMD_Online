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
  if(rejection)*rejection=21;if(![state[@"enrollment"]isEqual:enrollment])return false;
  if(rejection)*rejection=22;if(![@[@"ACCOUNT_BOUND",@"COMPLETE"]containsObject:state[@"phase"]])return false;
  if(rejection)*rejection=23;if(![state[@"owner"]isEqual:owner[@"player_id"]])return false;
  if(rejection)*rejection=24;if(![state[@"original_registration"][@"player_id"]isEqual:owner[@"player_id"]])return false;
  if(rejection)*rejection=25;if(![state[@"original_registration"][@"player_code"]isEqual:owner[@"player_code"]])return false;
  if(rejection)*rejection=26;if(!SAOValidMultiplayerIdentity(reply[@"identity"],owner))return false;
  auto wire=SAOMultiplayerWireUserID(reply[@"identity"],owner);NSDictionary *player=reply[@"owned_profile"][@"player"];
  if(rejection)*rejection=31;if(![user[@"native_owner"]isEqual:reply[@"identity"][@"native_user_id"]])return false;
  if(rejection)*rejection=32;if(![user[@"name"]isEqual:player[@"display_name"]])return false;
  if(rejection)*rejection=33;if(![user[@"rank"]isEqual:player[@"rank"]])return false;
  if(rejection)*rejection=34;if(![user[@"rank_point"]isEqual:player[@"rank_exp"]])return false;
  if(rejection)*rejection=35;if(![formation isEqual:reply[@"formation"]])return false;
  if(rejection)*rejection=36;if(![formation[@"native_owner"]isEqual:user[@"native_owner"]])return false;
  if(rejection)*rejection=4;
  if(!SAOPhotonOwnedRoster(reply[@"owned_profile"],reply[@"native_mapping"],owner,apiOwner,wire,roster))return false;
  if(rejection)*rejection=0;return true;
 }catch(...){return false;}}@catch(NSException *e){return false;}
}
