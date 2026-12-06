#include "../native/QuestObjectiveEvidence.hpp"
#include <cassert>
#include <limits>
#include <cstdio>
int main(){
 auto row=saomd::questRewardMaster(1001001,1);assert(row&&row->rankExp==45&&row->characterExp==100&&row->gold==297);
 assert(!saomd::questRewardMaster(1001001,0)&&!saomd::questRewardMaster(1001001,4)&&!saomd::questRewardMaster(0,1));
 assert(saomd::originalQuestRank(*row,60)==1&&saomd::originalQuestRank(*row,60.01)==2);
 assert(saomd::originalQuestRank(*row,90)==2&&saomd::originalQuestRank(*row,120)==3&&saomd::originalQuestRank(*row,121)==4);
 assert(!saomd::originalQuestRank(*row,0)&&!saomd::originalQuestRank(*row,std::numeric_limits<double>::quiet_NaN()));
 assert((saomd::provenQuestObjectives(*row,50,0)==std::vector<unsigned>{1,2}));
 assert((saomd::provenQuestObjectives(*row,50,0,true)==std::vector<unsigned>{1,2,3}));
 assert(saomd::observedAllEnemiesDefeated({{0,-1},{0}}));
 assert(!saomd::observedAllEnemiesDefeated({{0},{1}}));
 assert(!saomd::observedAllEnemiesDefeated({})&&!saomd::observedAllEnemiesDefeated({{}}));
 assert((saomd::provenQuestObjectives(*row,61,0)==std::vector<unsigned>{2}));
 assert((saomd::provenQuestObjectives(*row,50,1)==std::vector<unsigned>{1}));
 assert(saomd::provenQuestObjectives(*row,50,-1).empty());
 auto special=*row;special.objectives[0]={1,2,0,920101};special.objectives[1]={2,10,0,920101};special.objectives[2]={3,13,60,920101};
 assert(saomd::provenQuestObjectives(special,60,0).empty());
 special.objectives[2].rewardGroup=999;assert(saomd::provenQuestObjectives(special,50,0).empty());
 unsigned count=0;for(const auto &entry:saomd::QuestRewardMasters){assert(saomd::questRewardMaster(entry.quest,entry.difficulty)==&entry);++count;}
 assert(count==6685&&std::size(saomd::CharacterLevelMasterExp)==100&&saomd::CharacterBaseRarityCaps[1]==50);
 std::puts("PASS: original quest reward lookup, rank boundaries, objective evidence and unknown-condition withholding.");
}
