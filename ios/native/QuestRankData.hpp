#pragma once
#include "ScoutRoster.hpp"
#import "../backend/SAORequestContract.h"
// Original RealDriver parser595f5c: past_user at+c0, after_user at+f8.
// Both begin with rank, rank_point, necessary_rank_point (three plain int32s).
// The following maps/capacity data, loot, characters and formation are untouched.
inline NSDictionary *SAOQuestRankUserOverlay(NSDictionary *view){
 if(![view isKindOfClass:NSDictionary.class]||!view[@"rank"]||!view[@"rank_exp"]||!view[@"exp_into_rank"]||!view[@"necessary_rank_point"])return nil;
 long long total=[view[@"rank_exp"]longLongValue],into=[view[@"exp_into_rank"]longLongValue],cost=[view[@"necessary_rank_point"]longLongValue];
 if(total<into||total-into+cost>INT32_MAX)return nil;
 return @{@"rank":view[@"rank"],@"rank_point":@(total),@"level_rank_point":@(total-into),@"necessary_rank_point":@(cost?total-into+cost:total)};
}
inline bool SAOProjectQuestRankResult(void *result,uintptr_t image,NSDictionary *before,NSDictionary *after){
 if(!result||saomd::scoutRead<uintptr_t>(result,0)!=image+0x112b5a0)return false;
 auto a=SAOQuestRankUserOverlay(before),b=SAOQuestRankUserOverlay(after);if(!a||!b)return false;
 auto put=[&](size_t offset,NSDictionary *v){int32_t fields[]={[v[@"rank"]intValue],[v[@"rank_point"]intValue],[v[@"necessary_rank_point"]intValue]};std::memcpy(static_cast<unsigned char *>(result)+offset,fields,sizeof(fields));};
 put(0xc0,a);put(0xf8,b);return true;
}

// Original OS Episode 0 Ranking / Samurai Soul (Int.) has one stage with
// one enemy (local ID 2) and a Defeat All Enemies goal. The native clear flag
// proves that encounter even when the offline result route skips quest/save.
namespace saomd {
inline constexpr uint32_t pilotRankingEvent=402702,pilotRankingQuest=4027011,pilotRankingStage=402701101;
inline NSDictionary *pilotRankingClear(const void *result,uintptr_t image,uint32_t stage,unsigned clear,unsigned deaths,bool crashed){
 if(!result||scoutRead<uintptr_t>(result,0)!=image+0x112b5a0||
    scoutRead<uint32_t>(result,0x1b8)!=pilotRankingEvent||scoutRead<uint32_t>(result,0x68)!=pilotRankingQuest||
    scoutRead<uint8_t>(result,0x6c)!=1||(stage&&stage!=pilotRankingStage)||clear!=1||crashed)return nil;
 auto seconds=scoutRead<float>(result,0x70);
 if(!(seconds>0&&seconds<=86400))return nil;
 NSMutableDictionary *witness=[@{@"last_stage_id":@(pilotRankingStage),@"elapsed_time":@(seconds),
  @"quest_clear":@1,@"ranking_native_clear":@YES,@"stage_status":@[
  @{@"id":@(pilotRankingStage),@"enemy_status":@[@{@"id":@2,@"hp":@0}]}]}mutableCopy];
 if(deaths<=1000)witness[@"dead_count"]=@(deaths);
 return witness;
}
}
