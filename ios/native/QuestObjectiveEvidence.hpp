#pragma once
#include "QuestRewardCatalog.hpp"
#include <cmath>
#include <vector>
namespace saomd {
// Only elapsed/death objectives can be proven by the current iOS save witness.
// Missing evidence is unknown, not success. In particular quest_clear does not
// establish actual enemy HP, no damage, treasure, supporter or party conditions.
inline unsigned originalQuestRank(const QuestRewardMaster &row,double elapsed){
 if(!std::isfinite(elapsed)||elapsed<=0||elapsed>86400||!row.sTime||row.aTime<row.sTime||row.bTime<row.aTime)return 0;
 return elapsed<=row.sTime?1:elapsed<=row.aTime?2:elapsed<=row.bTime?3:4;
}
inline std::vector<unsigned> provenQuestObjectives(const QuestRewardMaster &row,double elapsed,int deaths){
 auto rank=originalQuestRank(row,elapsed);std::vector<unsigned> slots;
 if(!rank||deaths<0||deaths>1000)return slots;
 for(auto objective:row.objectives){
  if(objective.slot<1||objective.slot>3||objective.rewardGroup!=920101)continue;
  bool met=(objective.type==1&&objective.condition>=1&&objective.condition<=3&&rank<=objective.condition)||
           (objective.type==4&&static_cast<unsigned>(deaths)<=objective.condition);
  if(met)slots.push_back(objective.slot);
 }
 return slots;
}
}
