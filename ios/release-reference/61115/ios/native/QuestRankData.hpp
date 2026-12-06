#pragma once
#include "ScoutRoster.hpp"
#include <algorithm>
#include <array>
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
inline constexpr uint32_t guildCastleFloors[]={0,2,4,5,7,9,10,12,14,15,17,19,20,22,24,25};
inline bool guildCastleEvent(uint32_t event){return event==450101||event==450201;}
inline uint32_t guildCastleEventForQuest(uint32_t quest){
 const auto event=(quest/1000)*100+1;
 return guildCastleEvent(event)&&quest%1000>=1&&quest%1000<=15?event:0;
}
inline bool projectGuildCastleEntrance(void *event,void *questVector,uint32_t eventId,uint32_t checkpoint,uint32_t best,bool continuing){
 if(!event||!questVector||!guildCastleEvent(eventId)||scoutRead<uint32_t>(event,8)!=eventId||
    checkpoint>15||best>25||best<guildCastleFloors[checkpoint])return false;
 const auto first=(eventId-1)*10+1;
 const auto begin=scoutRead<uintptr_t>(questVector,0),end=scoutRead<uintptr_t>(questVector,8);
 if(!begin||begin%alignof(void *)||end<begin||end-begin!=15*sizeof(void *))return false;
 std::array<unsigned char *,15> rows{};
 for(auto pos=begin;pos<end;pos+=sizeof(void *)){
  auto row=scoutRead<unsigned char *>(reinterpret_cast<const void *>(pos),0);
  if(!row)return false;
  const auto id=scoutRead<uint32_t>(row,0);
  if(id<first||id>=first+rows.size()||rows[id-first]||scoutRead<uint32_t>(row,0x50)!=eventId||
     scoutRead<uint32_t>(row,0x14)!=(id-first<6?1u:2u))return false;
  rows[id-first]=row;
 }
 for(unsigned i=0;i<rows.size();++i){
  const bool available=i==checkpoint;
  rows[i][5]=available;
  rows[i][0x18]=!available;
 }
 auto bytes=static_cast<unsigned char *>(event);
 const uint32_t resume=continuing&&checkpoint<15?first+checkpoint:0;
 std::memcpy(bytes+0x78,&best,4);
 std::memcpy(bytes+0x7c,&resume,4);
 return true;
}
inline constexpr uint32_t shadowyCastleEvent=480101, firstShadowyCheckpoint=4801001,
 shadowyCastleCheckpointCount=40, shadowyCastlePartyId=100;
inline bool shadowyCastleQuest(uint32_t quest){
 return quest>=firstShadowyCheckpoint&&quest-firstShadowyCheckpoint<shadowyCastleCheckpointCount;
}

// Native Floor Clearing menus pick the last visible row in each area, while
// the native Start handler picks the first visible row in the selected area.
// Publish the same single checkpoint to both readers. Keep every quest row
// available to the original by-ID lookup used by battle and result screens.
inline bool projectShadowyCastleEntrance(void *event,void *questVector,uint32_t floor){
 if(!event||!questVector||scoutRead<uint32_t>(event,8)!=shadowyCastleEvent||
    floor>100||(floor%5!=0&&floor%5!=3))return false;
 auto begin=scoutRead<uintptr_t>(questVector,0),end=scoutRead<uintptr_t>(questVector,8);
 if(!begin||begin%alignof(void *)||end<begin||end-begin!=shadowyCastleCheckpointCount*sizeof(void *))return false;
 std::array<unsigned char *,shadowyCastleCheckpointCount> rows{};
 for(auto pos=begin;pos<end;pos+=sizeof(void *)){
  auto row=scoutRead<unsigned char *>(reinterpret_cast<const void *>(pos),0);
  if(!row)return false;
  auto quest=scoutRead<uint32_t>(row,0);
  if(quest<firstShadowyCheckpoint||quest>=firstShadowyCheckpoint+rows.size())return false;
  auto index=quest-firstShadowyCheckpoint;
  if(rows[index]||scoutRead<uint32_t>(row,0x14)!=index/8+1||
     scoutRead<uint32_t>(row,0x50)!=shadowyCastleEvent)return false;
  rows[index]=row;
 }
 const auto nextIndex=(floor/5)*2+(floor%5==3?1:0);
 const auto unlockedArea=std::min(floor/20,4u);
 for(size_t index=0;index<rows.size();++index){
  const auto area=index/8;
  const auto preferred=nextIndex/8==area?nextIndex:area*8;
  rows[index][5]=area<=unlockedArea;
  rows[index][0x18]=area>unlockedArea||index!=preferred;
 }
 // This field is a resume flag in the native entrance handlers. The next
 // available checkpoint belongs in the quest list until the player starts it.
 const uint32_t noResume=0;
 auto status=static_cast<unsigned char *>(event);
 std::memcpy(status+0x78,&floor,sizeof(floor));
 std::memcpy(status+0x7c,&noResume,sizeof(noResume));
 return true;
}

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
