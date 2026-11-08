#import "../backend/SAOQuestRankJournal.h"
#include "../native/QuestRankData.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;static void need(bool ok){if(!ok)abort();++checks;}
int main(){@autoreleasepool{
 NSString *owner=@"11111111-1111-4111-8111-111111111111";
 NSURL *file=[NSURL fileURLWithPath:[NSTemporaryDirectory()stringByAppendingPathComponent:[NSUUID.UUID.UUIDString stringByAppendingPathComponent:@"rank.json"]]];
 auto journal=[[SAOQuestRankJournal alloc]initWithURL:file owner:owner];NSError *error=nil;
 need([journal pending:&error].count==0&&!error);
 NSDictionary *first=[journal beginQuest:@1001001 difficulty:@1 error:&error];need(first&&SAOValidQuestRankStart(first));
 need(![journal completeQuest:@1001001 difficulty:@1 elapsed:@20 error:&error]);
 need(![journal observeSave:@{@"last_stage_id":@100200101,@"elapsed_time":@20,@"quest_clear":@1}error:&error]);error=nil;
 need([journal observeSave:@{@"last_stage_id":@100100101,@"elapsed_time":@20,@"quest_clear":@1}error:&error]);
 need([journal observeSave:@{@"last_stage_id":@100100101,@"elapsed_time":@20,@"quest_clear":@YES}error:&error]);
 need(![journal completeQuest:@1001001 difficulty:@2 elapsed:@20 error:&error]);
 need(![journal completeQuest:@1001001 difficulty:@1 elapsed:@30 error:&error]);
 auto completed=[journal completeQuest:@1001001 difficulty:@1 elapsed:@20 error:&error];need(completed&&[completed[@"completion"][@"duration_ms"]isEqual:@20000]);
 auto reopened=[[SAOQuestRankJournal alloc]initWithURL:file owner:owner];need([[reopened pending:&error]isEqual:@[completed]]);
 need([[reopened completeQuest:@1001001 difficulty:@1 elapsed:@20 error:&error]isEqual:completed]);
 auto other=[[SAOQuestRankJournal alloc]initWithURL:file owner:@"22222222-2222-4222-8222-222222222222"];need(![other pending:&error]&&error);error=nil;
 need([reopened delivered:first[@"run_id"]error:&error]);need([reopened pending:&error].count==0);
 auto second=[reopened beginQuest:@1001001 difficulty:@1 error:&error];need(second&&![second[@"run_id"]isEqual:first[@"run_id"]]);
 need([reopened observeSave:@{@"last_stage_id":@100100101,@"elapsed_time":@10,@"quest_clear":@0}error:&error]);
 need([[reopened completeQuest:@1001001 difficulty:@1 elapsed:@10 error:&error][@"completion"][@"outcome"]isEqual:@"failed"]);
 NSDictionary *context=@{@"player_id":owner,@"party":@[@96],@"formation_digest":[@"a" stringByPaddingToLength:64 withString:@"a" startingAtIndex:0]};
 need([reopened beginQuest:@1001001 difficulty:@1 gameplayContext:context error:&error]!=nil);
 need([reopened observeSave:@{@"last_stage_id":@100100101,@"elapsed_time":@15,@"quest_clear":@1,@"dead_count":@0,@"stage_status":@[
  @{@"stage_id":@100100101,@"enemy_status":@[@{@"id":@1,@"hp":@0},@{@"id":@2,@"hp":@5},@{@"id":@1,@"hp":@0}]}]}nativeDrops:@[@1010101] error:&error]);
 auto afterSave=[[SAOQuestRankJournal alloc]initWithURL:file owner:owner];
 need([[afterSave current:&error][@"save"][@"native_drops"]isEqual:@[@1010101]]);
 auto rewardRun=[afterSave completeQuest:@1001001 difficulty:@1 elapsed:@15 nativeDrops:@[@1010201,@1010201] error:&error];need([rewardRun[@"gameplay_context"]isEqual:context]);
 need([rewardRun[@"save"][@"native_drops"]isEqual:@[@1010201,@1010201]]);
 need([[afterSave completeQuest:@1001001 difficulty:@1 elapsed:@15 nativeDrops:@[@1010101] error:&error]isEqual:rewardRun]);
 need([rewardRun[@"save"][@"defeated"]isEqual:@[@{@"stage_id":@100100101,@"enemy_id":@1}]]);
 need([rewardRun[@"save"][@"objective_evidence"]isEqual:@{@"deaths":@0,@"all_enemies_defeated":@NO}]);
 auto ranking=[reopened beginQuest:@4027011 difficulty:@1 gameplayContext:context error:&error];
 need(ranking!=nil&&![reopened completeObservedClear:ranking[@"run_id"] error:&error]);
 need([reopened observeSave:@{@"last_stage_id":@402701101,@"elapsed_time":@11.125,@"quest_clear":@0} error:&error]);
 need(![reopened completeObservedClear:ranking[@"run_id"] error:&error]);
 need([reopened observeSave:@{@"last_stage_id":@402701101,@"elapsed_time":@11.125,@"quest_clear":@1,@"ranking_native_clear":@YES} nativeDrops:@[@1010101] error:&error]);
 need(![reopened completeObservedClear:second[@"run_id"] error:&error]);
 auto savedRanking=[reopened completeObservedClear:ranking[@"run_id"] error:&error];
 need([savedRanking[@"completion"][@"duration_ms"]isEqual:@11125]&&[savedRanking[@"completion"][@"outcome"]isEqual:@"success"]);
 need([savedRanking[@"save"][@"native_drops"]isEqual:@[@1010101]]);
 need(![reopened completeObservedClear:ranking[@"run_id"] error:&error]);
 for(NSDictionary *bad in @[@{@"run_id":first[@"run_id"],@"quest_id":@YES,@"difficulty":@1},@{@"run_id":first[@"run_id"],@"quest_id":@1001001,@"difficulty":@1,@"rank_exp":@999}])need(!SAOValidQuestRankStart(bad));
 NSDictionary *before=@{@"policy":@"private-rank-estimate-v1",@"rank":@1,@"rank_exp":@45,@"exp_into_rank":@45,@"necessary_rank_point":@90};
 NSDictionary *after=@{@"policy":@"private-rank-estimate-v1",@"rank":@2,@"rank_exp":@93,@"exp_into_rank":@3,@"necessary_rank_point":@180};
 NSMutableDictionary *reply=[@{@"version":@1,@"build":@555,@"scope":@"registered-quest-rank",@"player_id":owner,@"current":after,@"formation_changes":@NO}mutableCopy];
 need(SAOValidQuestRankReply(reply,owner));need(!SAOValidQuestRankReply(reply,@"foreign"));
 auto invalid=[after mutableCopy];invalid[@"rank"]=@YES;reply[@"current"]=invalid;need(!SAOValidQuestRankReply(reply,owner));reply[@"current"]=after;
 auto overlay=SAOQuestRankUserOverlay(after);need([overlay[@"level_rank_point"]isEqual:@90]&&[overlay[@"necessary_rank_point"]isEqual:@270]);
 alignas(8) unsigned char result[0x330];std::memset(result,0x5a,sizeof(result));uintptr_t image=0x100000000ULL,table=image+0x112b5a0;std::memcpy(result,&table,8);
 unsigned char original[sizeof(result)];std::memcpy(original,result,sizeof(result));
 need(SAOProjectQuestRankResult(result,image,before,after));
 for(unsigned i=0;i<sizeof(result);++i)if(!(i>=0xc0&&i<0xcc)&&!(i>=0xf8&&i<0x104))need(result[i]==original[i]);
 need(saomd::scoutRead<int32_t>(result,0xc0)==1&&saomd::scoutRead<int32_t>(result,0xc4)==45&&saomd::scoutRead<int32_t>(result,0xc8)==90);
 need(saomd::scoutRead<int32_t>(result,0xf8)==2&&saomd::scoutRead<int32_t>(result,0xfc)==93&&saomd::scoutRead<int32_t>(result,0x100)==270);
 need(!SAOProjectQuestRankResult(result,image+4,before,after));need(!SAOProjectQuestRankResult(result,image,nil,after));
 auto put=[&](size_t offset,auto value){std::memcpy(result+offset,&value,sizeof(value));};
 put(0x68,uint32_t{4027011});put(0x6c,uint8_t{1});put(0x70,12.5f);put(0x1b8,uint32_t{402702});
 need(!saomd::pilotRankingClear(result,image,402701101,2,0,false));
 need(!saomd::pilotRankingClear(result,image,402701101,3,0,false));
 need(!saomd::pilotRankingClear(result,image,402701101,1,0,true));
 need(!saomd::pilotRankingClear(result,image,400109101,1,0,false));
 auto native=[reopened beginQuest:@4027011 difficulty:@1 gameplayContext:context error:&error];
 auto witness=[saomd::pilotRankingClear(result,image,402701101,1,0,false) mutableCopy];
 witness[@"ranking_event_id"]=@402702;
 witness[@"enemy_damage"]=@14200;witness[@"player_damage"]=@1440;witness[@"event_score"]=@12760;
 need(witness&&[reopened observeSave:witness nativeDrops:@[@1010101] error:&error]);
 auto receipt=[reopened completeObservedClear:native[@"run_id"] error:&error];
 need([receipt[@"completion"][@"duration_ms"]isEqual:@12500]&&[receipt[@"completion"][@"outcome"]isEqual:@"success"]);
 need([receipt[@"save"][@"defeated"]isEqual:@[@{@"stage_id":@402701101,@"enemy_id":@2}]]);
 need([receipt[@"save"][@"objective_evidence"]isEqual:@{@"deaths":@0,@"all_enemies_defeated":@YES}]);
 need([receipt[@"ranking"]isEqual:@{@"event_id":@402702,@"event_points":@0,
  @"enemy_damage":@14200,@"player_damage":@1440,@"native_score":@12760}]);
 need(![reopened completeObservedClear:native[@"run_id"] error:&error]);
 put(0x1b8,uint32_t{400100});need(!saomd::pilotRankingClear(result,image,402701101,1,0,false));
 put(0x1b8,uint32_t{402702});put(0x70,-1.0f);
 need(!saomd::pilotRankingClear(result,image,402701101,1,0,false));
 printf("PASS: %u run identity, durable completion, owner isolation, retry, failure and rank-only result assertions.\n",checks);
}return 0;}
