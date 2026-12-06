#import "SAOCoopContract.h"
static BOOL match(id s,NSString *pattern){return [s isKindOfClass:NSString.class] && [s rangeOfString:pattern options:NSRegularExpressionSearch].location!=NSNotFound;}
static BOOL number(id n,long long low,long long high){return [n isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID() &&
  [n doubleValue]>=low && [n doubleValue]<=high && [n doubleValue]==[n longLongValue];}
static BOOL boolean(id n,BOOL expected){return [n isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)n)==CFBooleanGetTypeID() && [n boolValue]==expected;}
BOOL SAOValidCoopRequest(NSDictionary *r){
  if(![r isKindOfClass:NSDictionary.class] || !number(r[@"protocol"],1,1) || !number(r[@"client_build"],555,555) ||
     !match(r[@"session_id"],@"^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$"))return NO;
  NSDictionary *extras=@{@"publish":@[@"room_number",@"quest_id",@"difficulty",@"native_difficulty"],@"search":@[@"quest_id"],
    @"join":@[@"room_number"],@"heartbeat":@[@"room_number"],@"leave":@[@"room_number"],@"close":@[@"room_number"]};
  id action=r[@"action"];if(![action isKindOfClass:NSString.class])return NO;NSArray *fields=extras[action];if(!fields)return NO;
  NSMutableSet *keys=[NSMutableSet setWithArray:@[@"protocol",@"client_build",@"action",@"session_id"]];[keys addObjectsFromArray:fields];
  if([action isEqual:@"search"] && boolean(r[@"guild_only"],YES))[keys addObject:@"guild_only"];
  if([action isEqual:@"search"] && boolean(r[@"friends_only"],YES))[keys addObject:@"friends_only"];
  if(r[@"guild_only"]&&r[@"friends_only"])return NO;
  if(( [action isEqual:@"publish"]||[action isEqual:@"join"] )&&boolean(r[@"castle_support"],YES))[keys addObject:@"castle_support"];
  if(![keys isEqual:[NSSet setWithArray:r.allKeys]])return NO;
  if([action isEqual:@"search"])return number(r[@"quest_id"],0,INT32_MAX);
  if(!match(r[@"room_number"],@"^[0-9]{5}$"))return NO;
  if([action isEqual:@"publish"])return number(r[@"quest_id"],1,INT32_MAX) && number(r[@"difficulty"],1,255) && number(r[@"native_difficulty"],1,255);
  return YES;
}
static BOOL party(id p){
  if(![p isKindOfClass:NSDictionary.class] || !match(p[@"room_number"],@"^[0-9]{5}$") || ![p[@"room_key"] isEqual:p[@"room_number"]] ||
     !number(p[@"party_id"],0,99999) || [p[@"party_id"] longLongValue]!=[p[@"room_number"] longLongValue] ||
     !match(p[@"host_user_id"],@"^[1-9][0-9]{8,9}$") || [p[@"host_user_id"] longLongValue]<100000000 || [p[@"host_user_id"] longLongValue]>INT32_MAX ||
     !number(p[@"quest_id"],1,INT32_MAX) || !number(p[@"difficulty"],1,255) || !number(p[@"native_difficulty"],1,255) ||
     !number(p[@"members"],1,3) || !number(p[@"max_players"],3,3) || ![p[@"host_name"] isKindOfClass:NSString.class] || [p[@"host_name"] length]>64 ||
     ![p[@"namespace"] isEqual:@"saomd-p44869-private-dev-v1"] || ![p[@"region"] isEqual:@"asia"] ||
     !boolean(p[@"battle_validated"],NO) || !boolean(p[@"rewards_enabled"],NO) || ![p[@"expires_at"] isKindOfClass:NSString.class])return NO;
  return YES;
}
BOOL SAOValidCoopReply(NSDictionary *reply,NSDictionary *request){
  if(!SAOValidCoopRequest(request) || ![reply isKindOfClass:NSDictionary.class] || !number(reply[@"version"],1,1) || !number(reply[@"build"],555,555) ||
     ![reply[@"scope"] isEqual:@"development-quest-party-directory"] || !boolean(reply[@"battle_validated"],NO) || !boolean(reply[@"rewards_enabled"],NO))return NO;
  NSString *action=request[@"action"];
  if([action isEqual:@"search"]){
    id rows=reply[@"parties"];if(![rows isKindOfClass:NSArray.class] || [rows count]>32 || !boolean(reply[@"reservation"],NO))return NO;
    NSMutableSet *rooms=[NSMutableSet set];
    for(id row in rows){if(!party(row) || [rooms containsObject:row[@"room_number"]] ||
       ([request[@"quest_id"] longLongValue] && ![row[@"quest_id"] isEqual:request[@"quest_id"]]))return NO;[rooms addObject:row[@"room_number"]];}
    return YES;
  }
  if([action isEqual:@"leave"] || [action isEqual:@"close"])return boolean(reply[@"left"],YES) && boolean(reply[@"reservation"],NO);
  if(!party(reply[@"party"]) || ![reply[@"party"][@"room_number"] isEqual:request[@"room_number"]])return NO;
  if([action isEqual:@"publish"])return boolean(reply[@"reservation"],NO) && [reply[@"party"][@"quest_id"] isEqual:request[@"quest_id"]] &&
    [reply[@"party"][@"difficulty"] isEqual:request[@"difficulty"]] && [reply[@"party"][@"native_difficulty"] isEqual:request[@"native_difficulty"]];
  if([action isEqual:@"join"])return boolean(reply[@"reservation"],YES);
  return boolean(reply[@"reservation"],YES)||boolean(reply[@"reservation"],NO);
}
BOOL SAOValidMultiplayerIdentity(NSDictionary *r,NSDictionary *owner){
  return [r isKindOfClass:NSDictionary.class] && number(r[@"version"],1,1) && number(r[@"build"],555,555) &&
    [r[@"scope"] isEqual:@"registered-multiplayer-identity"] && boolean(r[@"complete"],YES) && [r[@"player_id"] isEqual:owner[@"player_id"]] &&
    [r[@"player_code"] isEqual:owner[@"player_code"]] && match(r[@"native_user_id"],@"^[1-9][0-9]{8,9}$") &&
    [r[@"native_user_id"] longLongValue]>=100000000 && [r[@"native_user_id"] longLongValue]<=INT32_MAX;
}
uint32_t SAOMultiplayerWireUserID(NSDictionary *reply,NSDictionary *owner){
  if(!SAOValidMultiplayerIdentity(reply,owner))return 0;
  return (uint32_t)[reply[@"native_user_id"]longLongValue];
}


