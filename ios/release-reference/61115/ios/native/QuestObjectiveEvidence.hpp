#pragma once
#include "QuestRewardCatalog.hpp"
#include <cmath>
#include <vector>
namespace saomd {
// Original build609 type10 evaluator at1d5cf4 walks stage_status/enemy_status
// and fails when any hp>=1. Missing evidence is unknown, never quest_clear.
inline bool observedAllEnemiesDefeated(const std::vector<std::vector<int>> &stages){
 if(stages.empty()||stages.size()>1000)return false;unsigned count=0;
 for(const auto &stage:stages){if(stage.size()>10000)return false;for(int hp:stage){if(hp>=1)return false;++count;}}
 return count>0;
}
inline unsigned originalQuestRank(const QuestRewardMaster &row,double elapsed){
 if(!std::isfinite(elapsed)||elapsed<=0||elapsed>86400||!row.sTime||row.aTime<row.sTime||row.bTime<row.aTime)return 0;
 return elapsed<=row.sTime?1:elapsed<=row.aTime?2:elapsed<=row.bTime?3:4;
}
inline std::vector<unsigned> provenQuestObjectives(const QuestRewardMaster &row,double elapsed,int deaths,bool allEnemiesDefeated=false){
 auto rank=originalQuestRank(row,elapsed);std::vector<unsigned> slots;
 if(!rank||deaths<0||deaths>1000)return slots;
 for(auto objective:row.objectives){
  if(objective.slot<1||objective.slot>3||objective.rewardGroup!=920101)continue;
  bool met=(objective.type==1&&objective.condition>=1&&objective.condition<=3&&rank<=objective.condition)||
           (objective.type==4&&static_cast<unsigned>(deaths)<=objective.condition)||
           (objective.type==10&&objective.condition==0&&allEnemiesDefeated);
  if(met)slots.push_back(objective.slot);
 }
 return slots;
}
}
