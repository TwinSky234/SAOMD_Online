#import "SAORequestContract.h"
#import <CoreFoundation/CoreFoundation.h>

static BOOL integer(id value, long long low, long long high) {
  return [value isKindOfClass:NSNumber.class] &&
    CFGetTypeID((__bridge CFTypeRef)value) != CFBooleanGetTypeID() &&
    [value doubleValue] >= low && [value doubleValue] <= high &&
    [value doubleValue] == [value longLongValue];
}
static BOOL keys(NSDictionary *body, NSArray *expected) {
  return body.count == expected.count && [[NSSet setWithArray:body.allKeys] isEqual:[NSSet setWithArray:expected]];
}
static BOOL boolean(id value, BOOL expected) {
  return [value isKindOfClass:NSNumber.class] &&
    CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID() && [value boolValue] == expected;
}
static BOOL ids(id array, NSUInteger maximum) {
  if (![array isKindOfClass:NSArray.class] || [array count] > maximum) return NO;
  NSMutableSet *seen = [NSMutableSet set];
  for (id n in array) {
    if (!integer(n, 1, UINT32_MAX) || [seen containsObject:n]) return NO;
    [seen addObject:n];
  }
  return YES;
}
BOOL SAOValidRequestKey(NSString *path, id key) {
  if (![key isKindOfClass:NSString.class]) return NO;
  NSString *pattern = [path isEqual:@"/saomd-api/v1/story/clear"] ?
    @"^story_[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$" :
    @"^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$";
  return [key rangeOfString:pattern options:NSRegularExpressionSearch].location != NSNotFound;
}
BOOL SAOValidQuestRankStart(NSDictionary *body){
 if(![body isKindOfClass:NSDictionary.class])return NO;
 id session=body[@"coop_session"];
 return (session?(keys(body,@[@"run_id",@"quest_id",@"difficulty",@"coop_session"])&&
  [session isKindOfClass:NSString.class]&&SAOValidRequestKey(@"rank",session)):
  keys(body,@[@"run_id",@"quest_id",@"difficulty"]))&&
  SAOValidRequestKey(@"rank",body[@"run_id"])&&integer(body[@"quest_id"],1,21474836)&&integer(body[@"difficulty"],1,255);
}
BOOL SAOValidQuestRankCompletion(NSDictionary *body){
 if(![body isKindOfClass:NSDictionary.class])return NO;
 id lastStage=body[@"last_stage_id"];
 BOOL guildRankingStage=integer(lastStage,490100101,491600401)&&[lastStage longLongValue]%100==1;
 return (lastStage?(keys(body,@[@"run_id",@"outcome",@"duration_ms",@"last_stage_id"])&&
   (integer(lastStage,480100101,480104003)||integer(lastStage,450100101,450201502)||guildRankingStage)):keys(body,@[@"run_id",@"outcome",@"duration_ms"]))&&
  SAOValidRequestKey(@"rank",body[@"run_id"])&&[@[@"success",@"failed",@"give_up"]containsObject:body[@"outcome"]]&&
  integer(body[@"duration_ms"],[body[@"outcome"]isEqual:@"success"]?1:0,86400000);
}
static BOOL rankView(id view){return [view isKindOfClass:NSDictionary.class]&&[view[@"policy"]isEqual:@"private-rank-estimate-v1"]&&
 integer(view[@"rank"],1,255)&&integer(view[@"rank_exp"],0,INT32_MAX)&&integer(view[@"exp_into_rank"],0,INT32_MAX)&&
 integer(view[@"necessary_rank_point"],0,INT32_MAX)&&([view[@"rank"]intValue]==255?
 ([view[@"exp_into_rank"]intValue]==0&&[view[@"necessary_rank_point"]intValue]==0):
 ([view[@"necessary_rank_point"]intValue]>[view[@"exp_into_rank"]intValue]));}
BOOL SAOValidQuestRankReply(NSDictionary *reply,NSString *owner){
 if(![reply isKindOfClass:NSDictionary.class]||![reply[@"scope"]isEqual:@"registered-quest-rank"]||![reply[@"player_id"]isEqual:owner]||
 !integer(reply[@"version"],1,1)||!integer(reply[@"build"],555,555)||!boolean(reply[@"formation_changes"],NO)||!rankView(reply[@"current"]))return NO;
 NSDictionary *receipt=reply[@"receipt"];if(!receipt)return YES;
 return [receipt isKindOfClass:NSDictionary.class]&&[receipt[@"player_id"]isEqual:owner]&&[receipt[@"run_id"]isEqual:reply[@"run_id"]]&&
 [receipt[@"policy"]isEqual:@"private-rank-estimate-v1"]&&boolean(receipt[@"formation_changes"],NO)&&rankView(receipt[@"before"])&&rankView(receipt[@"after"])&&
 integer(receipt[@"awarded"],0,1000000000)&&integer(receipt[@"rank_before"],1,255)&&integer(receipt[@"rank_after"],1,255)&&
 [receipt[@"rank_before"]isEqual:receipt[@"before"][@"rank"]]&&[receipt[@"rank_after"]isEqual:receipt[@"after"][@"rank"]];
}
BOOL SAOValidStoryObjectiveSelection(NSDictionary *selection) {
 if(![selection isKindOfClass:NSDictionary.class]||!keys(selection,@[@"stage_id",@"slots"])||!integer(selection[@"stage_id"],1,INT32_MAX))return NO;
 long long stage=[selection[@"stage_id"]longLongValue];id slots=selection[@"slots"];
 if(stage/100<1||stage%100<1||stage%100>2||![slots isKindOfClass:NSArray.class]||![slots count]||[slots count]>3)return NO;
 long long last=0;for(id n in slots){if(!integer(n,1,3)||[n longLongValue]<=last)return NO;last=[n longLongValue];}return YES;
}
BOOL SAOValidStoryObjectiveReply(NSDictionary *reply,NSString *owner) {
 return [reply isKindOfClass:NSDictionary.class]&&[reply[@"scope"]isEqual:@"registered-mission-gift-reply"]&&[reply[@"player_id"]isEqual:owner]&&[reply[@"operation"]isEqual:@"bonus"]&&integer(reply[@"version"],1,1)&&integer(reply[@"build"],555,555)&&boolean(reply[@"accepted"],YES)&&boolean(reply[@"formation_changes"],NO);
}
BOOL SAOValidMutation(NSString *path, NSDictionary *body) {
  if (![body isKindOfClass:NSDictionary.class]) return NO;
  if ([path isEqual:@"/saomd-api/v1/story/clear"]) {
    if (!keys(body,@[@"quest_id",@"native_stage_id",@"clear_kind"]) || !integer(body[@"quest_id"],1,INT32_MAX)) return NO;
    long long quest = [body[@"quest_id"] longLongValue];
    // Native stage identity checked here; master-world, prerequisite and
    // original allowed-difficulty checks remain authoritative on the server.
    if ([body[@"clear_kind"] isEqual:@"story"]) return body[@"native_stage_id"] == NSNull.null;
    if (![body[@"clear_kind"] isEqual:@"battle"] || !integer(body[@"native_stage_id"],1,INT32_MAX)) return NO;
    long long stage = [body[@"native_stage_id"] longLongValue];
    return stage / 100 == quest && stage % 100 > 0;
  }
  if ([path isEqual:@"/saomd-shop/claim"]) {
    return keys(body,@[@"protocol",@"client_build",@"product_id"]) && integer(body[@"protocol"],1,1) &&
      integer(body[@"client_build"],555,555) &&
      [@[@"md-5",@"md-25",@"md-50",@"md-125",@"md-250",@"md-360",@"md-700"] containsObject:body[@"product_id"]];
  }
  if ([path isEqual:@"/saomd-tutorial-scout/claim"]) {
    return keys(body,@[@"protocol",@"build",@"revision"]) && integer(body[@"protocol"],1,1) &&
      integer(body[@"build"],555,555) && [body[@"revision"] isEqual:@"approximate-seven-v1"];
  }
  if ([path isEqual:@"/saomd-missions/action"]) {
    NSArray *fields=@[@"version",@"build",@"operation",@"kind",@"ids"];
    id gear=body[@"equipment"];
    if(gear){
      if(![body[@"kind"]isEqual:@"gifts"]||![gear isKindOfClass:NSDictionary.class]||
         !keys(gear,@[@"count",@"capacity",@"max_id"])||!integer(gear[@"capacity"],1,10000)||
         !integer(gear[@"count"],0,[gear[@"capacity"]longLongValue])||!integer(gear[@"max_id"],0,INT32_MAX))return NO;
      fields=[fields arrayByAddingObject:@"equipment"];
    }
    return keys(body,fields) && integer(body[@"version"],1,1) &&
      integer(body[@"build"],555,555) && [body[@"operation"] isEqual:@"claim"] &&
      [@[@"normal",@"daily",@"gifts"] containsObject:body[@"kind"]] && ids(body[@"ids"],100);
  }
  return NO;
}
BOOL SAOValidStoryProgress(NSDictionary *reply, NSString *owner) {
  if (![reply isKindOfClass:NSDictionary.class] || ![reply[@"playerId"] isEqual:owner] ||
      ![reply[@"scope"] isEqual:@"registered-main-story-progress"] || !integer(reply[@"version"],1,1) ||
      !integer(reply[@"build"],555,555) || !boolean(reply[@"complete"],YES) ||
      ![reply[@"worldIds"] isEqual:@[@1001,@1002,@1003]] ||
      ![reply[@"prerequisiteSource"] isEqual:@"quest_appearance.required_cleared_quest"] ||
      !integer(reply[@"missionUnlockQuestId"],1002001,1002001) ||
      !ids(reply[@"clearedQuestIds"],10000) || !ids(reply[@"unlockedQuestIds"],10000) ||
      !ids(reply[@"lockedQuestIds"],10000) || !ids(reply[@"unlockedStageIds"],20000)) return NO;
  NSArray *cleared = reply[@"clearedQuestIds"];
  NSSet *unlocked = [NSSet setWithArray:reply[@"unlockedQuestIds"]];
  if ([unlocked intersectsSet:[NSSet setWithArray:reply[@"lockedQuestIds"]]] ||
      ![[NSSet setWithArray:cleared] isSubsetOfSet:unlocked]) return NO;
  return boolean(reply[@"missionUnlocked"],[cleared containsObject:@1002001]);
}
BOOL SAOValidStoryReply(NSDictionary *reply, NSDictionary *selection, NSString *owner) {
  if (!SAOValidStoryProgress(reply,owner) || !boolean(reply[@"acknowledged"],YES) ||
      !integer(reply[@"clearedQuestId"],1,INT32_MAX) || ![reply[@"clearedQuestId"] isEqual:selection[@"quest_id"]] ||
      ![reply[@"clearedQuestIds"] containsObject:selection[@"quest_id"]]) return NO;
  // The already-cleared reply intentionally preserves the FIRST clear's
  // native difficulty, so do not require it to echo the latest replay's stage.
  if (![reply[@"clearKind"] isEqual:selection[@"clear_kind"]]) return NO;
  return YES;
}
