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
