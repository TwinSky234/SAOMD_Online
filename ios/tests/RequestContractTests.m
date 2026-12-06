#import "../backend/SAORequestContract.h"
#include <stdio.h>
#include <stdlib.h>
static unsigned checks;
static void require(BOOL value) { if (!value) abort(); ++checks; }
int main(void) {
  @autoreleasepool {
    NSString *path = @"/saomd-api/v1/story/clear";
    NSDictionary *battle = @{@"quest_id":@1002001,@"native_stage_id":@100200101,@"clear_kind":@"battle"};
    require(SAOValidMutation(path,battle));
    require(SAOValidMutation(path,@{@"quest_id":@1002002,@"native_stage_id":NSNull.null,@"clear_kind":@"story"}));
    for (NSDictionary *bad in @[
      @{@"quest_id":@YES,@"native_stage_id":@101,@"clear_kind":@"battle"},
      @{@"quest_id":@1002001.5,@"native_stage_id":@100200101,@"clear_kind":@"battle"},
      @{@"quest_id":@1002001,@"native_stage_id":@100100101,@"clear_kind":@"battle"},
      @{@"quest_id":@1002001,@"native_stage_id":@100200100,@"clear_kind":@"battle"},
      @{@"quest_id":@1002001,@"native_stage_id":NSNull.null,@"clear_kind":@"battle"},
      @{@"quest_id":@1002002,@"native_stage_id":@100200201,@"clear_kind":@"story"},
      @{@"quest_id":@1002001,@"native_stage_id":@100200101,@"clear_kind":@"battle",@"formation_id":@1}
    ]) require(!SAOValidMutation(path,bad));
    NSString *key = @"story_11111111-1111-4111-8111-111111111111";
    require(SAOValidRequestKey(path,key));
    require(!SAOValidRequestKey(path,[key substringFromIndex:6]));
    require(!SAOValidRequestKey(@"/saomd-shop/claim",key));
    require(!SAOValidRequestKey(path,NSNull.null));
    require(SAOValidMutation(@"/saomd-missions/action",@{@"version":@1,@"build":@555,@"operation":@"claim",@"kind":@"gifts",@"ids":@[]}));
    require(!SAOValidMutation(@"/saomd-missions/action",@{@"version":@1,@"build":@555,@"operation":@"claim",@"kind":@"gifts",@"ids":@[@1,@1]}));
    require(!SAOValidMutation(@"/saomd-shop/claim",@{@"protocol":@YES,@"client_build":@555,@"product_id":@"md-5"}));
    require(!SAOValidMutation(@"/saomd-shop/claim",@{@"protocol":@1,@"client_build":@555,@"product_id":@"md-999"}));
    NSMutableDictionary *ranking=@{@"run_id":@"11111111-1111-4111-8111-111111111111",@"outcome":@"success",
      @"duration_ms":@1500,@"last_stage_id":@490100101}.mutableCopy;
    require(SAOValidQuestRankCompletion(ranking));
    ranking[@"last_stage_id"]=@491600401;
    require(SAOValidQuestRankCompletion(ranking));
    for(NSNumber *invalid in @[@490100100,@490100102,@491600501,@YES]){
      ranking[@"last_stage_id"]=invalid;
      require(!SAOValidQuestRankCompletion(ranking));
    }
    NSString *owner = @"11111111-1111-4111-8111-111111111111";
    NSDictionary *reply = @{@"version":@1,@"build":@555,@"scope":@"registered-main-story-progress",@"playerId":owner,
      @"complete":@YES,@"acknowledged":@YES,@"clearedQuestId":@1002001,@"clearKind":@"battle",
      @"worldIds":@[@1001,@1002,@1003],@"prerequisiteSource":@"quest_appearance.required_cleared_quest",
      @"missionUnlockQuestId":@1002001,@"missionUnlocked":@YES,
      @"clearedQuestIds":@[@1001001,@1002001],@"unlockedQuestIds":@[@1001001,@1002001,@1002002],
      @"lockedQuestIds":@[@1002003],@"unlockedStageIds":@[@100100101,@100200101,@100200201]};
    require(SAOValidStoryReply(reply,battle,owner));
    NSMutableDictionary *progress=[reply mutableCopy];
    for(NSString *field in @[@"acknowledged",@"clearedQuestId",@"clearKind"])[progress removeObjectForKey:field];
    require(SAOValidStoryProgress(progress,owner));
    require(!SAOValidStoryReply(progress,battle,owner));
    for(NSString *field in progress){NSMutableDictionary *bad=[progress mutableCopy];[bad removeObjectForKey:field];require(!SAOValidStoryProgress(bad,owner));}
    for(NSDictionary *change in @[@{@"playerId":@"different-owner"},@{@"missionUnlocked":@1},@{@"missionUnlocked":@NO},
       @{@"clearedQuestIds":@[@1002001,@1002001]},@{@"unlockedQuestIds":@[@1002002]},@{@"lockedQuestIds":@[@1002001]},@{@"complete":@1}]){
      NSMutableDictionary *bad=[progress mutableCopy];[bad addEntriesFromDictionary:change];require(!SAOValidStoryProgress(bad,owner));}
    NSMutableDictionary *newPlayer=[progress mutableCopy];
    newPlayer[@"clearedQuestIds"]=@[];newPlayer[@"unlockedQuestIds"]=@[@1001001];
    newPlayer[@"lockedQuestIds"]=@[@1002001,@1002002,@1002003];newPlayer[@"unlockedStageIds"]=@[@100100101];newPlayer[@"missionUnlocked"]=@NO;
    require(SAOValidStoryProgress(newPlayer,owner));
    for (NSString *field in reply) {
      NSMutableDictionary *bad = [reply mutableCopy]; [bad removeObjectForKey:field];
      require(!SAOValidStoryReply(bad,battle,owner));
    }
    for (NSDictionary *change in @[@{@"playerId":@"another-owner"},@{@"clearedQuestId":@1001001},
       @{@"missionUnlocked":@NO},@{@"clearedQuestIds":@[@1001001]},@{@"lockedQuestIds":@[@1002002]},
       @{@"clearedQuestIds":@[@1002001,@1002001]},@{@"build":@609}]) {
      NSMutableDictionary *bad = [reply mutableCopy]; [bad addEntriesFromDictionary:change];
      require(!SAOValidStoryReply(bad,battle,owner));
    }
    printf("PASS: %u quest/claim wire-contract assertions; synthetic data only.\n",checks);
  }
  return 0;
}
