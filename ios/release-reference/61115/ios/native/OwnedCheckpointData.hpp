#pragma once
#include "PhotonOwnership.hpp"
#include "ScoutDrawData.hpp"
#import "../backend/SAOCoopContract.h"
// Work on the already read-back, pointer-free native snapshot. No native
// constructor, callback, wallet event, account enrollment or formation write.
inline NSDictionary *SAOPrepareOwnedCheckpoint(NSDictionary *native,NSDictionary *binding,NSDictionary *owner,unsigned *step=nullptr)noexcept{
 @try{try{
  auto number=[](id n,long long low,long long high){return [n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&[n doubleValue]>=(double)low&&[n doubleValue]<=(double)high&&[n doubleValue]==[n longLongValue];};
  if(step)*step=961;
  if(![native isKindOfClass:NSDictionary.class]||!SAOValidMultiplayerIdentity(binding[@"identity"],owner))return nil;
  auto wire=SAOMultiplayerWireUserID(binding[@"identity"],owner);
  NSDictionary *info=native[@"payload"][@"user"][@"info"],*server=binding[@"backend_profile"]?:binding[@"owned_profile"];
  if(step)*step=962;
  if(!number(info[@"id"],wire,wire)||![server[@"player"][@"id"]isEqual:owner[@"player_id"]]||![server[@"player"][@"player_code"]isEqual:owner[@"player_code"]])return nil;
  if(step)*step=963;
  NSArray *mapping=SAOScoutNativeMapping(binding[@"native_mapping"],server);
  if(![mapping isEqual:binding[@"native_mapping"]])return nil;
  if(step)*step=964;
  if(!number(native[@"wallet"],0,INT32_MAX)||!number(info[@"current_party_id"],1,INT32_MAX)||
   ![native[@"preferences"][@"OfflinePartyId"]isEqual:info[@"current_party_id"]]||
   ![native[@"formation"][@"selected_formation"]isEqual:info[@"current_party_id"]]||
   ![native[@"formation"][@"native_owner"]isEqual:binding[@"identity"][@"native_user_id"]])return nil;
  NSMutableDictionary *profile=[server mutableCopy],*player=[server[@"player"]mutableCopy];
  player[@"display_name"]=info[@"name"];player[@"rank"]=info[@"rank"];player[@"rank_exp"]=info[@"rank_point"];player[@"diamonds"]=native[@"wallet"];
  NSMutableArray *inventory=[NSMutableArray array];std::vector<saomd::ScoutRosterRow> roster;
  if(step)*step=965;
  for(NSDictionary *r in native[@"payload"][@"character"]){
   if(!number(r[@"id"],1,INT32_MAX)||!number(r[@"master_character_id"],1,INT32_MAX)||!number(r[@"user_id"],wire,wire)||!number(r[@"level"],1,1000))return nil;
   roster.push_back({nullptr,[r[@"id"]unsignedIntValue],[r[@"master_character_id"]unsignedIntValue],[r[@"level"]unsignedIntValue],wire});
  }
  for(NSDictionary *row in server[@"inventory"]){
   NSDictionary *local=nil;for(NSDictionary *r in native[@"payload"][@"character"])if([r[@"master_character_id"]isEqual:row[@"character_id"]]){if(local)return nil;local=r;}
   if(!local)return nil;NSMutableDictionary *next=[row mutableCopy];next[@"level"]=local[@"level"];[inventory addObject:next];
  }
  profile[@"player"]=player;profile[@"inventory"]=inventory;
  if(step)*step=966;
  if(!SAOPhotonOwnedRoster(profile,mapping,owner,wire,wire,roster))return nil;
  NSMutableDictionary *result=[native mutableCopy];result[@"identity"]=binding[@"identity"];result[@"mapping"]=mapping;result[@"backend_profile"]=server;
  if(step)*step=967;
  if(![NSJSONSerialization isValidJSONObject:result])return nil;
  if(step)*step=0;return [result copy];
 }catch(...){return nil;}}@catch(NSException *e){return nil;}
}
