#pragma once
#import <Foundation/Foundation.h>
// InitializeScene is also entered directly by the offline executable BEFORE
// a backend owner exists. Bootstrap proved this namespace empty before making
// this enrollment. This permission is UI-only, not an owned-profile proof.
inline bool SAOOriginalIntroBeforeRegistration(NSDictionary *state,NSDictionary *owner,NSString *enrollment,bool nativeEmpty){
 return !owner&&nativeEmpty&&[state[@"original_flow_revision"]isEqual:@1]&&
  [state[@"enrollment"]isEqual:enrollment]&&!state[@"owner"]&&!state[@"original_registration"]&&
  [@[@"OBSERVED",@"CREDENTIAL_WRITTEN"]containsObject:state[@"phase"]];
}
inline bool SAOOriginalIntroPending(NSDictionary *state,NSString *owner,NSDictionary *preferences){
 if([state[@"device_transfer"]isEqual:@YES]||![state[@"phase"]isEqual:@"ACCOUNT_BOUND"]||![state[@"original_flow_revision"]isEqual:@1]||
    ![state[@"original_registration"][@"player_id"]isEqual:owner]||![preferences isKindOfClass:NSDictionary.class])return false;
 // These native flags remain false until the original screens complete. Do
 // not infer completion from the existence of a backend starter/name default.
 id name=preferences[@"tutorial_clear_state_1"],battle=preferences[@"tutorial_clear_state_2"];
 auto boolean=[](id v){return v&&[v isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)v)==CFBooleanGetTypeID();};
 if((name&&!boolean(name))||(battle&&!boolean(battle)))return false;
 return (!state[@"verified_name"]&&![name boolValue])||![battle boolValue];
}

// This admits the original pre-profile UI, not account-owned gameplay. The
// authenticated loader still verifies the server profile before adoption.
inline bool SAOOriginalIntroAdmission(NSDictionary *state,NSDictionary *owner,NSString *enrollment,NSDictionary *preferences,bool nativeEmpty){
 return nativeEmpty&&[state[@"enrollment"]isEqual:enrollment]&&[state[@"owner"]isEqual:owner[@"player_id"]]&&
  [state[@"original_registration"][@"player_code"]isEqual:owner[@"player_code"]]&&
  SAOOriginalIntroPending(state,owner[@"player_id"],preferences);
}

// InitializeScene phase12 constructs NameEntry BEFORE fetchCurrentUserAll.
// Resource availability must therefore be established independently of profile
// adoption. This grants no roster/formation/tutorial mutation permission.
inline bool SAOOriginalNameResourcesRequired(NSDictionary *state,NSDictionary *owner,NSString *enrollment,
    unsigned phase,bool nativeEmpty){
 return phase==12&&SAOOriginalIntroAdmission(state,owner,enrollment,@{},nativeEmpty);
}
