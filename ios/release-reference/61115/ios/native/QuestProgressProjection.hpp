#pragma once
#include "NativeQuestProgress.hpp"
#include "StoryQuestCatalog.hpp"
#include "QuestRewardCatalog.hpp"
#include <array>
#include <set>
#include <map>
namespace saomd {
struct StoryProjection {std::set<std::uint32_t> unlocked,cleared,stages,clearedStages;std::map<std::uint32_t,std::set<unsigned>> objectives;};
inline constexpr std::uint32_t firstAloQuest=1015001, firstGgoQuest=1031001;
inline bool storyWorldAvailable(std::uint32_t world,const StoryProjection &state){
 switch(world){
  case 1001:return true;
  case 1002:return state.unlocked.count(firstAloQuest)&&state.cleared.count(1014003);
  case 1003:return storyWorldAvailable(1002,state)&&state.unlocked.count(firstGgoQuest)&&state.cleared.count(1025002);
  default:return false;
 }
}
inline bool storyArchiveEntryAvailable(std::uint32_t quest,const StoryProjection &state){
 auto master=storyQuestMaster(quest);
 return !master||state.cleared.count(quest);
}
inline bool storyArchiveChapterAvailable(std::uint32_t chapter,const StoryProjection &state){
 return std::any_of(std::begin(StoryQuestMasters),std::end(StoryQuestMasters),[&](const auto &quest){
  return quest.chapter==chapter&&state.cleared.count(quest.quest);
 });
}
inline bool storyChapterAnimationAvailable(std::uint32_t chapter,const StoryProjection &state){
 // Chapter 1 is directed by the opening tutorial.
 if(chapter==1001||storyArchiveChapterAvailable(chapter,state))return false;
 for(const auto &quest:StoryQuestMasters)if(quest.chapter==chapter)
  return storyWorldAvailable(quest.world,state)&&state.unlocked.count(quest.quest);
 return false;
}
struct ChapterTrophies {unsigned earned=0,total=0;bool known=false;};
inline ChapterTrophies chapterTrophies(std::uint32_t chapter,unsigned difficulty,const StoryProjection &state){
 ChapterTrophies out;if(difficulty<1||difficulty>2)return out;
 for(auto q:StoryQuestMasters)if(q.chapter==chapter){
  out.known=true;if(q.story)continue;
  auto master=questRewardMaster(q.quest,difficulty);if(!master)continue;
  auto stage=q.quest*100+difficulty;auto proof=state.objectives.find(stage);
  for(auto slot:master->objectives)if(slot.slot>=1&&slot.slot<=3&&slot.type){
   ++out.total;if(state.clearedStages.count(stage)&&proof!=state.objectives.end()&&proof->second.count(slot.slot))++out.earned;
  }
 }return out;
}
inline std::vector<void *> questPointerVector(const void *vector){
 if(!vector)throw std::invalid_argument("Quest vector unavailable");
 auto begin=scoutRead<std::uintptr_t>(vector,0),end=scoutRead<std::uintptr_t>(vector,8),capacity=scoutRead<std::uintptr_t>(vector,16);
 if((!begin&&(end||capacity))||(begin&&(begin%8||end%8||capacity%8||end<begin||capacity<end))||(end-begin)/8>50000)throw std::invalid_argument("Invalid quest pointer vector");
 std::vector<void *> out;for(auto p=begin;p<end;p+=8){auto value=scoutRead<void *>(reinterpret_cast<void *>(p),0);if(!value||reinterpret_cast<std::uintptr_t>(value)%4)throw std::invalid_argument("Invalid quest record");out.push_back(value);}return out;
}
struct QuestScalarEdit {void *object;bool playable,clear;};
// Validate the entire vector before writing any row. Only proven main-story
// identities participate; event quests and every formation/character are ignored.
using StoryTrophyInserter=std::function<unsigned char *(void *,std::uint8_t)>;
inline unsigned projectStoryLevels(const void *vector,const StoryProjection &state,const StoryTrophyInserter &insertTrophy={}){
 std::vector<QuestScalarEdit> edits;
 std::vector<std::pair<unsigned char *,bool>> trophyEdits;
 std::vector<std::pair<void *,std::uint8_t>> missingTrophies;
 for(auto object:questPointerVector(vector)){
  auto key=scoutRead<std::uint32_t>(object,0);if(!storyQuestMaster(key))continue;
  auto level=scoutRead<std::uint8_t>(object,4),playable=scoutRead<std::uint8_t>(object,5);
  auto plays=scoutRead<std::int32_t>(object,8),clears=scoutRead<std::int32_t>(object,12);
  if(level<1||level>2||playable>1||plays<0||clears<0)throw std::invalid_argument("Invalid original story record");
  edits.push_back({object,state.stages.count(key*10+level)!=0,state.clearedStages.count(key*100+level)!=0});
  auto stage=key*100+level;auto proof=state.objectives.find(stage);
  {
   unsigned last=0;std::set<unsigned> present;
   for(auto node:nativeQuestTree(static_cast<unsigned char *>(object)+0x20,256)){
    auto id=scoutRead<std::uint8_t>(node,0x19),flag=scoutRead<std::uint8_t>(node,0x1a);
    if(id<1||id>3||id<=last||flag>1)throw std::invalid_argument("Invalid original trophy record");last=id;
    present.insert(id);
    bool earned=state.clearedStages.count(stage)&&proof!=state.objectives.end()&&proof->second.count(id);
    trophyEdits.emplace_back(const_cast<unsigned char *>(static_cast<const unsigned char *>(node))+0x1a,earned);
   }
   if(insertTrophy&&state.clearedStages.count(stage)&&proof!=state.objectives.end())
    for(auto slot:proof->second){
     if(slot<1||slot>3)throw std::invalid_argument("Invalid saved trophy slot");
     if(!present.count(slot))missingTrophies.emplace_back(static_cast<unsigned char *>(object)+0x20,slot);
    }
  }
 }
 for(auto missing:missingTrophies){auto node=insertTrophy(missing.first,missing.second);
  if(!node||node[0x19]!=missing.second)throw std::invalid_argument("Original trophy insertion failed");
  node[0x1a]=1;
 }
 for(auto edit:trophyEdits)*edit.first=edit.second;
 for(auto edit:edits){auto bytes=static_cast<unsigned char *>(edit.object);bytes[5]=edit.playable;
  auto plays=scoutRead<std::int32_t>(bytes,8),clears=scoutRead<std::int32_t>(bytes,12);
  plays=edit.clear?std::max(1,plays):0;clears=edit.clear?std::max(1,clears):0;
  std::memcpy(bytes+8,&plays,4);std::memcpy(bytes+12,&clears,4);
 }
 return static_cast<unsigned>(edits.size());
}
inline unsigned projectStoryLevelTree(const void *tree,const StoryProjection &state,const StoryTrophyInserter &insertTrophy={}){unsigned n=0;for(auto node:nativeQuestTree(tree,4096))n+=projectStoryLevels(static_cast<const unsigned char *>(node)+0x38,state,insertTrophy);return n;}
struct ExtraQuestClear {
 unsigned bestMilliseconds=0,trophies=0;
 void merge(ExtraQuestClear other){
  if(!bestMilliseconds||(other.bestMilliseconds&&other.bestMilliseconds<bestMilliseconds))bestMilliseconds=other.bestMilliseconds;
  trophies|=other.trophies;
 }
};
template<typename InsertTrophy>
inline bool projectExtraQuestLevel(void *object,std::uint32_t quest,unsigned level,const ExtraQuestClear &proof,
                                   unsigned bestRank,InsertTrophy insertTrophy){
 if(!object||!quest||!level||level>255||storyQuestMaster(quest)||!proof.bestMilliseconds||proof.trophies>7||bestRank>4||
    scoutRead<std::uint32_t>(object,0)!=quest||scoutRead<std::uint8_t>(object,4)!=level)return false;
 auto bytes=static_cast<unsigned char *>(object);
 auto plays=scoutRead<std::int32_t>(bytes,8),clears=scoutRead<std::int32_t>(bytes,12);
 if(plays<0||clears<0)return false;
 auto tree=bytes+0x20;
 std::array<unsigned char *,3> trophies{};
 for(auto node:nativeQuestTree(tree,3)){
  auto slot=scoutRead<std::uint8_t>(node,0x19);
  if(slot<1||slot>3||trophies[slot-1]||scoutRead<std::uint8_t>(node,0x1a)>1)return false;
  trophies[slot-1]=const_cast<unsigned char *>(static_cast<const unsigned char *>(node));
 }
 for(unsigned i=0;i<trophies.size();++i)if(proof.trophies&(1u<<i)){
  if(!trophies[i])trophies[i]=insertTrophy(tree,static_cast<std::uint8_t>(i+1));
  if(trophies[i]&&trophies[i][0x19]==i+1)trophies[i][0x1a]=1;
 }
 plays=std::max(1,plays);clears=std::max(1,clears);
 std::memcpy(bytes+8,&plays,4);std::memcpy(bytes+12,&clears,4);
 auto rank=bytes[0x19];if(bestRank&&(!rank||rank>bestRank))bytes[0x19]=static_cast<unsigned char>(bestRank);
 return true;
}
inline bool chapterPlayable(std::uint32_t world,std::uint32_t chapter,unsigned level,const StoryProjection &state){
 for(auto q:StoryQuestMasters)if(q.world==world&&q.chapter==chapter&&state.stages.count(q.quest*10+level))return true;return false;
}
// This is transient guide UI state, never account progression. The original
// target store51007c uses the same actual widget tag; no setup/event replay.
inline bool repairMissingChapterGuideTarget(void *guide,std::uint32_t nativeTag,std::uint32_t clicked,std::uint32_t world,std::uint32_t chapter,unsigned level,const StoryProjection &state){
 if(!guide||scoutRead<std::uint32_t>(guide,0x39c)!=0||!nativeTag||nativeTag!=clicked||chapter!=clicked||level<1||level>2||!chapterPlayable(world,chapter,level,state))return false;
 std::memcpy(static_cast<unsigned char *>(guide)+0x39c,&nativeTag,sizeof(nativeTag));return true;
}
inline bool chapterEarned(std::uint32_t world,std::uint32_t chapter,unsigned level,const StoryProjection &state,bool trophies){
 bool found=false;
 for(auto q:StoryQuestMasters)if(q.world==world&&q.chapter==chapter){
  found=true;if(q.story){if(!state.cleared.count(q.quest))return false;continue;}
  auto stage=q.quest*100+level;if(!state.clearedStages.count(stage))return false;
  if(trophies){auto proof=state.objectives.find(stage);if(proof==state.objectives.end())return false;for(unsigned slot:{1u,2u,3u})if(!proof->second.count(slot))return false;}
 }return found;
}
inline bool chapterComplete(std::uint32_t chapter,unsigned level,const StoryProjection &state){
 auto counts=chapterTrophies(chapter,level,state);
 if(!counts.known||!counts.total||counts.earned!=counts.total)return false;
 for(auto q:StoryQuestMasters)if(q.chapter==chapter)return chapterEarned(q.world,chapter,level,state,true);
 return false;
}
// UserArea20-byte layout verified against the original59a82c parser with
// one-flag-at-a-time synthetic inputs. Do not manufacture its COMPLETE flag.
inline unsigned projectStoryAreas(const void *tree,const StoryProjection &state){
 struct Edit{unsigned char *row;bool playable,hard,cleared,complete;};std::vector<Edit> edits;
 for(auto node:nativeQuestTree(tree,1024)){
  auto world=scoutRead<std::uint32_t>(node,0x20);if(world<1001||world>1003)continue;
  for(auto object:questPointerVector(static_cast<const unsigned char *>(node)+0x28)){
   auto bytes=static_cast<unsigned char *>(object);auto w=scoutRead<std::uint32_t>(bytes,0),chapter=scoutRead<std::uint32_t>(bytes,4),level=scoutRead<std::uint32_t>(bytes,8);
   if(w!=world||level<1||level>2)throw std::invalid_argument("Invalid original story area");
   for(unsigned off:{12u,13u,14u,16u,17u,18u})if(bytes[off]>1)throw std::invalid_argument("Invalid area flag");
   bool known=false;for(auto q:StoryQuestMasters)known|=q.world==world&&q.chapter==chapter;if(!known)continue;
   edits.push_back({bytes,chapterPlayable(world,chapter,level,state),chapterPlayable(world,chapter,2,state),chapterEarned(world,chapter,level,state,false),chapterEarned(world,chapter,level,state,true)});
  }
 }
 for(auto edit:edits){edit.row[13]=edit.cleared;edit.row[14]=edit.complete;edit.row[17]=edit.playable;edit.row[18]=edit.hard;}return static_cast<unsigned>(edits.size());
}
inline unsigned projectStoryChapters(const void *tree,const StoryProjection &state){
 std::vector<std::pair<unsigned char *,bool>> edits;
 for(auto node:nativeQuestTree(tree,1024)){
  auto world=scoutRead<std::uint32_t>(node,0x20);if(world<1001||world>1003)continue;
  for(auto object:questPointerVector(static_cast<const unsigned char *>(node)+0x28)){
   auto bytes=static_cast<unsigned char *>(object);auto chapter=scoutRead<std::uint32_t>(bytes,0);if(bytes[5]>1)throw std::invalid_argument("Invalid chapter flag");
   bool known=false;for(auto q:StoryQuestMasters)known|=q.world==world&&q.chapter==chapter;if(known)edits.emplace_back(bytes,chapterPlayable(world,chapter,1,state));
  }
 }
 for(auto edit:edits)edit.first[5]=edit.second;return static_cast<unsigned>(edits.size());
}
}
