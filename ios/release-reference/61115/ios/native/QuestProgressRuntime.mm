#include "QuestProgressRuntime.h"
#include "QuestCompletionProof.hpp"
#include "QuestProgressProjection.hpp"
#include "QuestObjectiveEvidence.hpp"
#include "QuestRankRuntime.h"
#include "QuestRankData.hpp"
#include "RankingStoryMilestones.hpp"
#include "NativeJSON.hpp"
#include "NativeFormationData.hpp"
#import "../backend/SAOQuestClearQueue.h"
#import "../backend/SAORequestContract.h"
#include "frida-gum.h"
#include <array>
#include <cstddef>
namespace {
struct Runtime;
struct Tag {Runtime *runtime;unsigned kind;};
using ArchiveRows=std::vector<std::uint32_t>;
using ArchiveList=void (*)(void *,const ArchiveRows &,bool,std::uint32_t);
using ArchiveAppend=void (*)(void *,void *);
using ArchiveInit=void (*)(void *,std::uint32_t,std::uint32_t,std::uint32_t);
constexpr std::uintptr_t originalArchiveInit=0x115f9c;
constexpr std::size_t eventArchiveChapterLimit=2048;
struct ArchiveTree {
 void *begin=&root;
 void *root=nullptr;
 std::uint64_t size=0;
};
static_assert(sizeof(ArchiveTree)==24&&offsetof(ArchiveTree,root)==8);
void swapArchiveTrees(void *left,void *right) noexcept {
 auto put=[](void *to,const ArchiveTree &tree){
  auto sentinel=static_cast<unsigned char *>(to)+8;
  auto value=tree;
  if(tree.root)std::memcpy(static_cast<unsigned char *>(tree.root)+0x10,&sentinel,sizeof(sentinel));
  else value.begin=sentinel;
  std::memcpy(to,&value,sizeof(value));
 };
 auto original=saomd::scoutRead<ArchiveTree>(left,0);
 auto projected=saomd::scoutRead<ArchiveTree>(right,0);
 put(right,original);
 put(left,projected);
}
struct ArchiveTreeScope {
 std::uintptr_t image;
 ArchiveTree projected;
 void *stock=nullptr;
 ~ArchiveTreeScope(){
  if(stock)swapArchiveTrees(stock,&projected);
  reinterpret_cast<void (*)(void *,void *)>(image+0x116808)(&projected,projected.root);
 }
 void apply(void *source) noexcept {
  swapArchiveTrees(source,&projected);
  stock=source;
 }
};
bool eventStoryHasPointMilestone(std::uint32_t quest){
 return std::any_of(std::begin(saomd::RankingStoryMilestones),std::end(saomd::RankingStoryMilestones),
  [quest](const auto &row){return row.quest==quest;});
}
bool extraNumber(id n,long long low,long long high){
 return [n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&
  [n doubleValue]==[n longLongValue]&&[n longLongValue]>=low&&[n longLongValue]<=high;
}
struct Runtime {
 GumInterceptor *gum;std::uintptr_t image;SAOBackendClient *__strong client;BOOL(^__strong current)(void);
 NSDictionary *__strong owner,*__strong progress;SAOQuestClearQueue *__strong queue;
 saomd::QuestCompletionProof battle;saomd::StoryProjection projection;
 std::array<GumInvocationListener *,13> listeners{};std::array<Tag,13> tags{};
 ArchiveList originalArchiveList=nullptr;
 ArchiveAppend originalArchiveAppend=nullptr;
 ArchiveInit originalArchiveInitializer=nullptr;
 std::set<std::uint32_t> requestedDirections;
 std::map<std::uint32_t,std::uint32_t> playedEventStories;
 unsigned worldProjections=0,archiveProjections=0,eventStoryRows=0,directionsPlayed=0;
 bool busy=false,recovered=false,retryQueued=false;unsigned backoff=5;
 unsigned observed=0,acknowledged=0,matched=0,stories=0,submitted=0,saved=0,projections=0,rejections=0,failures=0,objectiveDeliveries=0;
 unsigned chapterLabels=0,lastChapter=0,lastDifficulty=0,lastEarned=0,lastTotal=0;
 unsigned questLabels=0,lastQuestLabel=0,chapterAvailabilityRepairs=0,chapterGuideEntries=0,chapterGuideClicks=0,chapterGuideTargetRetries=0,chapterGuideTargetRecoveries=0;
 std::map<std::pair<std::uint32_t,unsigned>,saomd::ExtraQuestClear> extraClears;
 bool extraLoaded=false;unsigned extraProjected=0;
 NSDictionary *__strong chapterGuideObservation;
 void *api(){return reinterpret_cast<void *(*)()>(image+0x3fbe0c)();}
 bool valid(void *a=nullptr){return NSThread.isMainThread&&current()&&[[client existingPublicOwner:nil]isEqual:owner]&&(!a||api()==a);}
 bool closure(const void *c,std::uintptr_t table){return c&&saomd::scoutRead<std::uintptr_t>(c,0)==image+table&&valid(saomd::scoutRead<void *>(c,8));}
 saomd::StoryTrophyInserter trophyInserter(){return [this](void *tree,std::uint8_t slot){
  const auto *key=&slot;std::uintptr_t scratch=0;
  return reinterpret_cast<unsigned char *(*)(void *,const std::uint8_t *,const void *,const std::uint8_t **,void *)>(image+0x2772c)(
   tree,&slot,reinterpret_cast<const void *>(image+0xee2b08),&key,&scratch);
 };}
 void projectWorlds(void *vector){
  if(!vector)return;
  auto begin=saomd::scoutRead<const std::uint32_t *>(vector,0);
  auto end=saomd::scoutRead<const std::uint32_t *>(vector,8);
  auto capacity=saomd::scoutRead<const std::uint32_t *>(vector,16);
  auto startAddress=reinterpret_cast<std::uintptr_t>(begin);
  auto endAddress=reinterpret_cast<std::uintptr_t>(end);
  auto capacityAddress=reinterpret_cast<std::uintptr_t>(capacity);
  if((!begin&&(end||capacity))||startAddress%4||endAddress%4||capacityAddress%4||
     endAddress<startAddress||capacityAddress<endAddress||endAddress-startAddress>128)return;
  ArchiveRows worlds;
  for(auto world:{1001u,1002u,1003u})
   if(saomd::storyWorldAvailable(world,projection))worlds.push_back(world);
  for(auto p=begin;p!=end;++p)
   if(*p<1001||*p>1003)worlds.push_back(*p);
  if(begin&&std::equal(worlds.begin(),worlds.end(),begin,end))return;
  // This is the same vector assignment used by the original GameApi response.
  reinterpret_cast<void (*)(void *,const std::uint32_t *,const std::uint32_t *)>(image+0x61240)(
   vector,worlds.data(),worlds.data()+worlds.size());
  ++worldProjections;
 }
 NSString *directionKey(std::uint32_t chapter){
  return [NSString stringWithFormat:@"SAOMDStoryUnlock/%@/%u",owner[@"player_id"],chapter];
 }
 NSString *playedEventStoriesKey(){
  return [@"SAOMDPlayedEventStories/" stringByAppendingString:owner[@"player_id"]];
 }
 void readPlayedEventStories(){
  NSArray *saved=[NSUserDefaults.standardUserDefaults arrayForKey:playedEventStoriesKey()];
  if(saved.count>eventArchiveChapterLimit)return;
  for(id row in saved){
   if(![row isKindOfClass:NSDictionary.class]||!extraNumber(row[@"event_id"],1,INT32_MAX)||
      !extraNumber(row[@"quest_id"],1,INT32_MAX))continue;
   playedEventStories.emplace([row[@"quest_id"]unsignedIntValue],[row[@"event_id"]unsignedIntValue]);
  }
 }
 std::uint32_t originalEventStoryChapter(std::uint32_t event,std::uint32_t quest){
  auto master=reinterpret_cast<void *(*)()>(image+0x66409c)();
  if(!master)return 0;
  auto row=reinterpret_cast<const unsigned char *(*)(void *,std::uint32_t)>(image+0x1390c)(master,quest);
  if(!row||!reinterpret_cast<const void *(*)(void *,std::uint32_t,std::uint32_t)>(image+0x20684)(master,quest,event)||
     !reinterpret_cast<bool (*)(void *,std::uint32_t)>(image+0x1154e8)(nullptr,quest))return 0;
  auto relative=saomd::scoutRead<std::int32_t>(row,0);
  if(!relative||relative<-(16<<20)||relative>(16<<20))return 0;
  auto table=row-relative;
  auto tableSize=saomd::scoutRead<std::uint16_t>(table,0);
  auto rowSize=saomd::scoutRead<std::uint16_t>(table,2);
  if(tableSize<16||tableSize>128||rowSize<4||rowSize>512)return 0;
  auto field=[&](unsigned index,unsigned width){
   auto offset=saomd::scoutRead<std::uint16_t>(table,4+2*index);
   return offset>=4&&offset+width<=rowSize?offset:0;
  };
  auto world=field(0,4),identity=field(3,4),chapter=field(4,4),kind=field(5,1);
  if(!world||!identity||!chapter||!kind||saomd::scoutRead<std::uint32_t>(row,world)!=9001||
     saomd::scoutRead<std::uint32_t>(row,identity)!=quest||saomd::scoutRead<std::uint8_t>(row,kind)!=3)return 0;
  return saomd::scoutRead<std::uint32_t>(row,chapter);
 }
 void rememberEventStoryFinish(std::uint32_t quest,std::uint32_t event){
  if(!event||playedEventStories.size()>=eventArchiveChapterLimit||playedEventStories.count(quest)||
     eventStoryHasPointMilestone(quest)||!originalEventStoryChapter(event,quest))return;
  playedEventStories.emplace(quest,event);
  NSMutableArray *saved=[NSMutableArray arrayWithCapacity:playedEventStories.size()];
  for(const auto &[id,originalEvent]:playedEventStories)
   [saved addObject:@{@"quest_id":@(id),@"event_id":@(originalEvent)}];
  [NSUserDefaults.standardUserDefaults setObject:saved forKey:playedEventStoriesKey()];
 }
 void projectEventStoryArchive(ArchiveTreeScope &scope){
  auto earned=sao_verified_event_story_unlocks();
  if(earned.empty()&&playedEventStories.empty())return;
  std::map<std::uint32_t,ArchiveRows> chapters;
  auto add=[&](std::uint32_t event,std::uint32_t quest){
   if(auto chapter=originalEventStoryChapter(event,quest))chapters[chapter].push_back(quest);
  };
  for(const auto &[event,quest]:earned)add(event,quest);
  for(const auto &[quest,event]:playedEventStories)
   if(!eventStoryHasPointMilestone(quest))add(event,quest);
  if(chapters.empty())return;
  auto game=api();
  if(!game)return;
  auto source=static_cast<unsigned char *>(game)+0x650;
  // Archive reads a private snapshot of the stock chapter map and also uses
  // the source map to decide whether its original event story tab is visible.
  for(const auto node:saomd::nativeQuestTree(source,eventArchiveChapterLimit)){
   auto begin=saomd::scoutRead<std::uintptr_t>(node,0x28),end=saomd::scoutRead<std::uintptr_t>(node,0x30);
   auto capacity=saomd::scoutRead<std::uintptr_t>(node,0x38);
   if((!begin&&(end||capacity))||begin%4||end%4||capacity%4||end<begin||capacity<end||
      end-begin>4096*sizeof(std::uint32_t))return;
  }
  auto nativeCopy=reinterpret_cast<void (*)(void *,void *,void *)>(image+0x116db8);
  nativeCopy(&scope.projected,saomd::scoutRead<void *>(source,0),source+8);
  auto chapterNode=reinterpret_cast<unsigned char *(*)(void *,const std::uint32_t *,const void *,const std::uint32_t **,void *)>(image+0x37d548);
  auto setRows=reinterpret_cast<void (*)(void *,const std::uint32_t *,const std::uint32_t *)>(image+0x61240);
  unsigned added=0;
  for(auto &[chapter,quests]:chapters){
   auto key=&chapter;
   std::uintptr_t scratch=0;
   auto node=chapterNode(&scope.projected,key,reinterpret_cast<const void *>(image+0xeb7098),&key,&scratch);
   auto vector=node+0x28;
   auto begin=saomd::scoutRead<const std::uint32_t *>(vector,0),end=saomd::scoutRead<const std::uint32_t *>(vector,8);
   ArchiveRows merged;
   if(begin)merged.assign(begin,end);
   auto before=merged.size();
   for(auto quest:quests)
    if(std::find(merged.begin(),merged.end(),quest)==merged.end())merged.push_back(quest);
   if(merged.size()==before)continue;
   setRows(vector,merged.data(),merged.data()+merged.size());
   added+=merged.size()-before;
  }
  if(added){eventStoryRows=added;scope.apply(source);}
 }
 bool acceptExtra(NSDictionary *reply){
  @try{
   auto rows=reply[@"clears"];
   if(![reply[@"scope"]isEqual:@"registered-extra-quest-progress"]||![reply[@"player_id"]isEqual:owner[@"player_id"]]||
      ![reply[@"version"]isEqual:@1]||![rows isKindOfClass:NSArray.class]||[rows count]>7000)return false;
   decltype(extraClears) fresh;
   for(id row in rows){
    if(![row isKindOfClass:NSDictionary.class]||!extraNumber(row[@"quest_id"],1,21474836)||
       !extraNumber(row[@"difficulty"],1,255)||!extraNumber(row[@"best_duration_ms"],1,86400000)||!extraNumber(row[@"trophies"],0,7))return false;
    auto key=std::make_pair([row[@"quest_id"]unsignedIntValue],[row[@"difficulty"]unsignedIntValue]);
    if(!fresh.emplace(key,saomd::ExtraQuestClear{[row[@"best_duration_ms"]unsignedIntValue],[row[@"trophies"]unsignedIntValue]}).second)return false;
   }
   for(const auto &entry:fresh)extraClears[entry.first].merge(entry.second);
   projectShadowyCastleClears();
   return true;
  }@catch(NSException *){return false;}
 }
 void fetchExtra(){
  if(!valid()||extraLoaded)return;
  [client readPath:@"/saomd-rank/extra-progress" completion:^(NSDictionary *reply,NSError *error){
   if(!valid())return;
   extraLoaded=!error&&acceptExtra(reply);
   if(!extraLoaded)dispatch_after(dispatch_time(DISPATCH_TIME_NOW,15*NSEC_PER_SEC),dispatch_get_main_queue(),^{fetchExtra();});
  }];
 }
 void projectExtraRecord(void *record,std::uint32_t quest,unsigned difficulty){
  auto it=extraClears.find({quest,difficulty});if(it==extraClears.end())return;
  auto master=saomd::questRewardMaster(quest,difficulty);if(!master)return;
  auto best=saomd::originalQuestRank(*master,it->second.bestMilliseconds/1000.0);
  if(saomd::projectExtraQuestLevel(record,quest,difficulty,it->second,best,[this](void *tree,std::uint8_t slot){
   const auto *key=&slot;std::uintptr_t scratch=0;
   // The original quest parser uses this Darwin map insertion for each trophy byte.
   return reinterpret_cast<unsigned char *(*)(void *,const std::uint8_t *,const void *,const std::uint8_t **,void *)>(image+0x2772c)(
    tree,&slot,reinterpret_cast<const void *>(image+0xee2b08),&key,&scratch);
  }))++extraProjected;
 }
 void projectExtra(std::uint32_t quest,unsigned difficulty){
  if(!extraClears.count({quest,difficulty}))return;
  auto a=api();if(!a)return;
  auto record=reinterpret_cast<void *(*)(void *,std::uint32_t,unsigned)>(image+0x3ff004)(a,quest,difficulty);
  projectExtraRecord(record,quest,difficulty);
 }
 void projectShadowyCastleClears(){
  auto a=api();if(!a)return;
  auto rows=reinterpret_cast<const void *(*)(void *,uint32_t)>(image+0x412e74)(a,saomd::shadowyCastleEvent);
  if(!rows)return;
  try{
   // The Floor Clearing area cards read the event's own UserQuest rows.
   for(auto row:saomd::questPointerVector(rows)){
    auto quest=saomd::scoutRead<uint32_t>(row,0);
    if(saomd::shadowyCastleQuest(quest)&&saomd::scoutRead<uint32_t>(row,0x50)==saomd::shadowyCastleEvent)
     projectExtraRecord(row,quest,1);
   }
  }catch(...){++rejections;}
 }
 void retry(){if(retryQueued||!valid())return;retryQueued=true;auto delay=backoff;backoff=std::min(30u,backoff+5);
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW,static_cast<int64_t>(delay)*NSEC_PER_SEC),dispatch_get_main_queue(),^{retryQueued=false;if(valid())tick();});}
 bool accept(NSDictionary *reply){
  if(!valid()||!SAOValidStoryProgress(reply,owner[@"player_id"]))return false;
  saomd::StoryProjection state;
  for(NSNumber *n in reply[@"unlockedQuestIds"])state.unlocked.insert(n.unsignedIntValue);
  for(NSNumber *n in reply[@"clearedQuestIds"])state.cleared.insert(n.unsignedIntValue);
  for(NSNumber *n in reply[@"unlockedStageIds"])state.stages.insert(n.unsignedIntValue);
  id stages=reply[@"clearedBattleStageIds"];
  if(stages&&![stages isKindOfClass:NSArray.class])return false;
  for(id n in stages){if(![n isKindOfClass:NSNumber.class]||[n doubleValue]!=[n longLongValue]||[n longLongValue]<1||[n longLongValue]>INT32_MAX)return false;
   auto stage=[n unsignedIntValue];if(!state.cleared.count(stage/100)||stage%100<1||stage%100>2)return false;state.clearedStages.insert(stage);}
  for(NSNumber *n in progress[@"clearedBattleStageIds"]){auto stage=n.unsignedIntValue;
   if(state.cleared.count(stage/100))state.clearedStages.insert(stage);
  }
  // The server retains each earned trophy after its reward is collected.
  // A transferred installation has no local completion queue to recover it from.
  // Clear acknowledgements from older server responses may omit the read-only
  // achievement extension. Preserve the last account-owned server snapshot.
  id savedObjectives=reply[@"storyObjectives"]?:progress[@"storyObjectives"];
  if(savedObjectives&&(![savedObjectives isKindOfClass:NSArray.class]||[savedObjectives count]>10000))return false;
  std::set<unsigned> restoredStages;
  for(id row in savedObjectives){
   if(!SAOValidStoryObjectiveSelection(row))return false;
   auto stage=[row[@"stage_id"]unsignedIntValue];
   if(!state.clearedStages.count(stage)||!restoredStages.insert(stage).second)return false;
   for(NSNumber *slot in row[@"slots"])state.objectives[stage].insert(slot.unsignedIntValue);
  }
  NSError *error=nil;NSArray *completed=[queue completed:&error];if(error||!completed)return false;
  for(NSDictionary *selection in completed)if([selection[@"clear_kind"]isEqual:@"battle"]&&state.cleared.count([selection[@"quest_id"]unsignedIntValue]))state.clearedStages.insert([selection[@"native_stage_id"]unsignedIntValue]);
  NSArray *objectives=[queue deliveredObjectives:&error];if(error||!objectives)return false;
  for(NSDictionary *row in objectives){auto stage=[row[@"stage_id"]unsignedIntValue];if(!state.clearedStages.count(stage))continue;
   for(NSNumber *slot in row[@"slots"])state.objectives[stage].insert(slot.unsignedIntValue);
  }
  NSMutableDictionary *remembered=[reply mutableCopy];
  if(savedObjectives&&!remembered[@"storyObjectives"])remembered[@"storyObjectives"]=savedObjectives;
  NSMutableArray *rememberedStages=[NSMutableArray array];for(auto stage:state.clearedStages)[rememberedStages addObject:@(stage)];
  remembered[@"clearedBattleStageIds"]=rememberedStages;
  progress=[remembered copy];projection=std::move(state);return true;
 }
 void projectCache(){
  if(!progress||!valid())return;auto a=api();NSDictionary *before=sao_read_original_formation_witness(image);if(!before)return;
  try{projectWorlds(static_cast<unsigned char *>(a)+0x208);
   projections+=saomd::projectStoryAreas(static_cast<unsigned char *>(a)+0x220,projection);
   projections+=saomd::projectStoryChapters(static_cast<unsigned char *>(a)+0x238,projection);
   projections+=saomd::projectStoryLevelTree(static_cast<unsigned char *>(a)+0x250,projection,trophyInserter());
   if(![before isEqual:sao_read_original_formation_witness(image)])++failures;
  }catch(...){++rejections;}
 }
 void enqueue(NSDictionary *selection){NSError *error=nil;if(!valid()||![queue enqueue:selection error:&error]){++failures;return;}++submitted;tick();}
 void battleReady(){if(!valid())return;auto a=api();auto uid=saomd::scoutRead<std::uint64_t>(a,0x80);
  if(!battle.ready(reinterpret_cast<std::uintptr_t>(a),uid,CFAbsoluteTimeGetCurrent()))return;
  NSError *error=nil;NSDictionary *selection=@{@"quest_id":@(battle.quest),@"native_stage_id":@(battle.canonicalStage()),@"clear_kind":@"battle"};
  auto master=saomd::questRewardMaster(battle.quest,battle.difficulty);if(!master){++rejections;return;}
  NSMutableArray *slots=[NSMutableArray array];for(auto slot:saomd::provenQuestObjectives(*master,battle.elapsed,battle.deaths,battle.allEnemiesDefeated))[slots addObject:@(slot)];
  if([queue enqueueBattle:selection objectiveSlots:slots error:&error]){battle.submitted=true;++submitted;tick();}else ++failures;
 }
 void finish(NSDictionary *reply,NSDictionary *selection,bool queueHead){
  if(!valid()||!accept(reply)){busy=false;++failures;retry();return;}
  projectCache();NSString *key=reply[@"ios_request_key"];
  [client acknowledgePath:@"/saomd-api/v1/story/clear" requestKey:key completion:^(NSDictionary *ack,NSError *error){
   busy=false;if(!valid())return;if(error){++failures;retry();return;}
   NSError *writeError=nil;
   if(queueHead&&![queue completeHead:selection error:&writeError]){++failures;retry();return;}
   ++saved;backoff=5;accept(reply);projectCache();tick();
  }];
 }
 void tick(){
  if(busy||!valid())return;busy=true;
  if(!recovered){
   [client recoverStoryClearWithCompletion:^(NSDictionary *reply,NSError *error){
    if(!valid()){busy=false;return;}if(error){busy=false;++failures;retry();return;}
    recovered=true;
    if([reply[@"pending"]isEqual:@NO]){busy=false;tick();return;}
    NSError *readError=nil;NSDictionary *head=[queue head:&readError];if(readError){busy=false;++failures;return;}
    finish(reply,reply[@"ios_selection"],[head isEqual:reply[@"ios_selection"]]);
   }];return;
  }
  NSError *readError=nil;NSDictionary *head=[queue head:&readError];if(readError){busy=false;++failures;return;}
  if(head){[client mutatePath:@"/saomd-api/v1/story/clear" body:head expectedScope:@"registered-main-story-progress" completion:^(NSDictionary *reply,NSError *error){
    if(!valid()){busy=false;return;}if(error){busy=false;++failures;retry();return;}finish(reply,head,true);
   }];return;}
  NSArray *objectives=[queue pendingObjectives:&readError];if(readError||!objectives){busy=false;++failures;return;}
  for(NSDictionary *selection in objectives){
   auto stage=[selection[@"stage_id"]unsignedIntValue];
   // Submit only after the server has acknowledged this exact difficulty.
   if(![progress[@"clearedBattleStageIds"]containsObject:selection[@"stage_id"]])continue;
   if(!saomd::storyQuestMaster(stage/100)||!saomd::questRewardMaster(stage/100,stage%100)){busy=false;++rejections;return;}
   [client submitStoryObjectives:selection completion:^(NSDictionary *reply,NSError *error){
    busy=false;if(!valid())return;NSError *writeError=nil;
    if(error||!reply||![queue acknowledgeObjectives:selection error:&writeError]){++failures;retry();return;}
    ++objectiveDeliveries;backoff=5;accept(progress);projectCache();tick();
   }];return;
  }
  [client readPath:@"/saomd-api/v1/story/progress" completion:^(NSDictionary *reply,NSError *error){busy=false;if(!valid())return;
   if(error||!accept(reply)){++failures;retry();return;}backoff=5;projectCache();
   // A first progress read can make a durable objective witness deliverable.
   for(NSDictionary *row in objectives)if([reply[@"clearedBattleStageIds"]containsObject:row[@"stage_id"]]){tick();break;}
  }];
 }
};
Runtime *installed=nullptr;
void prepareEventStoryArchive(void *view,std::uint32_t quest,std::uint32_t category,std::uint32_t character){
 auto ctx=gum_interceptor_get_current_invocation();
 auto r=static_cast<Runtime *>(gum_invocation_context_get_replacement_data(ctx));
 ArchiveTreeScope projected{r->image};
 if(view&&r->valid()&&saomd::scoutRead<std::uintptr_t>(view,0)==r->image+0x10e9538){
  r->eventStoryRows=0;
  try{r->projectEventStoryArchive(projected);}catch(...){++r->rejections;}
 }
 r->originalArchiveInitializer(view,quest,category,character);
}
void presentArchive(void *view,const ArchiveRows &rows,bool mainStory,std::uint32_t category){
 auto ctx=gum_interceptor_get_current_invocation();
 auto r=static_cast<Runtime *>(gum_invocation_context_get_replacement_data(ctx));
 if(!mainStory||!view||!r->valid()||saomd::scoutRead<std::uintptr_t>(view,0)!=r->image+0x10e9538){
  r->originalArchiveList(view,rows,mainStory,category);
  return;
 }
 ArchiveRows unlocked;
 for(auto quest:rows)if(saomd::storyArchiveEntryAvailable(quest,r->projection))unlocked.push_back(quest);
 ++r->archiveProjections;
 r->originalArchiveList(view,unlocked,mainStory,category);
}
void appendArchiveRow(void *list,void *row){
 auto ctx=gum_interceptor_get_current_invocation();
 auto r=static_cast<Runtime *>(gum_invocation_context_get_replacement_data(ctx));
 auto caller=reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(ctx))-r->image;
 if((caller==0x1150ec||caller==0x115218||caller==0x11569c)&&row&&r->valid()){
  auto table=saomd::scoutRead<std::uintptr_t>(row,0)-r->image;
  // StoryArchiveUI appends its ChapterSelectWidget at these two sites.
  if((caller==0x1150ec||caller==0x115218)&&table==0x1104a50&&
     !saomd::storyArchiveChapterAvailable(saomd::scoutRead<std::uint32_t>(row,0x488),r->projection)){
   ++r->archiveProjections;
   return;
  }
  // The original introduction button is added outside the quest vector.
  if(caller==0x11569c&&table==0x119a2b8&&!saomd::storyArchiveChapterAvailable(1001,r->projection)){
   ++r->archiveProjections;
   return;
  }
 }
 r->originalArchiveAppend(list,row);
}
void presentWorldDirection(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Tag *>(data)->runtime;
 auto chapter=static_cast<std::uint32_t *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(std::uint32_t)));
 if(*chapter&&r->valid()){
  r->requestedDirections.insert(*chapter);
  gum_invocation_context_replace_return_value(ctx,GUINT_TO_POINTER(1));
 }
}
struct GuideInvocation{void *guide;};
struct ChapterInvocation{void *widget;unsigned difficulty;};
struct QuestLabelInvocation{void *widget;std::uint32_t quest;unsigned difficulty;};
void presentQuestNumber(GumInvocationContext *ctx,gpointer data){
 auto tag=static_cast<Tag *>(data);auto r=tag->runtime;
 auto call=static_cast<QuestLabelInvocation *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(QuestLabelInvocation)));
 if(!call->widget||!r->valid())return;
 try{
  auto widget=call->widget;
  if(saomd::scoutRead<std::uintptr_t>(widget,0)!=r->image+0x11598e0||
   saomd::scoutRead<std::uint32_t>(widget,0x5fc)!=call->quest||saomd::scoutRead<std::uint8_t>(widget,0x600)!=call->difficulty)return;
  auto master=saomd::storyQuestMaster(call->quest);if(!master||!master->label||!*master->label)return;
  // This is the original row's text lookup+RTTI helper, used at2d82fc.
  auto number=reinterpret_cast<void *(*)(void *,const std::string &)>(r->image+0xedf0)(widget,std::string("text_quest_number"));
  if(!number){++r->rejections;return;}
  reinterpret_cast<void(*)(void *,const std::string &)>(r->image+0x9ba97c)(number,std::string(master->label));
  auto table=saomd::scoutRead<const std::uintptr_t *>(number,0);
  reinterpret_cast<void(*)(void *,bool)>(table[0x160/8])(number,true);
  ++r->questLabels;r->lastQuestLabel=call->quest;
 }catch(...){++r->rejections;}
}
void presentChapter(GumInvocationContext *ctx,gpointer data){
 auto tag=static_cast<Tag *>(data);if(tag->kind!=6)return;auto r=tag->runtime;
 auto call=static_cast<ChapterInvocation *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(ChapterInvocation)));
 if(!call->widget||!r->valid()||!r->progress)return;
 try{
  auto widget=static_cast<unsigned char *>(call->widget);auto chapter=saomd::scoutRead<std::uint32_t>(widget,0x488);
  auto counts=saomd::chapterTrophies(chapter,call->difficulty,r->projection);if(!counts.known)return;
  // Cache projection can finish after the original row captured an offline
  // playable bit. Update the real button too: guide510068 reads widget+48d,
  // not the newly projected GameApi cache. Use its original setter so touch,
  // lock art and the guide target agree with the same verified progress.
  unsigned world=0;for(auto q:saomd::StoryQuestMasters)if(q.chapter==chapter){world=q.world;break;}
  if(world){bool playable=saomd::chapterPlayable(world,chapter,call->difficulty,r->projection);
   if(saomd::scoutRead<std::uint8_t>(widget,0x48d)!=playable){
    reinterpret_cast<void(*)(void *,bool)>(r->image+0x163008)(widget,playable);++r->chapterAvailabilityRepairs;
   }
  }
  auto root=saomd::scoutRead<void *>(widget,0x478);if(!root)return;
  auto find=reinterpret_cast<void *(*)(void *,const std::string &)>(r->image+0x15a0ec);
  auto cast=reinterpret_cast<void *(*)(void *,const void *,const void *,std::ptrdiff_t)>(r->image+0xdaf4cc);
  auto text=[&](const char *name){auto node=find(root,std::string(name));return node?cast(node,reinterpret_cast<const void *>(r->image+0x12a6168),reinterpret_cast<const void *>(r->image+0x12a2878),0):nullptr;};
  auto earned=text("text_mission_cleared"),total=text("text_mission_all"),complete=find(root,std::string("image_mission_complete"));if(!earned||!total||!complete){++r->rejections;return;}
  auto set=reinterpret_cast<void(*)(void *,const std::string &)>(r->image+0x9ba97c);
  set(earned,std::to_string(counts.earned));set(total,"/"+std::to_string(counts.total));
  // The archived CSB leaves this badge visible even when its count is zero.
  // Only verified clears/objectives for this difficulty may display COMPLETE.
  auto table=saomd::scoutRead<const std::uintptr_t *>(complete,0);
  reinterpret_cast<void(*)(void *,bool)>(table[0x160/8])(complete,saomd::chapterComplete(chapter,call->difficulty,r->projection));
  ++r->chapterLabels;r->lastChapter=chapter;r->lastDifficulty=call->difficulty;r->lastEarned=counts.earned;r->lastTotal=counts.total;
 }catch(...){++r->rejections;}
}
void observeChapterGuide(GumInvocationContext *ctx,gpointer data){
 auto tag=static_cast<Tag *>(data);auto r=tag->runtime;if(!r->valid()||!r->progress)return;
 auto guide=tag->kind==8?static_cast<GuideInvocation *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(GuideInvocation)))->guide:gum_invocation_context_get_nth_argument(ctx,0);
 if(!guide||saomd::scoutRead<std::uintptr_t>(guide,0)!=r->image+0x11ff7c0)return;
 auto selected=saomd::scoutRead<std::uint32_t>(guide,0x39c);
 if(tag->kind==9){++r->chapterGuideClicks;auto clicked=reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_nth_argument(ctx,1));
  auto before=selected;
  // Native guide setup can leave target+39c zero while its scroll is hidden.
  // Repair only that UI field, exactly as native51007c does. Replaying the
  // full setup here dispatches a transition before the normal click handler
  // has recorded the selected chapter and caused Test42's native UI crash.
  // The original handler still processes the unchanged REAL user click.
  if(!selected&&clicked&&clicked<=UINT32_MAX){try{
   auto scroll=saomd::scoutRead<const void *>(guide,0x2e0);void *last=nullptr;
   if(scroll)for(auto widget:saomd::questPointerVector(static_cast<const unsigned char *>(scroll)+0x6c0)){
    if(saomd::scoutRead<std::uintptr_t>(widget,0)!=r->image+0x1104a50){last=nullptr;break;}
    if(saomd::scoutRead<std::uint8_t>(widget,0x48d)==1)last=widget;
   }
   if(last){auto chapter=saomd::scoutRead<std::uint32_t>(last,0x488);auto level=saomd::scoutRead<std::uint8_t>(last,0x4a0);
    auto nativeTag=reinterpret_cast<unsigned(*)(void *)>(r->image+0x9f5590)(last);unsigned world=0;
    for(auto q:saomd::StoryQuestMasters)if(q.chapter==chapter){world=q.world;break;}
    if(nativeTag==clicked&&chapter==clicked&&world&&level>=1&&level<=2&&saomd::chapterPlayable(world,chapter,level,r->projection)){
     ++r->chapterGuideTargetRetries;
     if(saomd::repairMissingChapterGuideTarget(guide,nativeTag,static_cast<std::uint32_t>(clicked),world,chapter,level,r->projection)){
      selected=saomd::scoutRead<std::uint32_t>(guide,0x39c);++r->chapterGuideTargetRecoveries;
     }
    }
   }
  }catch(...){++r->rejections;}}
  NSMutableDictionary *observation=[r->chapterGuideObservation mutableCopy]?:[NSMutableDictionary dictionary];
  [observation addEntriesFromDictionary:@{@"selected_before_click":@(before),@"selected_chapter":@(selected),@"clicked_chapter":@(clicked),@"selected_matches_click":@(selected==clicked)}];r->chapterGuideObservation=observation;return;
 }
 ++r->chapterGuideEntries;NSMutableArray *rows=[NSMutableArray array];
 auto scroll=saomd::scoutRead<const void *>(guide,0x2e0);if(!scroll)return;
 try{for(auto widget:saomd::questPointerVector(static_cast<const unsigned char *>(scroll)+0x6c0)){
  if(rows.count>=256)break;if(saomd::scoutRead<std::uintptr_t>(widget,0)!=r->image+0x1104a50)continue;
  [rows addObject:@{@"chapter":@(saomd::scoutRead<std::uint32_t>(widget,0x488)),@"playable":@(saomd::scoutRead<std::uint8_t>(widget,0x48d)),@"tag":@(reinterpret_cast<unsigned(*)(void *)>(r->image+0x9f5590)(widget))}];
 }}catch(...){++r->rejections;}
 r->chapterGuideObservation=@{@"selected_chapter":@(selected),@"rows":rows};
}
void observe(GumInvocationContext *ctx,gpointer data){
 auto tag=static_cast<Tag *>(data);auto r=tag->runtime;
 if(tag->kind==11){
  auto chapter=static_cast<std::uint32_t *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(std::uint32_t)));
  *chapter=0;
  auto row=gum_invocation_context_get_nth_argument(ctx,0);
  if(r->valid()&&row&&saomd::scoutRead<std::uint8_t>(row,5)==1){
   auto id=saomd::scoutRead<std::uint32_t>(row,0);
   if(saomd::storyChapterAnimationAvailable(id,r->projection)&&
      ![NSUserDefaults.standardUserDefaults boolForKey:r->directionKey(id)])*chapter=id;
  }
  return;
 }
 if(tag->kind==8){auto call=static_cast<GuideInvocation *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(GuideInvocation)));call->guide=nullptr;auto guide=gum_invocation_context_get_nth_argument(ctx,0);if(r->valid()&&guide&&saomd::scoutRead<std::uintptr_t>(guide,0)==r->image+0x11ff7c0)call->guide=guide;return;}
 if(tag->kind==7){
  auto call=static_cast<QuestLabelInvocation *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(QuestLabelInvocation)));call->widget=nullptr;
  auto widget=gum_invocation_context_get_nth_argument(ctx,0);auto quest=reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_nth_argument(ctx,1));
  auto difficulty=reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_nth_argument(ctx,2));
  if(r->valid()&&widget&&quest<=UINT32_MAX&&difficulty>=1&&difficulty<=255&&saomd::scoutRead<std::uintptr_t>(widget,0)==r->image+0x11598e0){
   if(saomd::storyQuestMaster(static_cast<std::uint32_t>(quest))){
    if(difficulty<=2){call->widget=widget;call->quest=static_cast<std::uint32_t>(quest);call->difficulty=static_cast<unsigned>(difficulty);}
   }else{try{r->projectExtra(static_cast<std::uint32_t>(quest),static_cast<unsigned>(difficulty));}catch(...){++r->rejections;}}
  }return;
 }
 if(tag->kind==6){
  auto call=static_cast<ChapterInvocation *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(ChapterInvocation)));call->widget=nullptr;
  auto widget=gum_invocation_context_get_nth_argument(ctx,0);auto level=reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_nth_argument(ctx,1));
  if(r->valid()&&widget&&level>=1&&level<=2&&saomd::scoutRead<std::uintptr_t>(widget,0)==r->image+0x1104a50){call->widget=widget;call->difficulty=static_cast<unsigned>(level);}return;
 }
 if(!r->valid())return;
 auto arg=[&](unsigned n){return gum_invocation_context_get_nth_argument(ctx,n);};
 try{
  if(tag->kind==10){
   auto a=r->api();
   if(a&&arg(0)&&saomd::scoutRead<std::uintptr_t>(arg(0),0)==r->image+0x11fd108)
    r->projectWorlds(static_cast<unsigned char *>(a)+0x208);
  }else if(tag->kind==12){
   auto chapter=static_cast<std::uint32_t>(reinterpret_cast<std::uintptr_t>(arg(1)));
   if(r->requestedDirections.erase(chapter)){
    [NSUserDefaults.standardUserDefaults setBool:YES forKey:r->directionKey(chapter)];
    ++r->directionsPlayed;
   }
  }else if(tag->kind==0){ // GameApi::saveQuest receives the original GameplayInfo map.
   auto a=arg(0);if(!r->valid(a)||!arg(1))return;
   NSDictionary *value=saomd::nativeJSONDictionary(*static_cast<const saomd::NativeValueMap *>(arg(1)));
   sao_observe_quest_rank_save(value);
   auto integer=[](id n,long long low,long long high){return [n isKindOfClass:NSNumber.class]&&[n doubleValue]==[n longLongValue]&&[n longLongValue]>=low&&[n longLongValue]<=high;};
   id clear=value[@"quest_clear"],stage=value[@"last_stage_id"],seconds=value[@"elapsed_time"],deaths=value[@"dead_count"];
   if(!integer(clear,0,1)||!integer(stage,1,INT32_MAX)||![seconds isKindOfClass:NSNumber.class]||!integer(deaths,0,1000)){++r->rejections;return;}
   if(r->battle.observe(reinterpret_cast<std::uintptr_t>(a),saomd::scoutRead<std::uint64_t>(a,0x80),[stage unsignedIntValue],[clear boolValue],[seconds doubleValue],[deaths intValue],CFAbsoluteTimeGetCurrent())){
    ++r->observed;id stages=value[@"stage_status"];std::vector<std::vector<int>> hp;bool valid=[stages isKindOfClass:NSArray.class]&&[stages count]<=1000;
    if(valid)for(id row in stages){
     if(![row isKindOfClass:NSDictionary.class]){valid=false;break;}id enemies=row[@"enemy_status"];
     if(![enemies isKindOfClass:NSArray.class]||[enemies count]>10000){valid=false;break;}
     std::vector<int> stageHP;for(id enemy in enemies){
      if(![enemy isKindOfClass:NSDictionary.class]||!integer(enemy[@"hp"],INT32_MIN,INT32_MAX)||CFGetTypeID((__bridge CFTypeRef)enemy[@"hp"])==CFBooleanGetTypeID()){valid=false;break;}
      stageHP.push_back([enemy[@"hp"]intValue]);
     }if(!valid)break;hp.push_back(std::move(stageHP));
    }
    r->battle.allEnemiesDefeated=valid&&saomd::observedAllEnemiesDefeated(hp);
   }else ++r->rejections;
  }else if(tag->kind==1){
   if(!r->closure(arg(0),0x11b8078)||!arg(1))return;auto a=r->api();
   if(r->battle.acknowledge(reinterpret_cast<std::uintptr_t>(a),saomd::scoutRead<std::uint64_t>(a,0x80),saomd::scoutRead<std::uint8_t>(arg(1),0)==1,CFAbsoluteTimeGetCurrent()))++r->acknowledged;r->battleReady();
  }else if(tag->kind==2){
   if(!r->closure(arg(0),0x11b8108)||!arg(1)||!arg(2)||saomd::scoutRead<std::uint8_t>(arg(2),0)!=1)return;
   auto result=saomd::scoutRead<const void *>(arg(1),0);if(!result||saomd::scoutRead<std::uintptr_t>(result,0)!=r->image+0x112b5a0)return;
   auto a=r->api();if(r->battle.match(reinterpret_cast<std::uintptr_t>(a),saomd::scoutRead<std::uint64_t>(a,0x80),saomd::scoutRead<std::uint32_t>(result,0x68),saomd::scoutRead<std::uint8_t>(result,0x6c),saomd::scoutRead<float>(result,0x70),saomd::scoutRead<std::uint8_t>(result,0x78),true,CFAbsoluteTimeGetCurrent()))++r->matched;r->battleReady();
  }else if(tag->kind==3){
   if(!r->valid(arg(0))||reinterpret_cast<std::uintptr_t>(arg(4))!=1)return;
   auto quest=static_cast<std::uint32_t>(reinterpret_cast<std::uintptr_t>(arg(1)));auto master=saomd::storyQuestMaster(quest);
   if(!master){
    auto event=static_cast<std::uint32_t>(reinterpret_cast<std::uintptr_t>(arg(3)));
    r->rememberEventStoryFinish(quest,event);
    return;
   }
   if(!master->story)return;
   ++r->stories;r->enqueue(@{@"quest_id":@(quest),@"native_stage_id":NSNull.null,@"clear_kind":@"story"});
  }else if(tag->kind==4&&r->closure(arg(0),0x11b7c98)&&arg(6)&&saomd::scoutRead<std::uint8_t>(arg(6),0)==1){
   r->projectWorlds(arg(1));
   if(r->progress){r->projections+=saomd::projectStoryAreas(arg(2),r->projection);r->projections+=saomd::projectStoryChapters(arg(3),r->projection);r->projections+=saomd::projectStoryLevelTree(arg(4),r->projection,r->trophyInserter());}
  }else if(r->progress&&tag->kind==5&&r->closure(arg(0),0x11b7ed8)&&arg(3)&&saomd::scoutRead<std::uint8_t>(arg(3),0)==1){
   r->projections+=saomd::projectStoryLevels(arg(1),r->projection,r->trophyInserter());
  }
 }catch(...){++r->rejections;}
}
}
extern "C" void *sao_install_quest_progress_runtime(void *interceptor,std::uintptr_t image,SAOBackendClient *client,BOOL(^current)(void)){
 if(installed)return installed;if(!interceptor||!image||!client||!current||!NSThread.isMainThread||!current())return nullptr;
 auto r=new Runtime;r->gum=static_cast<GumInterceptor *>(interceptor);r->image=image;r->client=client;r->current=[current copy];r->owner=[client existingPublicOwner:nil];if(!r->owner){delete r;return nullptr;}
 NSURL *directory=[[[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask]firstObject]URLByAppendingPathComponent:@"SAOMDOnline/quest-clears-v1"];
 r->queue=[[SAOQuestClearQueue alloc]initWithDirectory:directory owner:r->owner[@"player_id"]];if(!r->queue){delete r;return nullptr;}
 constexpr std::array<std::uintptr_t,13> sites{0x3ff82c,0x424bcc,0x424d9c,0x4133f0,0x421660,0x4242f4,0x163c8c,0x2d8150,0x50ffe8,0x50ffb4,0x50d054,0x566ff4,0x6fa04c};
 bool ok=true;gum_interceptor_begin_transaction(r->gum);
 for(unsigned i=0;i<sites.size()&&ok;++i){r->tags[i]={r,i};r->listeners[i]=gum_make_call_listener(i==9?observeChapterGuide:observe,i==8?observeChapterGuide:(i==6?presentChapter:(i==7?presentQuestNumber:(i==11?presentWorldDirection:nullptr))),&r->tags[i],nullptr);ok=r->listeners[i]&&gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+sites[i]),r->listeners[i],nullptr)==GUM_ATTACH_OK;}
 if(ok){
  GumReplaceOptions options{};options.replacement_data=r;
  auto site=reinterpret_cast<void *>(image+0x115570);
  gpointer original=nullptr;
  auto result=gum_interceptor_replace(r->gum,site,reinterpret_cast<void *>(presentArchive),&original,&options);
  ok=result==GUM_REPLACE_OK&&original;
  if(result==GUM_REPLACE_OK&&!original)gum_interceptor_revert(r->gum,site);
  r->originalArchiveList=reinterpret_cast<ArchiveList>(original);
  if(ok){
   auto appendSite=reinterpret_cast<void *>(image+0xa29da8);
   gpointer append=nullptr;
   auto appendStatus=gum_interceptor_replace(r->gum,appendSite,reinterpret_cast<void *>(appendArchiveRow),&append,&options);
   if(appendStatus==GUM_REPLACE_OK&&append)r->originalArchiveAppend=reinterpret_cast<ArchiveAppend>(append);
   else if(appendStatus==GUM_REPLACE_OK)gum_interceptor_revert(r->gum,appendSite);
   auto prepareSite=reinterpret_cast<void *>(image+originalArchiveInit);
   gpointer prepare=nullptr;
   auto prepareStatus=gum_interceptor_replace(r->gum,prepareSite,reinterpret_cast<void *>(prepareEventStoryArchive),&prepare,&options);
   if(prepareStatus==GUM_REPLACE_OK&&prepare)r->originalArchiveInitializer=reinterpret_cast<ArchiveInit>(prepare);
   else if(prepareStatus==GUM_REPLACE_OK)gum_interceptor_revert(r->gum,prepareSite);
  }
 }
 if(!ok)for(auto listener:r->listeners)if(listener)gum_interceptor_detach(r->gum,listener);gum_interceptor_end_transaction(r->gum);
 if(!ok){for(auto listener:r->listeners)if(listener)g_object_unref(listener);delete r;return nullptr;}installed=r;r->readPlayedEventStories();dispatch_async(dispatch_get_main_queue(),^{r->fetchExtra();r->tick();});return r;
}
extern "C" void sao_record_extra_quest_clear(NSDictionary *rankReply,NSDictionary *gameplay){
 auto r=installed;if(!r||!r->valid())return;
 @try{
  auto identity=rankReply[@"receipt"][@"identity"];
  if(![rankReply[@"extra_quest"]isEqual:@YES]||![identity[@"outcome"]isEqual:@"success"]||
     ![rankReply[@"player_id"]isEqual:r->owner[@"player_id"]]||![gameplay[@"player_id"]isEqual:r->owner[@"player_id"]]||
     ![gameplay[@"request_key"]isEqual:rankReply[@"run_id"]]||
     !extraNumber(identity[@"quest_id"],1,21474836)||!extraNumber(identity[@"difficulty"],1,255)||
     !extraNumber(identity[@"duration_ms"],1,86400000))return;
  unsigned mask=0;
  for(NSDictionary *bonus in gameplay[@"awards"][@"quest_bonuses"])
   if(extraNumber(bonus[@"slot"],1,3))mask|=1u<<([bonus[@"slot"]unsignedIntValue]-1);
  auto key=std::make_pair([identity[@"quest_id"]unsignedIntValue],[identity[@"difficulty"]unsignedIntValue]);
  r->extraClears[key].merge({[identity[@"duration_ms"]unsignedIntValue],mask});
  if(saomd::shadowyCastleQuest(key.first))r->projectShadowyCastleClears();
 }@catch(NSException *){++r->rejections;}
}
extern "C" void sao_project_shadowy_castle_clears(void){
 auto r=installed;if(r&&r->valid())r->projectShadowyCastleClears();
}
extern "C" NSDictionary *sao_quest_progress_runtime_status(void *value){
 auto r=static_cast<Runtime *>(value);if(!r||!NSThread.isMainThread)return @{@"active":@NO};
 return @{@"extra_progress_loaded":@(r->extraLoaded),@"extra_saved_clears":@(r->extraClears.size()),@"extra_projected_rows":@(r->extraProjected),
 @"archive_chapter_filter":@(r->originalArchiveAppend!=nullptr),@"archive_projections":@(r->archiveProjections),@"chapter_directions_played":@(r->directionsPlayed),
 @"event_story_archive":@(r->originalArchiveInitializer!=nullptr),@"archive_earned_event_story_rows":@(r->eventStoryRows),@"local_event_story_finishes":@(r->playedEventStories.size()),
 @"chapter_guide_target_retries":@(r->chapterGuideTargetRetries),@"chapter_guide_target_recoveries":@(r->chapterGuideTargetRecoveries),@"chapter_availability_repairs":@(r->chapterAvailabilityRepairs),@"chapter_guide_entries":@(r->chapterGuideEntries),@"chapter_guide_clicks":@(r->chapterGuideClicks),@"chapter_guide_observation":r->chapterGuideObservation?:@{},@"quest_number_labels":@(r->questLabels),@"last_quest_number":@(r->lastQuestLabel),@"chapter_labels":@(r->chapterLabels),@"last_chapter":@(r->lastChapter),@"last_difficulty":@(r->lastDifficulty),@"last_earned":@(r->lastEarned),@"last_total":@(r->lastTotal),@"active":@YES,@"save_observations":@(r->observed),@"save_acknowledgements":@(r->acknowledged),@"matched_results":@(r->matched),@"story_completions":@(r->stories),@"queued":@(r->submitted),@"saved":@(r->saved),@"projected_rows":@(r->projections),@"objective_gift_deliveries":@(r->objectiveDeliveries),@"rejections":@(r->rejections),@"failures":@(r->failures),@"pending_http":@(r->busy),@"progress_loaded":@(r->progress!=nil),@"direct_wallet_rewards_granted":@NO};
}
