#include "../native/QuestProgressProjection.hpp"
#include <array>
#include <cassert>
#include <cstdio>
int main(){
 assert(std::string(saomd::storyQuestMaster(1001001)->label)=="Quest 1-1");
 assert(std::string(saomd::storyQuestMaster(1002001)->label)=="Quest 2-1");
 assert(std::string(saomd::storyQuestMaster(1002002)->label)=="Story 2-2");
 for(const auto &q:saomd::StoryQuestMasters)assert(q.label&&*q.label);
 alignas(8)std::array<unsigned char,96> horunka{},later{},event{},bad{};
 auto init=[](auto &r,std::uint32_t q,unsigned level){std::memcpy(r.data(),&q,4);r[4]=level;r[5]=1;auto sentinel=reinterpret_cast<std::uintptr_t>(r.data()+0x28);std::memcpy(r.data()+0x20,&sentinel,8);};
 init(horunka,1001001,1);init(later,1002001,1);init(event,4202021,1);init(bad,1002001,9);
 auto oldEvent=event;std::vector<void *> rows{horunka.data(),later.data(),event.data()};
 saomd::StoryProjection state;state.unlocked={1001001};state.stages={10010011};
 assert(saomd::projectStoryLevels(&rows,state)==2);assert(horunka[5]==1&&later[5]==0&&event==oldEvent);
 state.clearedStages={100100101};state.stages.insert(10020011);assert(saomd::projectStoryLevels(&rows,state)==2);
 assert(later[5]==1&&saomd::scoutRead<std::int32_t>(horunka.data(),12)==1);auto saved=horunka;
 assert(saomd::projectStoryLevels(&rows,state)==2&&horunka==saved); // reopening cannot add counters
 rows.push_back(bad.data());horunka[5]=0;saved=horunka;try{saomd::projectStoryLevels(&rows,state);assert(false);}catch(const std::invalid_argument &){}
 assert(horunka==saved);assert(!saomd::chapterPlayable(1001,1003,1,state));assert(saomd::chapterPlayable(1001,1002,1,state));
 // A real Chapter1 tap may repair only a missing native guide target. It
 // cannot clear a quest, replace a nonzero target, or admit a locked chapter.
 alignas(8)std::array<unsigned char,0x3a8> guide{};auto emptyGuide=guide;
 saomd::StoryProjection first;first.stages={10010011};
 assert(saomd::storyWorldAvailable(1001,first));
 assert(!saomd::storyWorldAvailable(1002,first)&&!saomd::storyWorldAvailable(1003,first));
 assert(!saomd::storyArchiveEntryAvailable(1002002,first));
 auto worlds=first;worlds.unlocked={1002002,saomd::firstAloQuest};
 assert(!saomd::storyWorldAvailable(1002,worlds)&&!saomd::storyArchiveEntryAvailable(1002002,worlds));
 worlds.cleared={1002002,1014003};
 assert(saomd::storyWorldAvailable(1002,worlds)&&!saomd::storyWorldAvailable(1003,worlds));
 assert(saomd::storyArchiveEntryAvailable(1002002,worlds)&&!saomd::storyArchiveEntryAvailable(saomd::firstAloQuest,worlds));
 assert(saomd::storyChapterAnimationAvailable(1015,worlds)&&!saomd::storyChapterAnimationAvailable(1031,worlds));
 worlds.cleared.insert(saomd::firstAloQuest);worlds.cleared.insert(1025002);worlds.unlocked.insert(saomd::firstGgoQuest);
 assert(saomd::storyWorldAvailable(1003,worlds)&&saomd::storyArchiveEntryAvailable(saomd::firstAloQuest,worlds));
 assert(!saomd::storyChapterAnimationAvailable(1015,worlds)&&saomd::storyChapterAnimationAvailable(1031,worlds));
 assert(saomd::storyArchiveChapterAvailable(1002,worlds)&&!saomd::storyArchiveChapterAvailable(1003,worlds));
 assert(!saomd::storyArchiveChapterAvailable(1031,worlds)&&!saomd::storyChapterAnimationAvailable(1001,worlds));
 saomd::StoryProjection newChapter;
 newChapter.unlocked={1002001};
 assert(saomd::storyChapterAnimationAvailable(1002,newChapter)&&!saomd::storyArchiveChapterAvailable(1002,newChapter));
 newChapter.cleared={1002001};
 assert(!saomd::storyChapterAnimationAvailable(1002,newChapter)&&saomd::storyArchiveChapterAvailable(1002,newChapter));
 assert(saomd::storyArchiveEntryAvailable(4801001,worlds)); // This gate is only for the main-story archive.
 assert(!saomd::repairMissingChapterGuideTarget(guide.data(),1002,1002,1001,1002,1,first)&&guide==emptyGuide);
 assert(!saomd::repairMissingChapterGuideTarget(guide.data(),1001,1002,1001,1001,1,first)&&guide==emptyGuide);
 assert(!saomd::repairMissingChapterGuideTarget(guide.data(),1001,1001,1001,1001,2,first)&&guide==emptyGuide);
 assert(saomd::repairMissingChapterGuideTarget(guide.data(),1001,1001,1001,1001,1,first));
 assert(saomd::scoutRead<std::uint32_t>(guide.data(),0x39c)==1001);
 for(unsigned i=0;i<guide.size();++i)if(i<0x39c||i>=0x3a0)assert(guide[i]==emptyGuide[i]);
 auto repaired=guide;assert(!saomd::repairMissingChapterGuideTarget(guide.data(),1002,1002,1001,1002,1,state)&&guide==repaired);
 assert(first.stages==std::set<std::uint32_t>{10010011}&&first.cleared.empty()&&first.clearedStages.empty()&&first.objectives.empty());
 struct Node{std::uintptr_t left=0,right=0,parent=0,black=1;std::uint32_t key=1001,pad=0;std::vector<void *> rows;};
 struct Tree{Node *begin,*root;std::uint64_t count;};static_assert(offsetof(Node,rows)==0x28);
 alignas(8)std::array<unsigned char,20> area{};std::uint32_t world=1001,chapter=1002,level=1;
 std::memcpy(area.data(),&world,4);std::memcpy(area.data()+4,&chapter,4);std::memcpy(area.data()+8,&level,4);
 area[13]=area[14]=1;area[15]=3;area[16]=1;area[17]=area[18]=1;Node areaNode;Tree areaTree{&areaNode,&areaNode,1};areaNode.parent=reinterpret_cast<std::uintptr_t>(&areaTree)+8;areaNode.rows={area.data()};
 auto before=area;saomd::StoryProjection locked;
 assert(saomd::projectStoryAreas(&areaTree,locked)==1);assert(area[17]==0&&area[18]==0&&area[16]==1&&area[15]==3);
 assert(area[13]==0&&area[14]==0);for(unsigned i=0;i<20;++i)if(i!=13&&i!=14&&i!=17&&i!=18)assert(area[i]==before[i]);
 assert(saomd::projectStoryAreas(&areaTree,state)==1);assert(area[17]==1&&area[18]==0);
 alignas(8)std::array<unsigned char,8> chapterRow{};std::memcpy(chapterRow.data(),&chapter,4);chapterRow[4]=3;chapterRow[5]=1;
 Node chapterNode;Tree chapterTree{&chapterNode,&chapterNode,1};chapterNode.parent=reinterpret_cast<std::uintptr_t>(&chapterTree)+8;chapterNode.rows={chapterRow.data()};
 assert(saomd::projectStoryChapters(&chapterTree,locked)==1&&chapterRow[5]==0&&chapterRow[4]==3);
 assert(saomd::projectStoryChapters(&chapterTree,state)==1&&chapterRow[5]==1);
 struct Trophy{std::uintptr_t left=0,right=0,parent=0;unsigned char black=1,id=1,clear=0,pad[5]{};};
 struct TrophyTree{Trophy *begin,*root;std::uint64_t count;};static_assert(offsetof(Trophy,id)==0x19);
 Trophy trophy;auto tree=reinterpret_cast<TrophyTree *>(horunka.data()+0x20);tree->begin=tree->root=&trophy;tree->count=1;trophy.parent=reinterpret_cast<std::uintptr_t>(tree)+8;
 rows={horunka.data()};state.objectives[100100101]={1,2};assert(saomd::projectStoryLevels(&rows,state)==1&&trophy.clear==1);
 trophy.clear=0;state.clearedStages.clear();assert(saomd::projectStoryLevels(&rows,state)==1&&trophy.clear==0); // no clear, no projection
 trophy.clear=1;std::int32_t fake=12;std::memcpy(horunka.data()+12,&fake,4);assert(saomd::projectStoryLevels(&rows,state)==1&&trophy.clear==0&&saomd::scoutRead<std::int32_t>(horunka.data(),12)==0);
 state.clearedStages.insert(100100101);trophy.id=3;assert(saomd::projectStoryLevels(&rows,state)==1&&trophy.clear==0); // unproved all-enemies slot
 trophy.id=4;horunka[5]=0;saved=horunka;try{saomd::projectStoryLevels(&rows,state);assert(false);}catch(const std::invalid_argument &){}
 assert(horunka==saved&&trophy.clear==0); // malformed trophy cannot partly unlock the row
 saomd::ExtraQuestClear extra{91000,3};extra.merge({120000,4});extra.merge({86000,0});
 assert(extra.bestMilliseconds==86000&&extra.trophies==7);
 auto eventTree=reinterpret_cast<TrophyTree *>(event.data()+0x20);
 Trophy eventTrophy,extraTrophies[2];
 eventTrophy.id=1;eventTrophy.parent=reinterpret_cast<std::uintptr_t>(eventTree)+8;
 eventTree->begin=eventTree->root=&eventTrophy;eventTree->count=1;
 event[0x19]=3;auto oldStatus=event[5];
 auto insert=[&](void *owner,std::uint8_t slot)->unsigned char *{
  assert(owner==eventTree&&slot>=2&&slot<=3);
  auto &node=extraTrophies[slot-2];node.id=slot;return reinterpret_cast<unsigned char *>(&node);
 };
 assert(!saomd::projectExtraQuestLevel(event.data(),4202021,2,extra,1,insert));
 assert(!saomd::projectExtraQuestLevel(horunka.data(),1001001,1,extra,1,insert));
 assert(saomd::projectExtraQuestLevel(event.data(),4202021,1,extra,1,insert));
 assert(event[0x19]==1&&event[5]==oldStatus&&saomd::scoutRead<std::int32_t>(event.data(),12)==1);
 assert(eventTrophy.clear==1&&extraTrophies[0].clear==1&&extraTrophies[1].clear==1);
 auto completedEvent=event;
 assert(saomd::projectExtraQuestLevel(event.data(),4202021,1,extra,3,insert)&&event==completedEvent);
 saomd::StoryProjection empty;auto totals=saomd::chapterTrophies(1001,1,empty);
 assert(totals.known&&totals.earned==0&&totals.total==3);
 totals=saomd::chapterTrophies(1002,1,empty);assert(totals.known&&totals.earned==0&&totals.total==18); // no template 12/20
 empty.clearedStages.insert(100200101);empty.objectives[100200101]={1,2};
 totals=saomd::chapterTrophies(1002,1,empty);assert(totals.earned==2&&totals.total==18);
 assert(saomd::chapterTrophies(1002,2,empty).earned==0); // Normal cannot grant Hard trophies
 empty.objectives[100200101].insert(3);assert(saomd::chapterTrophies(1002,1,empty).earned==3);
 empty.clearedStages.clear();assert(saomd::chapterTrophies(1002,1,empty).earned==0);
 assert(!saomd::chapterTrophies(1002,0,empty).known&&!saomd::chapterTrophies(0,1,empty).known);
 assert(!saomd::chapterComplete(1001,1,empty)&&!saomd::chapterComplete(1002,1,empty));
 saomd::StoryProjection completed;
 for(auto q:saomd::StoryQuestMasters)if(q.chapter==1002){completed.cleared.insert(q.quest);if(!q.story){completed.clearedStages.insert(q.quest*100+1);completed.objectives[q.quest*100+1]={1,2,3};}}
 assert(saomd::chapterComplete(1002,1,completed)&&!saomd::chapterComplete(1002,2,completed));
 for(auto q:saomd::StoryQuestMasters)if(q.chapter==1002&&q.story){completed.cleared.erase(q.quest);break;}
 assert(!saomd::chapterComplete(1002,1,completed)); // all trophies do not fabricate a story clear
 // A transferred installation starts with an empty native trophy tree and no
 // local clear queue. Restore only the server-proved Normal slots, once.
 alignas(8)std::array<unsigned char,96> transferred{},transferredHard{};
 init(transferred,1001001,1);init(transferredHard,1001001,2);
 Trophy restoredOne,restoredThree;restoredOne.id=1;restoredThree.id=3;
 auto restoredTree=reinterpret_cast<TrophyTree *>(transferred.data()+0x20);
 unsigned insertions=0;
 auto restoreSlot=[&](void *owner,std::uint8_t slot){
  assert(owner==restoredTree&&(slot==1||slot==3));++insertions;
  auto &node=slot==1?restoredOne:restoredThree;
  if(slot==1){restoredTree->begin=restoredTree->root=&node;node.parent=reinterpret_cast<std::uintptr_t>(owner)+8;}
  else{restoredOne.right=reinterpret_cast<std::uintptr_t>(&node);node.parent=reinterpret_cast<std::uintptr_t>(&restoredOne);}
  ++restoredTree->count;return reinterpret_cast<unsigned char *>(&node);
 };
 saomd::StoryProjection transferredState;transferredState.stages={10010011,10010012};
 transferredState.clearedStages={100100101};transferredState.objectives[100100101]={1,3};
 rows={transferred.data(),transferredHard.data()};
 assert(saomd::projectStoryLevels(&rows,transferredState,restoreSlot)==2);
 assert(insertions==2&&restoredOne.clear==1&&restoredThree.clear==1);
 assert(saomd::scoutRead<std::int32_t>(transferred.data(),12)==1);
 assert(saomd::scoutRead<std::int32_t>(transferredHard.data(),12)==0);
 assert(saomd::projectStoryLevels(&rows,transferredState,restoreSlot)==2&&insertions==2);
 std::puts("PASS: main-story clear projection, transfer trophy restoration, difficulty isolation, replay and validate-before-write checks.");
}
