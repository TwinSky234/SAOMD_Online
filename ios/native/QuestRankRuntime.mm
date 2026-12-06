#include "QuestRankRuntime.h"
#include "QuestProgressRuntime.h"
#include "PvpRuntime.h"
#include "PhotonRuntime.h"
#include "QuestRankData.hpp"
#include "GameplayRuntime.h"
#include "ExternalAssetRuntime.h"
#include "NativeJSON.hpp"
#include "NativeCallback.hpp"
#include "NativeUserInfo.hpp"
#include "QuestRewardCatalog.hpp"
#include "QuestProgressProjection.hpp"
#include "RankingStoryMilestones.hpp"
#include "CoopFreeCatalog.hpp"
#include "PublicNoticePage.h"
#import "../backend/SAOQuestRankJournal.h"
#import "../backend/SAOScoutArt.h"
#import <CoreFoundation/CoreFoundation.h>
#include "frida-gum.h"
#include <algorithm>
#include <cmath>
#include <functional>
#include <memory>
#include <new>
#include <unordered_map>
#include <utility>
#include <vector>
extern "C" void sao_record_bridge_diagnostics(void);
namespace {
using Reply=std::function<void(void *,bool,const std::string &)>;
using Fetch=void(*)(void *,const std::string &,const std::string &,uint64_t,const saomd::NativeValueMap &,Reply);
using RankingRows=std::vector<void *>;
using RankingReply=std::function<void(RankingRows *,bool,int)>;
using RankingFetch=void(*)(void *,const std::string &,const std::string &,uint64_t,uint32_t,const saomd::NativeValueMap &,RankingReply);
struct PlacementReward {
 uint32_t id,event,rewardGroup;
 uint8_t type,reserved[3];
 uint32_t highRank,lowRank,changeUI;
};
static_assert(sizeof(PlacementReward)==28);
using PlacementRewards=std::vector<PlacementReward>;
using RankingRewards=const PlacementRewards *(*)(void *,uint32_t);
struct EventPointReward {
 uint32_t rewardGroup,event,target;
 uint32_t reserved0;
 uint64_t totalPoints;
 uint32_t content,reserved1;
};
static_assert(sizeof(EventPointReward)==32);
using EventPointRewards=std::vector<EventPointReward>;
using ReadEventPoints=EventPointRewards(*)(uint32_t);
using ShowScore=void(*)(void *);
using saomd::pilotRankingEvent;
using saomd::pilotRankingQuest;
using saomd::pilotRankingStage;
constexpr uintptr_t rankingFetch=0x1dee0c, rankingRewards=0x4100dc, rankingLoaded=0x62d8e8;
constexpr uintptr_t eventPointRewards=0xf4040, multiSave=0x40e5a4;
constexpr uintptr_t rankingPalette=0x51dff0, rankingRowPaletteCaller=0x51e374, nativeRankingPalettes=0x15584d0;
constexpr uintptr_t rewardRowPaletteCaller=0xe200c, rewardRowTextureCaller=0xe2644, rewardBadgeTextureCaller=0xe2258;
constexpr size_t rankingPaletteBytes=0x24;
constexpr uintptr_t rowTexture=0xa64d78, badgeTexture=0xb3f3f0;
constexpr uintptr_t scoutScale9FileTexture=0xab6b68, scoutButtonTextureReturn=0xb0ddec, scoutImageTextureReturn=0xb3f454;
constexpr uintptr_t rowTextureCaller=0x51e7d0, badgeTextureCaller=0x51e60c;
constexpr uintptr_t scale9Vtable=0x12b3958;
constexpr uintptr_t directorInstance=0x9ccc70, directorTextureCache=0x9ce69c;
constexpr uintptr_t textureCacheFind=0xa4b318, cacheDecodedTexture=0xa4a9d0;
constexpr uintptr_t imageConstruct=0x93b9ec, imageDecode=0x93bb7c, releaseRef=0xb6a9b4;
constexpr uintptr_t spriteFromTexture=0xa96694, spriteTexture=0xa972d8;
constexpr uintptr_t applyScale9Sprite=0xab695c, defaultTextureRect=0x155b550;
constexpr uintptr_t finishRowTexture=0xa64ec8, finishBadgeTexture=0xb3f4a8;
constexpr uintptr_t scoreVtable=0x112b870;
constexpr uintptr_t scoreWidgetFactory=0x49475c, resultWidgetCaller=0xc416c;
constexpr uintptr_t showScoreAnimation=0x496bec, setScoreState=0x494ffc, scoreWidgetVtable=0x11dc4d0;
constexpr uint32_t scoreContinueState=13;
constexpr uintptr_t extraListSort=0x30d994, extraListSortCaller=0x30ac18, extraListCountCaller=0x30b564, eventListRowVtable=0x112b738;
constexpr uintptr_t eventQuests=0x412e74, boardBannerQuests=0x5f4f20, boardPeriodQuests=0x61f950;
struct ExtraListRow {const void *event;std::uint32_t sortKeys[4];};
static_assert(sizeof(ExtraListRow)==24);
struct ExtraListSort {ExtraListRow **end;ExtraListRow *begin;};
bool extraQuestDenied(NSError *error){return [error.domain isEqual:@"org.saomd.extra-quest-denied"];}
using saomd::shadowyCastleEvent;
using saomd::firstShadowyCheckpoint;
constexpr uint32_t shadowyMilestones[]={10,20,30,40,50,60,65,70,75,80,85,90,95,100};
bool floorInteger(id number,uint32_t maximum){
 return [number isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)number)!=CFBooleanGetTypeID()&&
  [number doubleValue]>=0&&[number doubleValue]<=maximum&&[number doubleValue]==[number unsignedIntValue];
}
bool isGuildRankingEvent(uint32_t event){
 return event>=490101&&event<=491601&&event%100==1;
}
bool isGuildRankingBattle(uint32_t quest,uint8_t difficulty){
 return difficulty==2&&isGuildRankingEvent(saomd::conditionFreeCoopEvent(quest))&&
  saomd::originalCoopDifficulty(quest,difficulty);
}
NSString *guildRankingText(id value){
 if(![value isKindOfClass:NSString.class]||![value length]||[value length]>160)return nil;
 return [[[value stringByReplacingOccurrencesOfString:@"&" withString:@"&amp;"]
  stringByReplacingOccurrencesOfString:@"<" withString:@"&lt;"]
  stringByReplacingOccurrencesOfString:@">" withString:@"&gt;"];
}
bool guildRankingInteger(id value){
 return [value isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)value)!=CFBooleanGetTypeID()&&
  [value doubleValue]>=0&&[value doubleValue]<=9007199254740991.0&&[value doubleValue]==[value unsignedLongLongValue];
}
NSString *guildRankingDeadline(id value){
 if(![value isKindOfClass:NSString.class]||[value length]>64)return nil;
 NSISO8601DateFormatter *iso=[NSISO8601DateFormatter new];
 iso.formatOptions=NSISO8601DateFormatWithInternetDateTime|NSISO8601DateFormatWithFractionalSeconds;
 NSDate *date=[iso dateFromString:value];
 if(!date){
  iso.formatOptions=NSISO8601DateFormatWithInternetDateTime;
  date=[iso dateFromString:value];
 }
 if(!date)return nil;
 NSDateFormatter *local=[NSDateFormatter new];
 local.dateStyle=NSDateFormatterMediumStyle;local.timeStyle=NSDateFormatterShortStyle;
 local.timeZone=NSTimeZone.localTimeZone;
 NSString *zone=[local.timeZone abbreviationForDate:date];
 NSString *time=[local stringFromDate:date];
 return guildRankingText(zone.length?[NSString stringWithFormat:@"%@ %@",time,zone]:time);
}
bool validGuildStanding(id row){
 return [row isKindOfClass:NSDictionary.class]&&guildRankingText(row[@"guild_name"])&&
  floorInteger(row[@"place"],INT32_MAX)&&[row[@"place"]unsignedIntValue]>0&&guildRankingInteger(row[@"score"]);
}
void appendGuildRankingRewards(NSMutableString *html,NSString *heading,id rows,NSNumber *track){
 if(![rows isKindOfClass:NSArray.class]||[rows count]>128)return;
 NSMutableString *entries=[NSMutableString string];unsigned count=0;
 for(id row in rows){
  if(![row isKindOfClass:NSDictionary.class]||!guildRankingInteger(row[@"target"])||
     (track?![row[@"track"]isEqual:track]:![row[@"bracket"]isEqual:@2]))continue;
  NSString *key=[row[@"target"]stringValue];
  if(!track&&guildRankingInteger(row[@"maximum"])&&[row[@"maximum"]unsignedLongLongValue]>[row[@"target"]unsignedLongLongValue])
   key=[NSString stringWithFormat:@"%@–%@",key,row[@"maximum"]];
  id rewards=row[@"rewards"];
  if(![rewards isKindOfClass:NSArray.class]||[rewards count]>32)continue;
  NSMutableArray *labels=[NSMutableArray array];
  for(id reward in rewards)if([reward isKindOfClass:NSDictionary.class]){
   if(NSString *name=guildRankingText(reward[@"name"]))[labels addObject:name];
  }
  if(!labels.count)continue;
  ++count;
  [entries appendFormat:@"<tr><th scope='row'>%@</th><td>%@</td></tr>",key,[labels componentsJoinedByString:@" · "]];
 }
 if(count)[html appendFormat:@"<details><summary>%@ (%u)</summary><table>%@</table></details>",heading,count,entries];
}
NSString *guildRankingDocument(NSDictionary *reply){
 NSMutableString *html=[NSMutableString stringWithString:
  @"<!doctype html><html><head><meta name='viewport' content='width=device-width,initial-scale=1'>"
   "<style>body{font:16px -apple-system,sans-serif;color:#1f3040;background:#f4f7fa;margin:20px}"
   "h1{font-size:24px}table{width:100%;border-collapse:collapse}td,th{padding:10px;text-align:left;border-bottom:1px solid #cfdae6}"
   "td:last-child{font-variant-numeric:tabular-nums}summary{padding:12px 0;font-weight:600}</style></head><body>"
   "<h1>Guild Standings</h1>"];
 NSDictionary *season=[reply[@"season"]isKindOfClass:NSDictionary.class]?reply[@"season"]:nil;
 if(NSString *deadline=guildRankingDeadline(season[@"ends_at"]))
  [html appendFormat:@"<p>%@ %@</p>",[season[@"open"]isEqual:@YES]?@"Ends":@"Ended",deadline];
 id mine=reply[@"my_guild"];
 if(validGuildStanding(mine))
  [html appendFormat:@"<p><strong>Your guild</strong> · %@ · Rank %@ · %@ points</p>",
    guildRankingText(mine[@"guild_name"]),mine[@"place"],mine[@"score"]];
 id rows=reply[@"guild_rows"];
 if(![rows isKindOfClass:NSArray.class]||[rows count]>101)return nil;
 NSMutableString *standings=[NSMutableString string];
 for(id row in rows)if(validGuildStanding(row))
  [standings appendFormat:@"<tr><td>%@</td><td>%@</td><td>%@</td></tr>",
   row[@"place"],guildRankingText(row[@"guild_name"]),row[@"score"]];
 if([rows count]&&!standings.length)return nil;
 if(standings.length)[html appendFormat:@"<table><thead><tr><th>Rank</th><th>Guild</th><th>Score</th></tr></thead><tbody>%@</tbody></table>",standings];
 else [html appendString:@"<p>No guild has recorded a score yet.</p>"];
 appendGuildRankingRewards(html,@"Guild Placement Rewards",reply[@"placement_preview"],nil);
 appendGuildRankingRewards(html,@"Guild Score Rewards",reply[@"milestones"],@1);
 appendGuildRankingRewards(html,@"Personal Score Rewards",reply[@"milestones"],@2);
 [html appendString:@"</body></html>"];
 return html;
}
bool validShadowyCastleStatus(id state){
 if(![state isKindOfClass:NSDictionary.class]||![state[@"event_id"]isEqual:@(shadowyCastleEvent)]||
    !floorInteger(state[@"dungeon_max_floor"],100)||!floorInteger(state[@"dungeon_next_quest_key"],4801040))return false;
 auto floor=[state[@"dungeon_max_floor"]unsignedIntValue],next=[state[@"dungeon_next_quest_key"]unsignedIntValue];
 if(floor%5!=0&&floor%5!=3)return false;
 auto expected=floor&&floor%20==0?0:firstShadowyCheckpoint+(floor/5)*2+(floor%5==3?1:0);
 return next==expected;
}
struct PodiumPalette {void *output;const void *original;bool reward;};
enum class PodiumArt { leaderboard, reward, badge };
struct RankingEventView {
 PlacementRewards placement;
 EventPointRewards points;
 NSTimeInterval nextRewardRequest=0;
};
constexpr uintptr_t dropFactory=0x3a92a8,dropFactoryCaller=0x3a9a0c,dropVtable=0x11b0a68;
struct Runtime {
 uintptr_t image;GumInterceptor *gum;SAOBackendClient *__strong client;NSDictionary *__strong owner,*__strong rank;
 SAOQuestRankJournal *__strong journal;BOOL(^__strong current)(void);Fetch original=nullptr;GumInvocationListener *start=nullptr;
 RankingFetch originalRankingFetch=nullptr;
 RankingRewards originalRankingRewards=nullptr;
 ReadEventPoints originalEventPointRewards=nullptr;
 ShowScore originalShowScore=nullptr;
 const void *presentedScore=nullptr;
 std::unordered_map<uint32_t,RankingEventView> rankingViews;
 NSDictionary<NSNumber *,NSDictionary *> *__strong rankingCatalog=nil;
 NSDictionary<NSNumber *,NSNumber *> *__strong extraQuestSchedule=nil;
 std::unordered_map<uint32_t,uint32_t> storyPoints;
 void projectRankingStories(uint32_t event,const void *rows){
  auto [first,last]=saomd::rankingStoryMilestones(event);
  if(first==last||!rows)return;
  const auto points=storyPoints.find(event);
  const auto earned=points==storyPoints.end()?0:points->second;
  for(auto row:saomd::questPointerVector(rows)){
   if(saomd::scoutRead<uint32_t>(row,0x50)!=event||saomd::scoutRead<uint8_t>(row,4)!=1||
      saomd::scoutRead<uint8_t>(row,5)>1)continue;
   auto quest=saomd::scoutRead<uint32_t>(row,0);
   auto match=std::lower_bound(first,last,quest,[](const auto &entry,uint32_t id){return entry.quest<id;});
   if(match!=last&&match->quest==quest)static_cast<uint8_t *>(row)[5]=earned>=match->ep;
  }
 }
 NSDictionary *__strong shadowyCastleStatus=nil;
 NSDictionary<NSNumber *,NSDictionary *> *__strong guildCastles=nil;
 bool shadowyCastleStageLoaded=false;
 NSTimeInterval nextRankingCatalogRead=0;
 GumInvocationListener *rankingSave=nullptr,*rankingPanel=nullptr,*podiumPalette=nullptr,*scoreWidgetMode=nullptr,*podiumTextures=nullptr,*medalTextures=nullptr;
 unsigned rankingSaveObserved=0,rankingSaveRejected=0,rankingFallback=0,rankingBoardOpens=0;
 unsigned rankingResultWitnesses=0,rankingResultAccepted=0;
 unsigned rankingResultProjections=0;
 unsigned podiumPaletteRows=0, staticScoreWidgets=0, staticScoreShows=0;
 unsigned podiumBackgrounds=0,podiumBadges=0;
 unsigned podiumRewardPalettes=0,podiumRewardBackgrounds=0,podiumRewardBadges=0;
 unsigned podiumRewardStandardBackgrounds=0;
 unsigned medalPosterBindings=0,medalPosterFailures=0;
 GumInvocationListener *tutorialPosterGate=nullptr;
 unsigned tutorialPosterBindings=0,tutorialPosterFailures=0;
 unsigned podiumArtworkMissing=0,podiumDecodeFailures=0,podiumSpriteFailures=0,podiumBindingFailures=0;
 NSDictionary *__strong rankingResultTrace=nil;
 NSString *__strong rankingResultPhase=nil;
 GumInvocationListener *drop=nullptr,*featuredEvent=nullptr,*boardEvents=nullptr;NSMutableArray<NSNumber *> *__strong nativeDrops=nil;
 unsigned dropSpawns=0,nativeDropResults=0,pvpResultsUnavailable=0,rankingAttempts=0,rankingSaved=0,rankingFailures=0;
 uint32_t guildRankingLoading=0;
 NSTimeInterval pilotUntil=0,nextPilotRead=0;unsigned featuredEventPromotions=0;
 uint32_t rewardsQueuedThrough=0;
 bool rewardQueueBusy=false;
 NSTimer *__strong timer;bool busy=false,profileBusy=false,rankingBusy=false;unsigned starts=0,results=0,awards=0,replays=0,failures=0,projections=0;
 void *api(){return reinterpret_cast<void *(*)()>(image+0x3fbe0c)();}
 bool valid(){return NSThread.isMainThread&&current()&&[[client existingPublicOwner:nil]isEqual:owner];}
 bool loadShadowyCastleStage(){
  if(shadowyCastleStageLoaded)return true;
  if(!sao_shadowy_castle_stage_bundled())return false;
  auto master=reinterpret_cast<void *(*)()>(image+0x66409c)();
  if(!master)return false;
  auto stage=reinterpret_cast<const void *(*)(void *,uint32_t)>(image+0x21288)(master,480100101);
  shadowyCastleStageLoaded=stage&&sao_shadowy_castle_stage_ready()&&
   !reinterpret_cast<bool(*)(const void *)>(image+0x64c8ec)(stage);
  return shadowyCastleStageLoaded;
 }
 bool projectGuildCastle(NSDictionary *status,bool originalData){
  if(![status isKindOfClass:NSDictionary.class]||!floorInteger(status[@"event_id"],450201)||
     !floorInteger(status[@"checkpoint"],15)||!floorInteger(status[@"dungeon_max_floor"],25))return false;
  const auto eventId=[status[@"event_id"]unsignedIntValue],checkpoint=[status[@"checkpoint"]unsignedIntValue],
   best=[status[@"dungeon_max_floor"]unsignedIntValue];
  if(!saomd::guildCastleEvent(eventId)||!loadShadowyCastleStage())return false;
  auto members=status[@"guild_member_status"],party=status[@"dungeon_party_member"],used=status[@"departed_characters"];
  if(![members isKindOfClass:NSArray.class]||[members count]>10||
     ![party isKindOfClass:NSArray.class]||[party count]>3||![used isKindOfClass:NSArray.class]||[used count]>10000||
     !floorInteger(status[@"guild_dungeon_rank"],10))return false;
  auto game=api();if(!game)return false;
  auto event=reinterpret_cast<void *(*)(const void *,uint32_t)>(image+0x40a6a8)(game,eventId);
  auto quests=reinterpret_cast<void *(*)(void *,uint32_t)>(image+0x412e74)(game,eventId);
  if(!saomd::projectGuildCastleEntrance(event,quests,eventId,checkpoint,best,[party count]!=0))return false;
  if(!originalData)return true;
  auto native=saomd::nativeJSONMap(@{@"guild_member_status":members,@"guild_dungeon_rank":status[@"guild_dungeon_rank"],
                                     @"dungeon_party_member":party});
  reinterpret_cast<void(*)(void *,const saomd::NativeValueMap *)>(image+0x4d87cc)(event,&native.asMap());
  reinterpret_cast<void(*)(void *,const saomd::NativeValueMap *)>(image+0x4d8a7c)(event,&native.asMap());
  return true;
 }
 void projectGuildCastleCharacters(){
  const auto selected=selectedEvent();
  if(!saomd::guildCastleEvent(selected))return;
  auto status=guildCastles[@(selected)];
  if(!status)return;
  auto used=[NSSet setWithArray:status[@"departed_characters"]];
  auto roster=saomd::readScoutRoster(api(),reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),
                                    reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
  for(const auto &character:roster){
   const bool departed=[used containsObject:@(character.id)];
   const auto existing=saomd::scoutRead<uint32_t>(character.object,0x2bc);
   if(existing&&!saomd::guildCastleEvent(existing))continue;
   auto values=saomd::nativeJSONMap(@{@"master_event_id":@(selected),@"used_count":@(departed?1:0),
                                     @"dead_count":@0,@"limit_sortie_time":@1});
   reinterpret_cast<void(*)(const void *,const saomd::NativeValueMap *)>(image+0x232fd0)(character.object,&values.asMap());
  }
 }
 bool updateGuildCastles(NSArray *statuses){
  if(![statuses isKindOfClass:NSArray.class]||statuses.count>2)return false;
  NSMutableDictionary *checked=[NSMutableDictionary dictionary];
  for(NSDictionary *status in statuses)if(projectGuildCastle(status,true))checked[status[@"event_id"]]=status;
  guildCastles=[checked copy];
  projectGuildCastleCharacters();
  return true;
 }
 void showGuildCastleRewards(void *result,uint32_t event,uint32_t prior){
  auto status=guildCastles[@(event)];
  auto best=[status[@"dungeon_max_floor"]unsignedIntValue];
  if(best<=prior||saomd::scoutRead<const void *>(result,0x230)!=saomd::scoutRead<const void *>(result,0x238))return;
  for(uint32_t floor=5;floor<=best;floor+=5)if(floor>prior){
   const uint32_t reward[]={floor,(event==450101?8450100u:8450200u)+floor/5};
   reinterpret_cast<void(*)(void *,const uint32_t *)>(image+0x598f74)(result,reward);
  }
 }
 bool applyShadowyCastleStatus(NSDictionary *status){
  if(!validShadowyCastleStatus(status))return false;
  if(!shadowyCastleStatus||[status[@"dungeon_max_floor"]unsignedIntValue]>=[shadowyCastleStatus[@"dungeon_max_floor"]unsignedIntValue])
   shadowyCastleStatus=status;
  auto game=api();if(!game)return false;
  auto event=reinterpret_cast<unsigned char *(*)(const void *,uint32_t)>(image+0x40a6a8)(game,shadowyCastleEvent);
  if(!event||saomd::scoutRead<uint32_t>(event,8)!=shadowyCastleEvent)return false;
  auto quests=reinterpret_cast<void *(*)(void *,uint32_t)>(image+0x412e74)(game,shadowyCastleEvent);
  auto floor=[shadowyCastleStatus[@"dungeon_max_floor"]unsignedIntValue];
  if(!saomd::projectShadowyCastleEntrance(event,quests,floor))return false;
  sao_project_shadowy_castle_clears();
  return true;
 }
 void projectShadowyCastleResult(void *result,NSDictionary *status){
  if(!validShadowyCastleStatus(status))return;
  applyShadowyCastleStatus(status);
  auto rows=status[@"floor_reward"];
  if(![rows isKindOfClass:NSArray.class]||[rows count]>14)return;
  auto start=saomd::scoutRead<const void *>(result,0x230),end=saomd::scoutRead<const void *>(result,0x238);
  if(start!=end)return;
  std::vector<std::pair<uint32_t,uint32_t>> milestones;
  for(id row in rows){
   if(![row isKindOfClass:NSDictionary.class]||!floorInteger(row[@"floor"],100)||
      !floorInteger(row[@"master_reward_group_id"],8480114))return;
   auto floor=[row[@"floor"]unsignedIntValue],group=[row[@"master_reward_group_id"]unsignedIntValue];
   if(group<8480101||shadowyMilestones[group-8480101]!=floor||
      floor>[status[@"dungeon_max_floor"]unsignedIntValue]||
      (!milestones.empty()&&floor<=milestones.back().first))return;
   milestones.emplace_back(floor,group);
  }
  for(auto [floor,group]:milestones){
   const uint32_t row[]={floor,group};
   reinterpret_cast<void(*)(void *,const uint32_t *)>(image+0x598f74)(result,row);
  }
 }
 bool accept(NSDictionary *reply){
  if(!valid()||!SAOValidQuestRankReply(reply,owner[@"player_id"]))return false;
  if([rank isEqual:reply[@"current"]])return true;
  if(!sao_commit_quest_rank_profile(reply))return false;
  rank=reply[@"current"];return true;
 }
 void finishSettlement(NSDictionary *row,NSDictionary *reply,NSDictionary *gameplay,NSError *error,SAOReply done){
  if(!error&&![journal delivered:row[@"start"][@"run_id"] error:nil])error=[NSError errorWithDomain:@"org.saomd.rank-checkpoint" code:1 userInfo:nil];
  if(!error){++awards;if([reply[@"receipt"][@"replayed"]boolValue])++replays;}else ++failures;
  NSMutableDictionary *combined=[reply mutableCopy];if(gameplay[@"scope"])combined[@"gameplay"]=gameplay;done(combined,error);
 }
 void settle(NSDictionary *row,SAOReply done){
  [client startQuestRank:row[@"start"] completion:^(NSDictionary *started,NSError *error){
   if(valid()&&extraQuestDenied(error)){rejectExtraQuest(row,error,done);return;}
   if(error||!valid()){done(nil,error?:[NSError errorWithDomain:@"org.saomd.rank-context" code:1 userInfo:nil]);return;}
   [client completeQuestRank:row[@"completion"] completion:^(NSDictionary *reply,NSError *failure){
    if(valid()&&extraQuestDenied(failure)){rejectExtraQuest(row,failure,done);return;}
    if(!failure&&!accept(reply))failure=[NSError errorWithDomain:@"org.saomd.rank-checkpoint" code:1 userInfo:nil];
    if(failure){++failures;done(reply,failure);return;}
    sao_settle_gameplay_quest(row,^(NSDictionary *gameplay,NSError *deliveryError){
     if(!deliveryError)sao_record_extra_quest_clear(reply,gameplay);
     finishSettlement(row,reply,gameplay,deliveryError,done);
    });
   }];
  }];
 }
 void rejectExtraQuest(NSDictionary *row,NSError *error,SAOReply done){
  if(![journal discardDeniedRun:row[@"start"][@"run_id"] error:nil])++failures;
  nextRankingCatalogRead=0;refreshRankingCatalog();
  done(nil,error);
 }
 void flushRanking(){
  if(rankingBusy||!valid())return;
  auto row=[journal pendingRanking:nil].firstObject;if(!row)return;
  rankingBusy=true;
  submitRanking(row,^(NSDictionary *,NSError *){rankingBusy=false;});
 }
 void submitRanking(NSDictionary *row,SAOReply done){
  if(!row[@"ranking"]){done(nil,nil);return;}
  ++rankingAttempts;auto run=row[@"start"][@"run_id"];
  [client saveRankingResult:run evidence:row[@"ranking"] completion:^(NSDictionary *reply,NSError *error){
   if(!valid()){done(nil,error);return;}
   if(error||![journal deliveredRanking:run error:nil])++rankingFailures;
   else if([reply[@"result"]isKindOfClass:NSDictionary.class])++rankingSaved;
   else ++rankingFailures;
   done(reply,error);
  }];
 }
 const unsigned char *gameplayState(){
  return reinterpret_cast<const unsigned char *(*)()>(image+0x10b3c)();
 }
 std::uint32_t selectedEvent(){
  auto state=gameplayState();
  return state?reinterpret_cast<std::uint32_t(*)(const void *)>(image+0x900c)(state+0x88):0;
 }
 bool rankingAvailable(uint32_t event){
  return event&&((event==pilotRankingEvent&&pilotOpen())||
   [rankingCatalog[@(event)][@"until"]doubleValue]>NSProcessInfo.processInfo.systemUptime);
 }
 bool guildRankingMode(uint32_t event){
  return isGuildRankingEvent(event)&&rankingAvailable(event)&&[rankingCatalog[@(event)][@"mode"]isEqual:@4];
 }
 bool openGuildRanking(uint32_t event){
  if(!valid()||selectedEvent()!=event||!guildRankingMode(event))return false;
  if(guildRankingLoading==event)return true;
  guildRankingLoading=event;
  [client readRankingEvent:event completion:^(NSDictionary *reply,NSError *error){
   if(guildRankingLoading!=event)return;
   guildRankingLoading=0;
   if(!valid()||selectedEvent()!=event)return;
   NSString *document=nil;
   if(!error&&[reply[@"player_id"]isEqual:owner[@"player_id"]]&&[reply[@"event_id"]isEqual:@(event)]&&
      [reply[@"mode"]isEqual:@4])document=guildRankingDocument(reply);
   if(!document)document=@"<!doctype html><meta name='viewport' content='width=device-width,initial-scale=1'>"
    "<p>Guild standings could not load. Close this page and try again.</p>";
   if(sao_present_guild_ranking_document(document))++rankingBoardOpens;
  }];
  return true;
 }
 NSDictionary *rankingRule(uint32_t event,uint32_t quest,uint32_t difficulty){
  if(!rankingAvailable(event))return nil;
  for(NSDictionary *rule in rankingCatalog[@(event)][@"rules"]){
   if([rule[@"event_id"]isEqual:@(event)]&&[rule[@"quest_id"]isEqual:@(quest)]&&
      [rule[@"quest_difficulty"]isEqual:@(difficulty)])return rule;
  }
  return nil;
 }
 void refreshRankingCatalog(){
  auto now=NSProcessInfo.processInfo.systemUptime;
  if(!valid()||now<nextRankingCatalogRead)return;
  nextRankingCatalogRead=now+30;
  auto build=NSBundle.mainBundle.infoDictionary[@"CFBundleVersion"];
  if(![build isKindOfClass:NSString.class])return;
  auto path=[@"/saomd-rank/ranking/catalog?build=" stringByAppendingString:build];
  [client readPath:path completion:^(NSDictionary *reply,NSError *error){
   if(error||!valid()||![reply[@"scope"]isEqual:@"registered-ranking-catalog"]||
      ![reply[@"player_id"]isEqual:owner[@"player_id"]]||
      ![reply[@"events"]isKindOfClass:NSArray.class]||[reply[@"events"]count]>256)return;
   NSMutableDictionary *catalog=[NSMutableDictionary dictionary];
   const auto now=NSProcessInfo.processInfo.systemUptime;
   for(id entry in reply[@"events"]){
    if(![entry isKindOfClass:NSDictionary.class])continue;
    auto event=entry[@"event_id"],seconds=entry[@"seconds_left"],rules=entry[@"rules"];
    if(![event isKindOfClass:NSNumber.class]||![event unsignedIntValue]||
       ![seconds isKindOfClass:NSNumber.class]||[seconds doubleValue]<=0||
       ![rules isKindOfClass:NSArray.class]||![rules count]||[rules count]>128)continue;
    NSMutableArray *checked=[NSMutableArray array];
    for(id rule in rules)if([rule isKindOfClass:NSDictionary.class]&&
       [rule[@"event_id"]isEqual:event]&&[rule[@"quest_id"]isKindOfClass:NSNumber.class]&&
       [rule[@"quest_difficulty"]isKindOfClass:NSNumber.class]&&
       [rule[@"dealt_damage_multiplier"]isKindOfClass:NSNumber.class]&&
       [rule[@"received_damage_multiplier"]isKindOfClass:NSNumber.class])
     [checked addObject:rule];
    id mode=entry[@"mode"];
    if(bool([mode isEqual:@4])!=isGuildRankingEvent([event unsignedIntValue]))continue;
    if(checked.count)catalog[event]=@{@"rules":checked,@"until":@(now+[seconds doubleValue]),
     @"mode":floorInteger(mode,255)?mode:@0};
   }
   rankingCatalog=catalog;
   id points=reply[@"story_points"];
   if([points isKindOfClass:NSArray.class]&&[points count]<=1024)for(id entry in points){
    if(![entry isKindOfClass:NSDictionary.class])continue;
    id event=entry[@"event_id"],amount=entry[@"points"];
    if(![event isKindOfClass:NSNumber.class]||![amount isKindOfClass:NSNumber.class]||
       [event longLongValue]<1||[event longLongValue]>INT32_MAX||
       [amount longLongValue]<1||[amount longLongValue]>INT32_MAX)continue;
    const auto eventID=[event unsignedIntValue];
    storyPoints[eventID]=std::max(storyPoints[eventID],[amount unsignedIntValue]);
   }
   auto extra=reply[@"extra_quests"];
   auto rows=[extra isKindOfClass:NSDictionary.class]?extra[@"events"]:nil;
   if(![rows isKindOfClass:NSArray.class]||[rows count]>512)return;
   auto used=extra[@"daily_used"];
   if(![used isKindOfClass:NSArray.class]||[used count]>13)return;
   sao_apply_guild_castle_statuses(reply[@"guild_castles"]?:@[]);
   NSMutableDictionary *scheduled=[NSMutableDictionary dictionary];
   for(id entry in rows){
    if(![entry isKindOfClass:NSDictionary.class])continue;
    id event=entry[@"event_id"], seconds=entry[@"seconds_left"], banner=entry[@"banner"], top=entry[@"top"];
    if(![event isKindOfClass:NSNumber.class]||![event unsignedIntValue]||
       ![seconds isKindOfClass:NSNumber.class]||[seconds doubleValue]<=0||[seconds doubleValue]>604800||
       ![banner isKindOfClass:NSString.class]||![top isKindOfClass:NSString.class])continue;
    if(([banner length]&&!sao_original_event_banner_path(banner))||([top length]&&!sao_original_event_banner_path(top)))continue;
    if([event isEqual:@(shadowyCastleEvent)]&&
       (!loadShadowyCastleStage()||!applyShadowyCastleStatus(reply[@"floor_status"])))continue;
    if(saomd::guildCastleEvent([event unsignedIntValue])&&!guildCastles[event])continue;
    bool crystals=[event isEqual:@40011801], cubes=[event isEqual:@40011901];
    if(crystals||cubes){
     bool complete=true;
     for(unsigned quest=crystals?4001121:4001181;quest<=(crystals?4001171:4001241);quest+=10)
      if(![used containsObject:@(quest)]){complete=false;break;}
     if(complete)continue;
    }
    scheduled[event]=@(now+[seconds doubleValue]);
   }
   extraQuestSchedule=[scheduled copy];
  }];
 }
 bool showExtraQuestEvent(uint32_t event){
  if(saomd::guildCastleEvent(event)&&!projectGuildCastle(guildCastles[@(event)],false))return false;
  if(event==shadowyCastleEvent&&(!shadowyCastleStatus||!applyShadowyCastleStatus(shadowyCastleStatus)))return false;
  if(extraQuestSchedule)return [extraQuestSchedule[@(event)]doubleValue]>NSProcessInfo.processInfo.systemUptime;
  return event==40010901||event==40011001||event==40011101;
 }
 bool pilotSelection(const unsigned char *state){
  auto id=reinterpret_cast<uint32_t(*)(const void *)>(image+0x900c);
  auto level=reinterpret_cast<uint8_t(*)(const void *)>(image+0xac34);
  return state&&id(state+0x88)==pilotRankingEvent&&id(state+0x1a0)==pilotRankingQuest&&level(state+0x1c8)==1;
 }
 NSDictionary *selectedRankingRule(const unsigned char *state){
  if(!state)return nil;
  auto id=reinterpret_cast<uint32_t(*)(const void *)>(image+0x900c);
  auto level=reinterpret_cast<uint8_t(*)(const void *)>(image+0xac34);
  return rankingRule(id(state+0x88),id(state+0x1a0),level(state+0x1c8));
 }
 void copyRankingCombat(NSMutableDictionary *witness,const unsigned char *state,NSDictionary *rule){
  // Original GameplayInfo uses the same protected accessor for both totals.
  auto amount=reinterpret_cast<uint64_t(*)(const void *)>(image+0x2dda4);
  auto dealt=amount(state+0x7b0),taken=amount(state+0x780);
  if(!dealt||dealt>INT32_MAX||taken>INT32_MAX)return;
  uint64_t dealtRate=rule?[rule[@"dealt_damage_multiplier"]unsignedIntValue]:10000;
  uint64_t takenRate=rule?[rule[@"received_damage_multiplier"]unsignedIntValue]:10000;
  auto credit=dealt*dealtRate/10000,penalty=taken*takenRate/10000;
  auto score=credit>penalty?credit-penalty:0;
  if(score>INT32_MAX)return;
  witness[@"enemy_damage"]=@(dealt);
  witness[@"player_damage"]=@(taken);
  witness[@"event_score"]=@(score);
 }
 NSDictionary *observePilotResult(const void *result,NSString *run,NSArray *resultDrops){
  auto row=[journal current:nil];auto selection=row[@"start"];
  if(!run||![selection[@"run_id"]isEqual:run]||row[@"completion"]||
     ![selection[@"quest_id"]isEqual:@(pilotRankingQuest)]||![selection[@"difficulty"]isEqual:@1])return nil;
  auto state=gameplayState();
  if(!pilotSelection(state))return nil;
  auto stage=reinterpret_cast<uint32_t(*)(const void *)>(image+0x900c)(state+0x128);
  // The original GameplayInfo serializer uses these same fields for quest_clear,
  // dead_count, last_stage_id and is_crash. The returned rank grade is time-only.
  auto clear=reinterpret_cast<uint8_t(*)(const void *)>(image+0x2e244)(state+0x5e0);
  auto deaths=reinterpret_cast<uint32_t(*)(const void *)>(image+0xcc74)(state+0x608);
  bool crashed=saomd::scoutRead<uint8_t>(state,0x94e)!=0;
  ++rankingResultWitnesses;
  rankingResultTrace=@{@"clear":@(clear),@"stage":@(stage),@"crashed":@(crashed)};
  auto witness=[saomd::pilotRankingClear(result,image,stage,clear,deaths,crashed) mutableCopy];
  if(witness){
   witness[@"ranking_event_id"]=@(pilotRankingEvent);
   copyRankingCombat(witness,state,nil);
   auto trace=[rankingResultTrace mutableCopy];trace[@"combat_captured"]=@(witness[@"event_score"]!=nil);
   rankingResultTrace=trace;
  }
  auto drops=resultDrops?:[nativeDrops copy];
  if(!witness||![journal observeSave:witness nativeDrops:drops error:nil])return nil;
  auto completed=[journal completeObservedClear:run error:nil];
  if(completed){++rankingResultAccepted;nativeDrops=nil;}
  return completed;
 }
 NSDictionary *observeRankingResult(const void *result,NSDictionary *rule,NSString *run,NSArray *drops,uint32_t points){
  auto state=gameplayState();
  auto row=[journal current:nil];
  auto selection=row[@"start"];
  auto quest=rule[@"quest_id"],difficulty=rule[@"quest_difficulty"];
  const bool guildRanking=isGuildRankingBattle([quest unsignedIntValue],[difficulty unsignedCharValue]);
  if(!state||!run||![selection[@"run_id"]isEqual:run]||row[@"completion"]||
     ![selection[@"quest_id"]isEqual:quest]||![selection[@"difficulty"]isEqual:difficulty]||
     (guildRanking&&![row[@"gameplay_context"][@"guild_ranking_session"]isKindOfClass:NSString.class])||
     ![selectedRankingRule(state)isEqual:rule]||
     saomd::scoutRead<uint8_t>(state,0x94e)||
     reinterpret_cast<uint8_t(*)(const void *)>(image+0x2e244)(state+0x5e0)!=1)return nil;
  auto stage=reinterpret_cast<uint32_t(*)(const void *)>(image+0x900c)(state+0x128);
  auto seconds=saomd::scoutRead<float>(result,0x70);
  if(!stage||stage/100!=[quest unsignedIntValue]||!(seconds>0&&seconds<=86400))return nil;
  auto witness=[@{@"last_stage_id":@(stage),@"elapsed_time":@(seconds),@"quest_clear":@1,
   @"dead_count":@(reinterpret_cast<uint32_t(*)(const void *)>(image+0xcc74)(state+0x608))}mutableCopy];
  copyRankingCombat(witness,state,rule);
  if(![journal observeSave:witness nativeDrops:drops?:[nativeDrops copy] error:nil])return nil;
  auto complete=[journal completeQuest:quest difficulty:difficulty elapsed:@(seconds)
   nativeDrops:drops eventID:[rule[@"event_id"]unsignedIntValue] eventPoints:guildRanking?0:points error:nil];
  if(complete){++rankingResultAccepted;nativeDrops=nil;}
  return complete;
 }
 NSDictionary *guildCombat(const unsigned char *state){
  const auto game=api();
  const auto user=game?saomd::scoutRead<const void *>(game,0x60):nullptr;
  if(!state||!user||!saomd::scoutRead<std::uint64_t>(user,0x128))return nil;
  const auto uid=saomd::scoutRead<std::uint64_t>(game,0x80);
  if(!uid)return nil;
  // The original action_counts table maps 0 to max_combo_count and 15 to parry_count.
  const auto counter=reinterpret_cast<std::int32_t(*)(const void *,std::uint32_t,std::uint64_t)>(image+0x166f8);
  const auto combo=counter(state,0,uid),parries=counter(state,15,uid);
  if(combo<0||combo>100000||parries<0||parries>100000)return nil;
  auto evidence=[@{@"combo":@(combo),@"parries":@(parries)}mutableCopy];
  std::uint32_t quest=0;std::uint8_t difficulty=0;
  auto session=sao_guild_coop_session(coopPartyForBattle(state,quest,difficulty));
  if(!session)session=[journal current:nil][@"gameplay_context"][@"guild_coop_session"];
  if(session)evidence[@"coop_session"]=session;
  return evidence;
 }
 void observeSave(NSDictionary *value,bool multi){
  if(!valid())return;
  NSArray *drops=nativeDrops.count?[nativeDrops copy]:nil;
  auto state=gameplayState();
  auto witness=[value mutableCopy];
  if(auto combat=guildCombat(state))witness[@"guild_combat"]=combat;
  auto rule=selectedRankingRule(state);
  const bool pilot=pilotSelection(state)&&(!rule||pilotOpen());
  if(!pilot&&!rule){
   if(multi&&!prepareCoopSave(state,value))return;
   if([journal observeSave:witness nativeDrops:multi?(drops?:@[]):drops error:nil])nativeDrops=nil;
   return;
  }
  const bool guildRanking=isGuildRankingBattle([rule[@"quest_id"]unsignedIntValue],[rule[@"quest_difficulty"]unsignedCharValue]);
  if(guildRanking&&(!multi||!prepareCoopSave(state,value)))return;
  auto row=[journal current:nil];
  auto selection=row[@"start"];
  auto quest=pilot?@(pilotRankingQuest):rule[@"quest_id"];
  auto difficulty=pilot?@1:rule[@"quest_difficulty"];
  if(![selection[@"quest_id"]isEqual:quest]||![selection[@"difficulty"]isEqual:difficulty]||row[@"completion"])return;
  ++rankingSaveObserved;
  auto stage=value[@"last_stage_id"];
  if(pilot&&stage&&![stage isEqual:@0]&&![stage isEqual:@(pilotRankingStage)]){++rankingSaveRejected;return;}
  if(pilot)witness[@"last_stage_id"]=@(pilotRankingStage);
  else if(![stage unsignedIntValue]){
   witness[@"last_stage_id"]=@(reinterpret_cast<uint32_t(*)(const void *)>(image+0x900c)(state+0x128));
  }
  if([value[@"quest_clear"]isEqual:@1]){
   // Only the one-stage pilot has a verified recovery path without a result.
   if(pilot)witness[@"ranking_native_clear"]=@YES;
   witness[@"ranking_event_id"]=pilot?@(pilotRankingEvent):rule[@"event_id"];
   copyRankingCombat(witness,state,pilot?nil:rule);
  }
  if(![journal observeSave:witness nativeDrops:guildRanking?(drops?:@[]):drops error:nil]){++rankingSaveRejected;return;}
  nativeDrops=nil;
  if(!pilot||![value[@"quest_clear"]isEqual:@1])return;
  NSString *run=selection[@"run_id"];
  // Let the original result deliver the final drop list first. Some ranking
  // exits display results through the multiplayer route and skip that callback.
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW,2*NSEC_PER_SEC),dispatch_get_main_queue(),^{
   if(valid()&&completeObservedClear(run))recover();
  });
 }
 uint32_t coopPartyForBattle(const unsigned char *state,uint32_t &quest,uint8_t &difficulty){
  if(!state||!saomd::scoutRead<uint8_t>(state,0x2d1))return 0;
  auto game=api();
  if(!game)return 0;
  auto party=saomd::scoutRead<const void *>(game,0xb8);
  if(!party||saomd::scoutRead<uintptr_t>(party,0)!=image+0x11b7ad0)return 0;
  quest=reinterpret_cast<uint32_t(*)(const void *)>(image+0x900c)(state+0x1a0);
  difficulty=reinterpret_cast<uint8_t(*)(const void *)>(image+0xac34)(state+0x1c8);
  if(sao_pvp_is_battle_test_quest(quest)||!saomd::originalCoopDifficulty(quest,difficulty)||
     saomd::scoutRead<uint32_t>(party,0x80)!=quest||saomd::scoutRead<uint8_t>(party,0x84)!=difficulty)return 0;
  auto uid=saomd::scoutRead<uint64_t>(game,0x80);
  for(auto offset:{0xa0,0xa8,0xb0})
   if(uid&&saomd::scoutRead<uint64_t>(party,offset)==uid)return saomd::scoutRead<uint32_t>(party,0x20);
  return 0;
 }
 bool prepareCoopSave(const unsigned char *state,NSDictionary *value){
  uint32_t quest=0;uint8_t difficulty=0;
  auto party=coopPartyForBattle(state,quest,difficulty);
  auto stage=value[@"last_stage_id"],elapsed=value[@"elapsed_time"];
  if(!party||![stage isKindOfClass:NSNumber.class]||[stage unsignedIntValue]/100!=quest||
     ![elapsed isKindOfClass:NSNumber.class]||!([elapsed doubleValue]>0&&[elapsed doubleValue]<=86400)||
     ![@[@1,@2] containsObject:value[@"mode"]?:NSNull.null])return false;
  auto row=[journal current:nil];
  auto prior=row[@"start"];
  const bool guildRanking=isGuildRankingBattle(quest,difficulty);
  if([prior[@"quest_id"]isEqual:@(quest)]&&[prior[@"difficulty"]isEqual:@(difficulty)]){
   if(!row[@"completion"]&&[row[@"gameplay_context"][@"coop_party"]isEqual:@(party)]&&
      (!guildRanking||[row[@"gameplay_context"][@"guild_ranking_session"]isKindOfClass:NSString.class]))return true;
   if(row[@"completion"]&&[row[@"gameplay_context"][@"coop_party"]isEqual:@(party)]&&
      [row[@"save"][@"last_stage_id"]isEqual:stage]&&[row[@"save"][@"elapsed_time"]isEqual:elapsed])return false;
  }
  auto context=[sao_gameplay_quest_context(quest) mutableCopy];
  if(!context)return false;
  context[@"coop_party"]=@(party);
  if(auto session=sao_guild_coop_session(party)){
   context[@"guild_coop_session"]=session;
   if(saomd::guildCastleEventForQuest(quest))context[@"guild_castle_session"]=session;
   if(guildRanking)context[@"guild_ranking_session"]=session;
  }
  if(saomd::guildCastleEventForQuest(quest)&&!context[@"guild_castle_session"])return false;
  if(guildRanking&&!context[@"guild_ranking_session"])return false;
  if(![journal beginQuest:@(quest) difficulty:@(difficulty) gameplayContext:context error:nil])return false;
  ++starts;
  return true;
 }
 bool completeObservedClear(NSString *run){
  if(![journal completeObservedClear:run error:nil])return false;
  ++rankingFallback;return true;
 }
 void recoverInterruptedRankingSave(){
  auto row=[journal current:nil];completeObservedClear(row[@"start"][@"run_id"]);
 }
 bool pilotOpen(){return pilotUntil>NSProcessInfo.processInfo.systemUptime;}
 bool pilotReply(NSDictionary *reply){
  return [reply[@"ep_source"]isEqual:@"pilot-50-per-clear"]&&
   [reply[@"event_id"]isEqual:@(pilotRankingEvent)]&&[reply[@"quest_id"]isEqual:@(pilotRankingQuest)]&&
   [reply[@"difficulty"]isEqual:@1]&&[reply[@"player_id"]isEqual:owner[@"player_id"]];
 }
 void queuePilotRewards(uint32_t points){
  if(points<=rewardsQueuedThrough||rewardQueueBusy)return;
  rewardQueueBusy=true;
  [client queueRankingRewards:pilotRankingEvent completion:^(NSDictionary *,NSError *error){
   rewardQueueBusy=false;
   if(!valid())return;
   if(error)++rankingFailures;else rewardsQueuedThrough=points;
  }];
 }
 bool rankingReply(NSDictionary *reply,uint32_t event){
  return !isGuildRankingEvent(event)&&[reply[@"event_id"]isEqual:@(event)]&&[reply[@"player_id"]isEqual:owner[@"player_id"]]&&
   (pilotReply(reply)||[reply[@"ep_source"]isEqual:@"native-drop-event-point"])&&
   [reply[@"season"]isKindOfClass:NSDictionary.class];
 }
 void updateRankingView(NSDictionary *reply,uint32_t eventID){
  if(!rankingReply(reply,eventID))return;
  auto mine=[reply[@"my_result"]isKindOfClass:NSDictionary.class]?reply[@"my_result"]:nil;
  auto total=[mine[@"event_points"]unsignedIntValue];
  if(total)storyPoints[eventID]=std::max(storyPoints[eventID],total);
  auto rows=reinterpret_cast<const void *(*)(void *,uint32_t)>(image+eventQuests)(api(),eventID);
  try{projectRankingStories(eventID,rows);}catch(...){}
  auto event=reinterpret_cast<unsigned char *(*)(void *,uint32_t)>(image+0x40a6a8)(api(),eventID);
  if(event){
   uint32_t fields[]={ [mine[@"place"]unsignedIntValue],[mine[@"group_size"]unsignedIntValue],[mine[@"score"]unsignedIntValue] };
   std::memcpy(event+0x64,&total,sizeof(total));
   std::memcpy(event+0x6c,fields,sizeof(fields));
   const auto percentile=mine[@"placement_percentile_bps"];
   const auto basisPoints=[percentile isKindOfClass:NSNumber.class]?[percentile unsignedIntValue]:0;
   const float percentage=basisPoints<=10000?basisPoints/100.0f:0.0f;
   std::memcpy(event+0x8c,&percentage,sizeof(percentage));
  }
  PlacementRewards tiers;
  for(NSDictionary *row in reply[@"placement_preview"]){
   auto id=static_cast<uint32_t>([row[@"key"]intValue]),group=[row[@"group"]unsignedIntValue];
   auto first=[row[@"target"]unsignedIntValue],last=[row[@"maximum"]unsignedIntValue];
   if(id&&group&&first&&last>=first&&tiers.size()<64)
    tiers.push_back({id,eventID,group,[row[@"bracket"]unsignedCharValue],{},first,last,
     std::min<unsigned>([row[@"appearance"]unsignedIntValue],5)});
  }
  EventPointRewards points;
  for(NSDictionary *milestone in reply[@"milestones"]){
   if(![milestone[@"kind"]isEqual:@"ep"])continue;
   auto group=[milestone[@"group"]unsignedIntValue],target=[milestone[@"target"]unsignedIntValue];
   for(NSDictionary *reward in milestone[@"rewards"]){
    auto content=[reward[@"content_id"]unsignedIntValue];
    if(group&&target&&content&&points.size()<1024)
     points.push_back({group,eventID,target,0,total,content,0});
   }
  }
  std::stable_sort(points.begin(),points.end(),[](auto a,auto b){return a.target<b.target;});
  auto &view=rankingViews[eventID];
  view.placement=std::move(tiers);
  view.points=std::move(points);
  const auto now=NSProcessInfo.processInfo.systemUptime;
  if(pilotReply(reply)&&[reply[@"season"][@"open"]isEqual:@YES])queuePilotRewards(total);
  else if(mine&&now>=view.nextRewardRequest){
   view.nextRewardRequest=now+30;
   [client queueRankingRewards:eventID completion:^(NSDictionary *,NSError *error){
    if(valid()&&error)++rankingFailures;
   }];
  }
 }
 void refreshPilot(){
  auto now=NSProcessInfo.processInfo.systemUptime;
  if(!featuredEvent||!valid()||now<nextPilotRead)return;
  nextPilotRead=now+60;
  [client readRankingEvent:pilotRankingEvent completion:^(NSDictionary *reply,NSError *error){
   if(!valid()||error)return;
   auto season=reply[@"season"];
   pilotUntil=0;
   if(!pilotReply(reply)||![season isKindOfClass:NSDictionary.class]||
      ![season[@"open"]isEqual:@YES]||![season[@"seconds_left"]isKindOfClass:NSNumber.class])return;
   auto seconds=[season[@"seconds_left"]integerValue];
   if(seconds>0&&seconds<=259200){pilotUntil=NSProcessInfo.processInfo.systemUptime+seconds;updateRankingView(reply,pilotRankingEvent);}
  }];
 }
 void recover(){
  refreshRankingCatalog();
  refreshPilot();
  flushRanking();
  if(busy||!valid())return;busy=true;
  NSError *error=nil;auto pending=[journal pending:&error];
  if(error||!pending){busy=false;++failures;return;}
  if(pending.count){settle(pending.firstObject,^(NSDictionary *reply,NSError *failure){
   busy=false;if(!failure&&reply[@"floor_status"])applyShadowyCastleStatus(reply[@"floor_status"]);
  });return;}
  busy=false;if(profileBusy)return;profileBusy=true;auto observedAwards=awards;
  [client readPath:@"/saomd-rank/profile" completion:^(NSDictionary *reply,NSError *failure){
   profileBusy=false;if(busy||observedAwards!=awards)return;
   if(failure||!accept(reply))++failures;
  }];
 }
 NSDictionary *fallback(){
  if(rank)return rank;
  try{auto info=saomd::readNativeUserInfo(api(),reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
   return @{@"rank":@(info.rank),@"rank_exp":@(info.rankPoint),@"exp_into_rank":@(std::max(0,info.rankPoint-info.levelRankPoint)),@"necessary_rank_point":@(std::max(0,info.necessaryRankPoint-info.levelRankPoint))};
  }catch(...){return nil;}
 }
};
Runtime *installed=nullptr;
void deleteScore(uintptr_t image,void *row){
 reinterpret_cast<void(*)(void *)>(image+0x47fca4)(row);
 ::operator delete(row);
}
void *makeScore(uintptr_t image,uint32_t event,NSDictionary *row){
 auto native=saomd::nativeJSONMap(row);
 auto record=::operator new(0x130,std::nothrow);
 if(!record)throw std::bad_alloc();
 std::memset(record,0,0x130);
 auto vtable=image+scoreVtable;std::memcpy(record,&vtable,sizeof(vtable));
 std::memcpy(static_cast<unsigned char *>(record)+0x44,&event,sizeof(event));
 try{reinterpret_cast<void(*)(void *,const saomd::NativeValueMap &)>(image+0x47fd2c)(record,native.asMap());}
 catch(...){deleteScore(image,record);throw;}
 return record;
}
NSDictionary *scoreRow(NSDictionary *player,uint64_t uid,NSDictionary *run,uint32_t position){
 NSMutableArray *characters=[NSMutableArray arrayWithCapacity:3];
 if([run[@"characters"]isKindOfClass:NSArray.class])for(NSDictionary *character in run[@"characters"]){
  auto master=character[@"master_character_id"];
  auto level=character[@"level"]?:character[@"before"][@"level"];
  if([master isKindOfClass:NSNumber.class]&&[master unsignedIntValue]&&
     [level isKindOfClass:NSNumber.class]&&[level unsignedIntValue]>=1&&[level unsignedIntValue]<=100)
   [characters addObject:@{@"master_character_id":master,@"level":level}];
  if(characters.count==3)break;
 }
 auto number=[&](NSString *key)->NSNumber *{
  return [run[key]isKindOfClass:NSNumber.class]?run[key]:@0;
 };
 return @{@"user_id":@(uid),@"user_rank":player[@"user_rank"]?:@1,@"user_name":player[@"name"]?:@"",
  @"ranking_position":@(position),@"score":number(@"score"),
  @"quest_key":run[@"quest_id"]?:@(pilotRankingQuest),@"quest_level":run[@"difficulty"]?:@1,
  @"elapsed_time":@([run[@"duration_ms"]doubleValue]/1000.0),
  @"damage_score":number(@"damage_score"),@"enemy_damage_amount":number(@"damage_dealt"),
  @"player_damage_amount":number(@"damage_taken"),@"clear_bonus":number(@"clear_bonus"),
  @"time_bonus":number(@"time_bonus"),@"characters":characters};
}
bool projectRankingResult(Runtime *r,void *result,uint32_t event,NSDictionary *reply,NSString *run,uint64_t uid,NSArray *characters){
 if(!r->rankingReply(reply,event)||![reply[@"requested_attempt"]isKindOfClass:NSDictionary.class]||
    ![reply[@"my_result"]isKindOfClass:NSDictionary.class]||
    ![reply[@"requested_attempt"][@"run_id"]isEqual:run])return false;
 auto attempt=[reply[@"requested_attempt"]mutableCopy];auto mine=reply[@"my_result"];
 if(characters)attempt[@"characters"]=characters;
 uint32_t gained=[attempt[@"earned_ep"]unsignedIntValue],total=[mine[@"event_points"]unsignedIntValue];
 if(gained>total)return false;
 auto fields=static_cast<unsigned char *>(result);
 if(saomd::scoutRead<void *>(result,0x200)||saomd::scoutRead<void *>(result,0x208))return false;
 void *current=nullptr;
 @try{try{
  r->updateRankingView(reply,event);
  auto place=[mine[@"place"]unsignedIntValue];
  current=makeScore(r->image,event,scoreRow(mine,uid,attempt,place));
 }catch(...){if(current)deleteScore(r->image,current);return false;}}
 @catch(NSException *){if(current)deleteScore(r->image,current);return false;}
 std::memcpy(fields+0x200,&current,sizeof(current));
 // Original parser leaves the previous/adjacent records null when absent.
 // A fabricated rank-zero row makes the client enter the rank-movement UI.
 const uint32_t eventPoints[]={total,gained,gained};
 std::memcpy(fields+0x1bc,eventPoints,sizeof(eventPoints));
 const float multiplier=1;
 std::memcpy(fields+0x1f4,&multiplier,sizeof(multiplier));
 r->presentedScore=current;
 return true;
}
void fetchRankings(void *driver,const std::string &prefix,const std::string &key,uint64_t uid,
                   uint32_t event,const saomd::NativeValueMap &body,RankingReply originalReply){
 auto ctx=gum_interceptor_get_current_invocation();
 auto r=static_cast<Runtime *>(gum_invocation_context_get_replacement_data(ctx));
 auto api=r->api();
 auto call=saomd::scoutRead<const void *>(&originalReply,24);
 if((event!=pilotRankingEvent&&!r->rankingAvailable(event)&&!r->rankingViews.count(event))||!r->valid()||!api||!call||
    saomd::scoutRead<uintptr_t>(call,0)!=r->image+0x11bae98||
    saomd::scoutRead<void *>(call,8)!=api||saomd::scoutRead<uint32_t>(call,16)!=event||
    saomd::scoutRead<void *>(api,0x10)!=driver||saomd::scoutRead<uint64_t>(api,0x80)!=uid){
  r->originalRankingFetch(driver,prefix,key,uid,event,body,std::move(originalReply));return;
 }
 RankingRows empty;
 if(r->guildRankingMode(event)){
  r->openGuildRanking(event);
  originalReply(&empty,true,200);
  return;
 }
 try{
  auto range=saomd::nativeJSONDictionary(body);
  auto first=std::max<uint64_t>(1,[range[@"offset"]unsignedLongLongValue]+1);
  auto count=std::clamp([range[@"limit"]unsignedIntValue],1u,50u);
  auto retained=std::make_shared<saomd::NativeCallback>(&originalReply,reinterpret_cast<void *>(r->image+0x11bae98));
  ++r->rankingBoardOpens;
  [r->client readRankingEvent:event completion:^(NSDictionary *reply,NSError *error){
   if(!r->valid()||r->api()!=api||saomd::scoutRead<uint64_t>(api,0x80)!=uid)return;
   RankingRows rows;
   @try{try{
    if(!error&&r->rankingReply(reply,event)){
     r->updateRankingView(reply,event);
     rows.reserve(50);
     for(NSDictionary *player in reply[@"rows"]){
      auto place=[player[@"place"]unsignedIntValue];
      if(place<first||place-first>=count)continue;
      auto ownerId=[player[@"mine"]boolValue]?uid:
       ([player[@"native_user_id"]isKindOfClass:NSNumber.class]?[player[@"native_user_id"]unsignedLongLongValue]:0);
      rows.push_back(makeScore(r->image,event,scoreRow(player,ownerId,player,place)));
     }
    }
   }catch(...){for(auto row:rows)deleteScore(r->image,row);rows.clear();}}
   @catch(NSException *){for(auto row:rows)deleteScore(r->image,row);rows.clear();}
   // The original callback takes ownership of the records in its event cache.
   retained->invoke<RankingRows *,bool,int>(&rows,true,200);
  }];
 }catch(...){originalReply(&empty,true,200);}
}
const PlacementRewards *readRankingRewards(void *api,uint32_t event){
 auto ctx=gum_interceptor_get_current_invocation();
 auto r=static_cast<Runtime *>(gum_invocation_context_get_replacement_data(ctx));
 auto found=r->rankingViews.find(event);
 if(r->valid()&&found!=r->rankingViews.end()&&!found->second.placement.empty())return &found->second.placement;
 return r->originalRankingRewards(api,event);
}
EventPointRewards readEventPoints(uint32_t event){
 auto ctx=gum_interceptor_get_current_invocation();
 auto r=static_cast<Runtime *>(gum_invocation_context_get_replacement_data(ctx));
 auto rows=r->originalEventPointRewards(event);
 auto found=r->rankingViews.find(event);
 if(rows.empty()&&r->valid()&&found!=r->rankingViews.end())return found->second.points;
 return rows;
}
void refreshRankingPanel(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto panel=gum_invocation_context_get_nth_argument(ctx,0);
 if(r->valid()&&r->rankingViews.count(r->selectedEvent())&&panel&&
    saomd::scoutRead<uintptr_t>(panel,0)==r->image+0x1232918)
  reinterpret_cast<void(*)(void *)>(r->image+0x62dc54)(panel);
}
void selectResultScoreMode(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 if(!r->presentedScore||!r->valid()||
    reinterpret_cast<uintptr_t>(gum_invocation_context_get_return_address(ctx))!=r->image+resultWidgetCaller||
    reinterpret_cast<uintptr_t>(gum_invocation_context_get_nth_argument(ctx,0))!=1)return;
 auto result=reinterpret_cast<const void *(*)(void *,uint32_t)>(r->image+0x3ffad4)(r->api(),0);
 if(!result||saomd::scoutRead<uintptr_t>(result,0)!=r->image+0x112b5a0||
    saomd::scoutRead<const void *>(result,0x200)!=r->presentedScore)return;
 // Use the native score layout in Best Record mode. It paints the final
 // numbers immediately and skips the offline client's battle-only animation setup.
 gum_invocation_context_replace_nth_argument(ctx,0,nullptr);
 ++r->staticScoreWidgets;
 r->rankingResultPhase=@"creating-native-score-panel";
 sao_record_bridge_diagnostics();
}
void showResultScore(void *widget){
 auto ctx=gum_interceptor_get_current_invocation();
 auto r=static_cast<Runtime *>(gum_invocation_context_get_replacement_data(ctx));
 if(widget&&r->presentedScore&&r->valid()&&
    saomd::scoutRead<uintptr_t>(widget,0)==r->image+scoreWidgetVtable&&
    saomd::scoutRead<uint8_t>(widget,0x2b0)==0&&
    saomd::scoutRead<const void *>(widget,0x460)==r->presentedScore){
  // State 13 reveals the stock Continue button. The result wrapper already
  // wired its own completion callback, which advances to the trophy layer.
  r->presentedScore=nullptr;
  reinterpret_cast<void(*)(void *,uint32_t)>(r->image+setScoreState)(widget,scoreContinueState);
  ++r->staticScoreShows;
  r->rankingResultPhase=@"native-score-panel-ready";
  sao_record_bridge_diagnostics();
  return;
 }
 r->originalShowScore(widget);
}
const void *placementRewardRow(GumInvocationContext *ctx){
 // All three reward calls retain the same 32-byte reward row in x26.
 // The last four bytes are the selected event ID added by the list builder.
 auto row=reinterpret_cast<const void *>(ctx->cpu_context->x[26]);
 if(!row||saomd::scoutRead<uint32_t>(row,0x1c)!=pilotRankingEvent||
    saomd::scoutRead<uint8_t>(row,0xc)!=3)return nullptr;
 return row;
}
uint32_t rewardPodiumPlace(const void *row){
 if(!row)return 0;
 auto place=saomd::scoutRead<uint32_t>(row,0x10);
 return place>=1&&place<=3&&place==saomd::scoutRead<uint32_t>(row,0x14)?place:0;
}
void selectPodiumPalette(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto call=static_cast<PodiumPalette *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(PodiumPalette)));
 *call={};
 auto caller=reinterpret_cast<uintptr_t>(gum_invocation_context_get_return_address(ctx));
 const bool reward=caller==r->image+rewardRowPaletteCaller;
 if((!reward&&caller!=r->image+rankingRowPaletteCaller)||!NSThread.isMainThread||!r->current()||
    reinterpret_cast<uintptr_t>(gum_invocation_context_get_nth_argument(ctx,0))!=pilotRankingEvent)return;
 auto place=reinterpret_cast<uintptr_t>(gum_invocation_context_get_nth_argument(ctx,1));
 if(place<1||place>3||!ctx->cpu_context->x[8]||(reward&&rewardPodiumPlace(placementRewardRow(ctx))!=place))return;
 // Build609 returns the palette through AArch64's indirect-result register.
 // The first three original records carry the matching row art and badges.
 auto table=reinterpret_cast<const void *>(r->image+nativeRankingPalettes);
 auto begin=saomd::scoutRead<uintptr_t>(table,0),end=saomd::scoutRead<uintptr_t>(table,8);
 if(!begin||end<begin||end-begin<3*rankingPaletteBytes)return;
 auto palette=reinterpret_cast<const void *>(begin+(place-1)*rankingPaletteBytes);
 if(saomd::scoutRead<uint32_t>(palette,0)!=place||saomd::scoutRead<uint32_t>(palette,4)!=place)return;
 *call={reinterpret_cast<void *>(ctx->cpu_context->x[8]),palette,reward};
}
void restorePodiumPalette(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto call=static_cast<const PodiumPalette *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(PodiumPalette)));
 if(!call->output)return;
 // Render the exact podium palette after the game's reward-tier and
 // personal-row fallbacks. The green owner outline is rendered separately.
 std::memcpy(call->output,call->original,rankingPaletteBytes);
 if(call->reward)++r->podiumRewardPalettes;
 else ++r->podiumPaletteRows;
}
const void *decodeLocalTexture(Runtime *r,const std::string &cacheKey,NSString *path,NSUInteger maxBytes,
    unsigned &artworkMissing,unsigned &decodeFailures){
 auto director=reinterpret_cast<void *(*)()>(r->image+directorInstance)();
 auto cache=director?reinterpret_cast<unsigned char *(*)(void *)>(r->image+directorTextureCache)(director):nullptr;
 if(!cache){++decodeFailures;return nullptr;}
 // Lookup the same cache key used by the original addImage(Image*, key).
 auto entry=reinterpret_cast<const void *(*)(void *,const std::string &)>(r->image+textureCacheFind)(cache+0x160,cacheKey);
 if(entry){
  auto texture=saomd::scoutRead<const void *>(entry,0x28);
  if(texture&&saomd::scoutRead<uint32_t>(texture,0x18))return texture;
  ++decodeFailures;return nullptr;
 }
 NSData *bytes=path?[NSData dataWithContentsOfFile:path]:nil;
 if(!bytes||bytes.length<24||bytes.length>maxBytes){++artworkMissing;return nullptr;}
 auto raw=::operator new(0x158,std::nothrow);
 if(!raw){++decodeFailures;return nullptr;}
 reinterpret_cast<void(*)(void *)>(r->image+imageConstruct)(raw);
 std::unique_ptr<void,void(*)(void *)> decoded(raw,reinterpret_cast<void(*)(void *)>(r->image+releaseRef));
 if(!reinterpret_cast<bool(*)(void *,const void *,size_t)>(r->image+imageDecode)(decoded.get(),bytes.bytes,bytes.length)){
  ++decodeFailures;return nullptr;
 }
 auto texture=reinterpret_cast<const void *(*)(void *,void *,const std::string &)>(r->image+cacheDecodedTexture)(cache,decoded.get(),cacheKey);
 if(!texture||!saomd::scoutRead<uint32_t>(texture,0x18)){++decodeFailures;return nullptr;}
 return texture;
}
const void *decodePodiumTexture(Runtime *r,PodiumArt art,uint32_t place){
 NSString *format=@"button_ranking_list_%02u.png";
 if(art==PodiumArt::badge)format=@"image_ranking_badge_%02u.png";
 if(art==PodiumArt::reward)format=@"button_reward_list_%02u.png";
 NSString *filename=[NSString stringWithFormat:format,place];
 std::string cacheKey="SAOMDPodium/";
 cacheKey+=filename.UTF8String;
 NSURL *folder=[NSBundle.mainBundle.resourceURL URLByAppendingPathComponent:@"SAOMDPodium" isDirectory:YES];
 NSString *path=[folder URLByAppendingPathComponent:filename].path;
 return decodeLocalTexture(r,cacheKey,path,65536,r->podiumArtworkMissing,r->podiumDecodeFailures);
}
bool bindLocalTexture(Runtime *r,void *renderer,const void *texture,unsigned &spriteFailures,unsigned &bindingFailures){
 auto director=reinterpret_cast<const void *(*)()>(r->image+directorInstance)();
 const float scale=director?saomd::scoutRead<float>(director,0x1b0):0;
 if(!std::isfinite(scale)||scale<=0){++spriteFailures;return false;}
 // The texture reports pixel dimensions. The stock sprite factory takes points.
 const float frame[]={0,0,saomd::scoutRead<float>(texture,0x24)/scale,saomd::scoutRead<float>(texture,0x28)/scale};
 if(!std::isfinite(frame[2])||!std::isfinite(frame[3])||frame[2]<=0||frame[3]<=0){++spriteFailures;return false;}
 auto getTexture=reinterpret_cast<const void *(*)(const void *)>(r->image+spriteTexture);
 auto sprite=reinterpret_cast<const void *(*)(const void *,const float *,bool)>(r->image+spriteFromTexture)(texture,frame,false);
 if(!sprite||getTexture(sprite)!=texture){++spriteFailures;return false;}
 auto rect=reinterpret_cast<const void *>(r->image+defaultTextureRect);
 reinterpret_cast<bool(*)(void *,const void *,const void *,const void *)>(r->image+applyScale9Sprite)(renderer,sprite,rect,rect);
 auto inner=saomd::scoutRead<const void *>(renderer,0x2e8);
 if(!inner||getTexture(inner)!=texture){++bindingFailures;return false;}
 return true;
}
struct MedalTextureCall {void *renderer;unsigned poster;};
void identifyMedalTexture(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto call=static_cast<MedalTextureCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(MedalTextureCall)));
 *call={};
 const auto caller=reinterpret_cast<uintptr_t>(gum_invocation_context_get_return_address(ctx));
 if(!NSThread.isMainThread||
    (caller!=r->image+scoutButtonTextureReturn&&caller!=r->image+scoutImageTextureReturn))return;
 auto name=static_cast<const std::string *>(gum_invocation_context_get_nth_argument(ctx,1));
 auto renderer=gum_invocation_context_get_nth_argument(ctx,0);
 if(!name||!renderer||saomd::scoutRead<uintptr_t>(renderer,0)!=r->image+scale9Vtable)return;
 // The original Medal Scout has both Button and ImageView posters. They
 // share Scale9Sprite's file loader, then update their own layout afterward.
 if(*name=="images/lottery/medal/110085_medal_top.png")*call={renderer,110085};
 else if(*name=="images/lottery/medal/110086_medal_top.png")*call={renderer,110086};
 else if(*name=="images/lottery/medal/110087_medal_top.png")*call={renderer,110087};
}
void bindMedalTexture(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto call=static_cast<const MedalTextureCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(MedalTextureCall)));
 if(!call->renderer)return;
 auto &failures=r->medalPosterFailures;
 @try{try{
  NSString *key=[NSString stringWithFormat:@"%u_medal_top.png",call->poster];
  std::string cacheKey="SAOMDMedal/";
  cacheKey+=key.UTF8String;
  // Resolve the signed artwork key directly. The process-local filename map
  // may not be populated when the first Scout widgets open after a relaunch.
  auto texture=decodeLocalTexture(r,cacheKey,SAOScoutArtPath(key),512*1024,failures,failures);
  if(!texture||!bindLocalTexture(r,call->renderer,texture,failures,failures))return;
  gum_invocation_context_replace_return_value(ctx,GUINT_TO_POINTER(1));
  ++r->medalPosterBindings;
 }catch(...){++failures;}}
 @catch(NSException *){++failures;}
}
void enterTutorialPosterGate(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto guide=static_cast<bool *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(bool)));
 *guide=false;
 if(!NSThread.isMainThread||reinterpret_cast<uintptr_t>(gum_invocation_context_get_return_address(ctx))!=r->image+0x20cec0)return;
 auto lottery=gum_invocation_context_get_nth_argument(ctx,0);
 *guide=lottery&&saomd::scoutRead<uint32_t>(lottery,0x30)==4005;
}
void leaveTutorialPosterGate(GumInvocationContext *ctx,gpointer){
 auto guide=static_cast<const bool *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(bool)));
 // This caller only controls the art widget. The free draw's catalogue,
 // costs, quantity and purchase route still use the unchanged native values.
 if(*guide)gum_invocation_context_replace_return_value(ctx,GUINT_TO_POINTER(1));
}
void loadPodiumTexture(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 const auto caller=reinterpret_cast<uintptr_t>(gum_invocation_context_get_return_address(ctx));
 if(caller==r->image+0x20cfb8&&NSThread.isMainThread&&!gum_invocation_context_get_nth_argument(ctx,2)){
  auto filename=static_cast<const std::string *>(gum_invocation_context_get_nth_argument(ctx,1));
  constexpr char poster[]="images/lottery/image_lottery_tutorial_4005_s.png";
  if(!filename||*filename!=poster)return;
  auto widget=gum_invocation_context_get_nth_argument(ctx,0);
  auto renderer=widget?saomd::scoutRead<void *>(widget,0x470):nullptr;
  if(!renderer||saomd::scoutRead<uintptr_t>(renderer,0)!=r->image+scale9Vtable){++r->tutorialPosterFailures;return;}
  auto &failures=r->tutorialPosterFailures;
  @try{try{
   auto texture=decodeLocalTexture(r,"SAOMDBeginnerScout/4005",sao_original_startup_resource_path(@"images/lottery/image_lottery_tutorial_4005_s.png"),
                                  512*1024,failures,failures);
   if(!texture||!bindLocalTexture(r,renderer,texture,failures,failures))return;
   uint32_t localTexture=0;
   std::memcpy(static_cast<unsigned char *>(widget)+0x478,&localTexture,sizeof(localTexture));
   reinterpret_cast<void (*)(void *)>(r->image+finishBadgeTexture)(widget);
   static const std::string empty;
   gum_invocation_context_replace_nth_argument(ctx,1,const_cast<std::string *>(&empty));
   ++r->tutorialPosterBindings;
  }catch(...){++failures;}}@catch(NSException *){++failures;}
  return;
 }
 const bool reward=caller==r->image+rewardRowTextureCaller||caller==r->image+rewardBadgeTextureCaller;
 if((!reward&&caller!=r->image+rowTextureCaller&&caller!=r->image+badgeTextureCaller)||
    !NSThread.isMainThread||!r->current()||gum_invocation_context_get_nth_argument(ctx,2))return;
 const bool badge=caller==r->image+badgeTextureCaller||caller==r->image+rewardBadgeTextureCaller;
 uint32_t place;
 if(reward){
  auto row=placementRewardRow(ctx);
  if(!row)return;
  place=rewardPodiumPlace(row);
  if(badge&&!place){
   // Follow the stock badge selected by the original placement palette.
   auto name=static_cast<const std::string *>(gum_invocation_context_get_nth_argument(ctx,1));
   if(!name)return;
   if(*name=="images/event/ranking/badge/image_ranking_badge_04.png")place=4;
   else if(*name=="images/event/ranking/badge/image_ranking_badge_05.png")place=5;
   else if(*name=="images/event/ranking/badge/image_ranking_badge_06.png")place=6;
   else return;
  }
  // Standard tiers use artwork 00. Bind it explicitly on recycled rows,
  // since the game's file loader can leave the previous podium art in place.
 }else{
  // The group leaderboard calls retain their EventHighScore in x28.
  auto score=reinterpret_cast<const void *>(ctx->cpu_context->x[28]);
  if(!score||saomd::scoutRead<uintptr_t>(score,0)!=r->image+scoreVtable||
     saomd::scoutRead<uint32_t>(score,0x44)!=pilotRankingEvent)return;
  place=saomd::scoutRead<uint32_t>(score,0x34);
  if(place<1||place>3)return;
 }
 auto widget=gum_invocation_context_get_nth_argument(ctx,0);
 if(!widget)return;
 auto renderer=saomd::scoutRead<void *>(widget,badge?0x470:0x458);
 if(!renderer||saomd::scoutRead<uintptr_t>(renderer,0)!=r->image+scale9Vtable)return;
 @try{try{
  auto art=badge?PodiumArt::badge:reward?PodiumArt::reward:PodiumArt::leaderboard;
  auto texture=decodePodiumTexture(r,art,place);
  if(!texture)return;
  if(!bindLocalTexture(r,renderer,texture,r->podiumSpriteFailures,r->podiumBindingFailures))return;
  if(badge){
   uint32_t localTexture=0;
   std::memcpy(static_cast<unsigned char *>(widget)+0x478,&localTexture,sizeof(localTexture));
   if(reward)++r->podiumRewardBadges;
   else ++r->podiumBadges;
  }else if(reward){
   ++r->podiumRewardBackgrounds;
   if(!place)++r->podiumRewardStandardBackgrounds;
  }
  else ++r->podiumBackgrounds;
  // Keep the original sizing and layout update. An empty filename makes
  // the pending loadTexture call return before it can replace this texture.
  reinterpret_cast<void(*)(void *)>(r->image+(badge?finishBadgeTexture:finishRowTexture))(widget);
  static const std::string empty;
  gum_invocation_context_replace_nth_argument(ctx,1,const_cast<std::string *>(&empty));
 }catch(...){++r->podiumBindingFailures;}}
 @catch(NSException *){++r->podiumBindingFailures;}
}
void observeRankingMultiSave(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 if(!r->valid()||
    reinterpret_cast<uintptr_t>(gum_invocation_context_get_return_address(ctx))!=r->image+0x19d1c||
    gum_invocation_context_get_nth_argument(ctx,0)!=r->api())return;
 auto body=static_cast<const saomd::NativeValueMap *>(gum_invocation_context_get_nth_argument(ctx,1));
 if(!body)return;
 @try{try{r->observeSave(saomd::nativeJSONDictionary(*body),true);}catch(...){++r->rankingSaveRejected;}}
 @catch(NSException *){++r->rankingSaveRejected;}
}
// Both original callers place their three-pointer row vector at comparator +24.
void eventSortEnter(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto call=static_cast<ExtraListSort *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(ExtraListSort)));
 *call={};
 auto caller=reinterpret_cast<uintptr_t>(gum_invocation_context_get_return_address(ctx));
 if((caller!=r->image+extraListSortCaller&&caller!=r->image+extraListCountCaller)||!r->valid())return;
 r->refreshRankingCatalog();
 auto begin=reinterpret_cast<uintptr_t>(gum_invocation_context_get_nth_argument(ctx,0));
 auto end=reinterpret_cast<uintptr_t>(gum_invocation_context_get_nth_argument(ctx,1));
 if(!begin||begin%alignof(ExtraListRow)||end<=begin||(end-begin)%sizeof(ExtraListRow)||
    (end-begin)/sizeof(ExtraListRow)>1024)return;
 auto compare=static_cast<unsigned char *>(gum_invocation_context_get_nth_argument(ctx,2));
 if(!compare)return;
 auto vector=reinterpret_cast<ExtraListRow **>(compare+24);
 if(reinterpret_cast<uintptr_t>(vector[0])!=begin||reinterpret_cast<uintptr_t>(vector[1])!=end||
    reinterpret_cast<uintptr_t>(vector[2])<end)return;
 *call={vector+1,vector[0]};
}
void eventSortLeave(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto call=static_cast<ExtraListSort *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(ExtraListSort)));
 if(!call->begin)return;
 auto end=*call->end;
 auto retained=std::remove_if(call->begin,end,[r](const ExtraListRow &row){
  return row.event&&saomd::scoutRead<uintptr_t>(row.event,0)==r->image+eventListRowVtable&&
   !r->showExtraQuestEvent(saomd::scoutRead<uint32_t>(row.event,8));
 });
 *call->end=retained;
 auto next=call->begin;
 for(auto row=call->begin;row!=retained;++row){
  if(!row->event||saomd::scoutRead<uintptr_t>(row->event,0)!=r->image+eventListRowVtable||
     !r->rankingAvailable(saomd::scoutRead<uint32_t>(row->event,8)))continue;
  if(row!=next){std::rotate(next,row,row+1);++r->featuredEventPromotions;}
  ++next;
 }
}
struct BoardQuestCall {uint32_t event;bool hidden;};
void boardEventEnter(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto call=static_cast<BoardQuestCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(BoardQuestCall)));
 *call={};
 if(!r->valid()||gum_invocation_context_get_nth_argument(ctx,0)!=r->api())return;
 call->event=static_cast<uint32_t>(reinterpret_cast<uintptr_t>(gum_invocation_context_get_nth_argument(ctx,1)));
 auto caller=reinterpret_cast<uintptr_t>(gum_invocation_context_get_return_address(ctx));
 if(caller!=r->image+boardBannerQuests&&caller!=r->image+boardPeriodQuests)return;
 r->refreshRankingCatalog();
 call->hidden=call->event&&!r->showExtraQuestEvent(call->event);
}
void boardEventLeave(GumInvocationContext *ctx,gpointer data){
 auto call=static_cast<const BoardQuestCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(BoardQuestCall)));
 static std::vector<void *> empty;
 if(call->hidden)gum_invocation_context_replace_return_value(ctx,&empty);
 else if(call->event)try{
  static_cast<Runtime *>(data)->projectRankingStories(call->event,gum_invocation_context_get_return_value(ctx));
 }catch(...){}
}
void start(GumInvocationContext *ctx,gpointer data){auto r=static_cast<Runtime *>(data);if(!r->valid()||gum_invocation_context_get_nth_argument(ctx,0)!=r->api())return;
 @try{try{auto body=gum_invocation_context_get_nth_argument(ctx,1);if(!body)return;
  auto map=saomd::nativeJSONDictionary(*static_cast<const saomd::NativeValueMap *>(body));
  auto q=map[@"quest_key"],d=map[@"level"];
  if(![q isKindOfClass:NSNumber.class]||![d isKindOfClass:NSNumber.class]||!saomd::questRewardMaster([q unsignedIntValue],[d unsignedIntValue]))return;
  r->nativeDrops=nil;
  r->presentedScore=nullptr;
  if(sao_pvp_is_battle_test_quest([q unsignedIntValue]))return;
  r->recoverInterruptedRankingSave();
  auto context=[sao_gameplay_quest_context([q unsignedIntValue]) mutableCopy];
  const bool guildRanking=isGuildRankingBattle([q unsignedIntValue],[d unsignedCharValue]);
  uint32_t quest=0;uint8_t difficulty=0;
  auto party=r->coopPartyForBattle(r->gameplayState(),quest,difficulty);
  if(party&&[q isEqual:@(quest)]&&[d isEqual:@(difficulty)]){
   context[@"coop_party"]=@(party);
   if(auto session=sao_guild_coop_session(party)){
    context[@"guild_coop_session"]=session;
    if(saomd::guildCastleEventForQuest(quest))context[@"guild_castle_session"]=session;
    if(guildRanking)context[@"guild_ranking_session"]=session;
   }
  }
  if(saomd::guildCastleEventForQuest([q unsignedIntValue])&&!context[@"guild_castle_session"])return;
  if(guildRanking&&!context[@"guild_ranking_session"])return;
  auto selection=[r->journal beginQuest:q difficulty:d gameplayContext:context error:nil];if(!selection){++r->failures;return;}++r->starts;
  r->nativeDrops=[NSMutableArray array];
  [r->client startQuestRank:selection completion:^(NSDictionary *,NSError *error){if(error)++r->failures;}];
 }catch(...){++r->failures;}}@catch(NSException *){++r->failures;}
}
void dropEnter(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto id=static_cast<uint32_t *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(uint32_t)));
 *id=0;
 if(!NSThread.isMainThread||reinterpret_cast<uintptr_t>(gum_invocation_context_get_return_address(ctx))!=r->image+dropFactoryCaller)return;
 if(!r->nativeDrops){
  uint32_t quest=0;uint8_t difficulty=0;
  if(!r->valid()||!r->coopPartyForBattle(r->gameplayState(),quest,difficulty))return;
  r->nativeDrops=[NSMutableArray array];
 }
 auto arg=reinterpret_cast<uintptr_t>(gum_invocation_context_get_nth_argument(ctx,1));
 if(arg>0&&arg<=INT32_MAX)*id=static_cast<uint32_t>(arg);
}
void dropLeave(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto id=*static_cast<uint32_t *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(uint32_t)));
 if(!id||!r->nativeDrops||!r->valid())return;
 auto object=gum_invocation_context_get_return_value(ctx);
 if(!object||saomd::scoutRead<uintptr_t>(object,0)!=r->image+dropVtable)return;
 if(r->nativeDrops.count<512)[r->nativeDrops addObject:@(id)];
 ++r->dropSpawns;
}
void fetch(void *driver,const std::string &prefix,const std::string &key,uint64_t uid,const saomd::NativeValueMap &body,Reply originalReply){
 auto ctx=gum_interceptor_get_current_invocation();auto r=static_cast<Runtime *>(gum_invocation_context_get_replacement_data(ctx));
 if(!r)return;
 if(prefix=="quest/result"&&sao_pvp_is_battle_result_context(r->image)){
  // The offline quest builder expects a drop list that this arena lacks.
  // Send the dedicated PvP result through the original GameApi callback.
  auto api=r->api();
  auto callable=saomd::scoutRead<const void *>(&originalReply,24);
  if(api&&callable&&saomd::scoutRead<std::uintptr_t>(callable,0)==r->image+0x11b8108&&
     saomd::scoutRead<const void *>(callable,8)==api&&saomd::scoutRead<std::uint64_t>(api,0x80)==uid&&
     saomd::scoutRead<void *>(api,0x10)==driver){
   if(sao_pvp_fetch_result(api,originalReply))return;
   ++r->pvpResultsUnavailable;
   originalReply(nullptr,false,"Bullet of Bullets results are unavailable.");
   return;
  }
 }
 if(!r->valid()||!driver||saomd::scoutRead<void *>(r->api(),0x10)!=driver||saomd::scoutRead<uint64_t>(r->api(),0x80)!=uid){r->original(driver,prefix,key,uid,body,std::move(originalReply));return;}
 std::shared_ptr<saomd::NativeCallback> retained;
 try{retained=std::make_shared<saomd::NativeCallback>(&originalReply,reinterpret_cast<void *>(r->image+0x11b8108));}catch(...){r->original(driver,prefix,key,uid,body,std::move(originalReply));return;}
 auto api=r->api();auto user=saomd::scoutRead<const void *>(api,0x60);
 NSDictionary *rankingRule=prefix=="quest/result"?r->selectedRankingRule(r->gameplayState()):nil;
 bool pilot=prefix=="quest/result"&&r->pilotSelection(r->gameplayState())&&(!rankingRule||r->pilotOpen());
 NSString *rankingRun=pilot||rankingRule?[r->journal current:nil][@"start"][@"run_id"]:nil;
 Reply adapted=[r,retained,api,user,uid,rankingRule,rankingRun,pilot](void *result,bool ok,const std::string &message){
  if(!r->valid()||r->api()!=api||saomd::scoutRead<uint64_t>(api,0x80)!=uid||saomd::scoutRead<const void *>(api,0x60)!=user)return;
  if(!ok||!result||saomd::scoutRead<uintptr_t>(result,0)!=r->image+0x112b5a0){retained->invoke<void *,bool,const std::string &>(result,ok,message);return;}
  ++r->results;auto q=@(saomd::scoutRead<uint32_t>(result,0x68)),d=@(saomd::scoutRead<uint8_t>(result,0x6c)),elapsed=@(saomd::scoutRead<float>(result,0x70));
  if(sao_pvp_is_battle_test_quest(q.unsignedIntValue)){retained->invoke<void *,bool,const std::string &>(result,ok,message);return;}
  auto drops=sao_native_quest_result_drops(result,r->image);
  // Original result parser stores the event at +0x1b8 and drop_event_point at +0x290.
  auto event=saomd::scoutRead<uint32_t>(result,0x1b8),points=saomd::scoutRead<uint32_t>(result,0x290);
  const bool guildRanking=isGuildRankingBattle(q.unsignedIntValue,d.unsignedCharValue);
  if(guildRanking){
   const auto expected=saomd::conditionFreeCoopEvent(q.unsignedIntValue);
   auto lease=[r->journal current:nil][@"gameplay_context"][@"guild_ranking_session"];
   // The offline result can omit its event, but the same active score rule
   // and the recorded co-op lease must still match this native battle.
   event=(!event||event==expected)&&[rankingRule[@"event_id"]isEqual:@(expected)]&&
     [rankingRule[@"quest_id"]isEqual:q]&&[rankingRule[@"quest_difficulty"]isEqual:d]&&
     [lease isKindOfClass:NSString.class]?expected:0;
   points=0;
  }
  bool ranked=rankingRun&&(pilot?event==pilotRankingEvent:
   [rankingRule[@"event_id"]isEqual:@(event)]&&[rankingRule[@"quest_id"]isEqual:q]&&
   [rankingRule[@"quest_difficulty"]isEqual:d]);
  NSDictionary *row=[r->journal completeQuest:q difficulty:d elapsed:elapsed nativeDrops:drops eventID:event eventPoints:points error:nil];
  if(!row&&ranked)row=pilot?r->observePilotResult(result,rankingRun,drops):
   r->observeRankingResult(result,rankingRule,rankingRun,drops,points);
  if(row&&[row[@"save"][@"native_drops"]count])++r->nativeDropResults;
  if(!row||r->busy){auto view=r->fallback();if(view&&SAOProjectQuestRankResult(result,r->image,view,view))++r->projections;retained->invoke<void *,bool,const std::string &>(result,ok,message);return;}
  r->busy=true;auto heldMessage=std::make_shared<std::string>(message);
  r->settle(row,^(NSDictionary *reply,NSError *error){
   if(!r->valid()||r->api()!=api||saomd::scoutRead<const void *>(api,0x60)!=user){r->busy=false;return;}
   auto receipt=error?nil:reply[@"receipt"];auto view=r->fallback();
   if(SAOProjectQuestRankResult(result,r->image,receipt?receipt[@"before"]:view,receipt?receipt[@"after"]:view))++r->projections;
   if(!error&&reply[@"gameplay"])sao_project_gameplay_result(result,r->image,reply[@"gameplay"]);
   if(!error)sao_gameplay_prepare_treasure(row,reply[@"gameplay"]);
   if(!error&&q.unsignedIntValue>=4801001&&q.unsignedIntValue<=4801040)
    r->projectShadowyCastleResult(result,reply[@"floor_status"]);
   if(!error&&saomd::guildCastleEventForQuest(q.unsignedIntValue)){
    const auto castle=saomd::guildCastleEventForQuest(q.unsignedIntValue);
    const auto prior=[r->guildCastles[@(castle)][@"dungeon_max_floor"]unsignedIntValue];
    [r->client requestSocialAction:@"guild-castle-status" input:@{@"build":@61045}
      completion:^(NSDictionary *state,NSError *statusError){
       r->busy=false;
       if(!r->valid()||r->api()!=api||saomd::scoutRead<const void *>(api,0x60)!=user)return;
       if(!statusError&&sao_apply_guild_castle_statuses(state[@"castle_statuses"]))
        r->showGuildCastleRewards(result,castle,prior);
       retained->invoke<void *,bool,const std::string &>(result,ok,*heldMessage);
      }];
    return;
   }
   if(!error&&guildRanking&&ranked&&row[@"ranking"]){
    r->busy=false;
    r->rankingResultPhase=@"guild-score-queued";
    r->submitRanking(row,^(NSDictionary *saved,NSError *failure){
     if(!r->valid())return;
     r->rankingResultPhase=!failure&&[saved[@"result"]isKindOfClass:NSDictionary.class]?
      @"guild-score-saved":@"guild-score-unavailable";
     sao_record_bridge_diagnostics();
    });
    retained->invoke<void *,bool,const std::string &>(result,ok,*heldMessage);
    return;
   }
   if(!error&&ranked&&(pilot||row[@"ranking"])){
    r->rankingResultPhase=@"rewards-acknowledged";sao_record_bridge_diagnostics();
    auto characters=reply[@"gameplay"][@"awards"][@"characters"];
    r->submitRanking(row,^(NSDictionary *,NSError *){
     [r->client readRankingEvent:event run:rankingRun completion:^(NSDictionary *ranking,NSError *rankingError){
      r->busy=false;
      if(!r->valid()||r->api()!=api||saomd::scoutRead<const void *>(api,0x60)!=user)return;
      bool projected=!rankingError&&projectRankingResult(r,result,event,ranking,rankingRun,uid,characters);
      if(projected)++r->rankingResultProjections;else ++r->rankingFailures;
      r->rankingResultPhase=projected?@"passing-ranking-result-to-game":@"passing-ordinary-result-to-game";
      sao_record_bridge_diagnostics();
      retained->invoke<void *,bool,const std::string &>(result,ok,*heldMessage);
      if([r->rankingResultPhase hasPrefix:@"passing-"])r->rankingResultPhase=@"game-result-callback-returned";
      sao_record_bridge_diagnostics();
     }];
    });
    return;
   }
   if(!error&&event){
    const auto [first,last]=saomd::rankingStoryMilestones(event);
    if(first!=last){
     r->nextRankingCatalogRead=0;
     r->refreshRankingCatalog();
    }
   }
   r->busy=false;
   auto failure=extraQuestDenied(error)?std::string(error.localizedDescription.UTF8String):
    std::string("Reward delivery is pending. Please reconnect and reopen the game.");
   retained->invoke<void *,bool,const std::string &>(result,error?false:ok,error?failure:*heldMessage);
  });
 };
 r->original(driver,prefix,key,uid,body,std::move(adapted));
}
}
extern "C" void sao_observe_quest_rank_save(NSDictionary *value){
 auto r=installed;if(!r||!r->valid())return;
 r->observeSave(value,false);
}
extern "C" BOOL sao_apply_guild_castle_statuses(NSArray *statuses){
 auto r=installed;if(!r||!r->valid())return NO;
 @try{try{return r->updateGuildCastles(statuses);}catch(...){return NO;}}@catch(NSException *){return NO;}
}
extern "C" BOOL sao_open_guild_ranking_page(uint32_t event){
 auto r=installed;
 return r&&r->openGuildRanking(event);
}
extern "C" NSArray<NSNumber *> *sao_guild_castle_locked_characters(uint32_t event){
 auto r=installed;
 if(!r||!r->valid()||!saomd::guildCastleEvent(event))return nil;
 return r->guildCastles[@(event)][@"dungeon_party_member"];
}
extern "C" void sao_project_guild_castle_selection(){
 auto r=installed;
 if(r&&r->valid())try{r->projectGuildCastleCharacters();}catch(...){}
}
std::vector<std::pair<uint32_t,uint32_t>> sao_verified_event_story_unlocks(){
 auto r=installed;
 if(!r||!r->valid())return {};
 std::vector<std::pair<uint32_t,uint32_t>> unlocked;
 for(const auto &milestone:saomd::RankingStoryMilestones){
  auto points=r->storyPoints.find(milestone.event);
  if(points!=r->storyPoints.end()&&points->second>=milestone.ep)
   unlocked.emplace_back(milestone.event,milestone.quest);
 }
 return unlocked;
}
extern "C" BOOL sao_guild_castle_gear_locked(uint32_t character,uint32_t equipment){
 auto r=installed;if(!r||!r->valid())return NO;
 for(NSDictionary *status in r->guildCastles.allValues)
  for(NSDictionary *row in status[@"locked_loadout"]){
   if(character&&[row[@"character_id"]isEqual:@(character)])return YES;
   if(equipment&&[row[@"equipment"]containsObject:@(equipment)])return YES;
  }
 return NO;
}
extern "C" void *sao_install_quest_rank_runtime(void *gum,uintptr_t image,SAOBackendClient *client,BOOL(^current)(void)){
 if(installed)return installed;if(!gum||!image||!client||!current||!NSThread.isMainThread||!current())return nullptr;
 auto r=new Runtime;r->gum=static_cast<GumInterceptor *>(gum);r->image=image;r->client=client;r->current=[current copy];r->owner=[client existingPublicOwner:nil];
 auto directory=[[[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask]firstObject]URLByAppendingPathComponent:@"SAOMDOnline/quest-rank-v1"];
 r->journal=[[SAOQuestRankJournal alloc]initWithURL:[directory URLByAppendingPathComponent:[r->owner[@"player_id"]stringByAppendingString:@".json"]] owner:r->owner[@"player_id"]];
 GumReplaceOptions options{};options.replacement_data=r;gpointer trampoline=nullptr;
 gum_interceptor_begin_transaction(r->gum);auto status=gum_interceptor_replace(r->gum,reinterpret_cast<void *>(image+0x1d5630),reinterpret_cast<void *>(fetch),&trampoline,&options);
 r->original=reinterpret_cast<Fetch>(trampoline);r->start=gum_make_call_listener(start,nullptr,r,nullptr);
 r->drop=gum_make_call_listener(dropEnter,dropLeave,r,nullptr);
 bool ok=status==GUM_REPLACE_OK&&r->original&&r->journal&&r->start&&r->drop&&
  gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+0x3ff2b8),r->start,nullptr)==GUM_ATTACH_OK&&
  gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+dropFactory),r->drop,nullptr)==GUM_ATTACH_OK;
 if(!ok){if(r->start)gum_interceptor_detach(r->gum,r->start);if(r->drop)gum_interceptor_detach(r->gum,r->drop);if(status==GUM_REPLACE_OK)gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+0x1d5630));}
 gum_interceptor_end_transaction(r->gum);if(!ok){if(r->start)g_object_unref(r->start);if(r->drop)g_object_unref(r->drop);delete r;return nullptr;}
 r->featuredEvent=gum_make_call_listener(eventSortEnter,eventSortLeave,r,nullptr);
 if(r->featuredEvent&&gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+extraListSort),r->featuredEvent,nullptr)!=GUM_ATTACH_OK){
  g_object_unref(r->featuredEvent);r->featuredEvent=nullptr;
 }
 r->boardEvents=gum_make_call_listener(boardEventEnter,boardEventLeave,r,nullptr);
 if(r->boardEvents&&gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+eventQuests),r->boardEvents,nullptr)!=GUM_ATTACH_OK){
  g_object_unref(r->boardEvents);r->boardEvents=nullptr;
 }
 r->rankingSave=gum_make_call_listener(observeRankingMultiSave,nullptr,r,nullptr);
 if(r->rankingSave&&gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+multiSave),r->rankingSave,nullptr)!=GUM_ATTACH_OK){
  g_object_unref(r->rankingSave);r->rankingSave=nullptr;
 }
 gpointer rankingTrampoline=nullptr;
 auto rankingTarget=reinterpret_cast<void *>(image+rankingFetch);
 if(gum_interceptor_replace(r->gum,rankingTarget,reinterpret_cast<void *>(fetchRankings),&rankingTrampoline,&options)==GUM_REPLACE_OK){
  r->originalRankingFetch=reinterpret_cast<RankingFetch>(rankingTrampoline);
  if(!r->originalRankingFetch)gum_interceptor_revert(r->gum,rankingTarget);
 }
 gpointer rewardTrampoline=nullptr;
 auto rewardTarget=reinterpret_cast<void *>(image+rankingRewards);
 if(gum_interceptor_replace(r->gum,rewardTarget,reinterpret_cast<void *>(readRankingRewards),&rewardTrampoline,&options)==GUM_REPLACE_OK){
  r->originalRankingRewards=reinterpret_cast<RankingRewards>(rewardTrampoline);
  if(!r->originalRankingRewards)gum_interceptor_revert(r->gum,rewardTarget);
 }
 gpointer pointsTrampoline=nullptr;
 auto pointsTarget=reinterpret_cast<void *>(image+eventPointRewards);
 if(gum_interceptor_replace(r->gum,pointsTarget,reinterpret_cast<void *>(readEventPoints),&pointsTrampoline,&options)==GUM_REPLACE_OK){
  r->originalEventPointRewards=reinterpret_cast<ReadEventPoints>(pointsTrampoline);
  if(!r->originalEventPointRewards)gum_interceptor_revert(r->gum,pointsTarget);
 }
 r->rankingPanel=gum_make_call_listener(refreshRankingPanel,nullptr,r,nullptr);
 if(r->rankingPanel&&gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+rankingLoaded),r->rankingPanel,nullptr)!=GUM_ATTACH_OK){
  g_object_unref(r->rankingPanel);r->rankingPanel=nullptr;
 }
 gpointer scoreTrampoline=nullptr;
 auto scoreTarget=reinterpret_cast<void *>(image+showScoreAnimation);
 if(gum_interceptor_replace(r->gum,scoreTarget,reinterpret_cast<void *>(showResultScore),&scoreTrampoline,&options)==GUM_REPLACE_OK){
  r->originalShowScore=reinterpret_cast<ShowScore>(scoreTrampoline);
  r->scoreWidgetMode=gum_make_call_listener(selectResultScoreMode,nullptr,r,nullptr);
  if(!r->originalShowScore||!r->scoreWidgetMode||
     gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+scoreWidgetFactory),r->scoreWidgetMode,nullptr)!=GUM_ATTACH_OK){
   gum_interceptor_revert(r->gum,scoreTarget);
   r->originalShowScore=nullptr;
   if(r->scoreWidgetMode)g_object_unref(r->scoreWidgetMode);
   r->scoreWidgetMode=nullptr;
  }
 }
 r->podiumPalette=gum_make_call_listener(selectPodiumPalette,restorePodiumPalette,r,nullptr);
 if(r->podiumPalette&&gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+rankingPalette),r->podiumPalette,nullptr)!=GUM_ATTACH_OK){
  g_object_unref(r->podiumPalette);r->podiumPalette=nullptr;
 }
 r->podiumTextures=gum_make_call_listener(loadPodiumTexture,nullptr,r,nullptr);
 if(r->podiumTextures){
  gum_interceptor_begin_transaction(r->gum);
  if(gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+rowTexture),r->podiumTextures,nullptr)!=GUM_ATTACH_OK||
     gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+badgeTexture),r->podiumTextures,nullptr)!=GUM_ATTACH_OK){
   gum_interceptor_detach(r->gum,r->podiumTextures);
   g_object_unref(r->podiumTextures);r->podiumTextures=nullptr;
  }
  gum_interceptor_end_transaction(r->gum);
 }
 r->medalTextures=gum_make_call_listener(identifyMedalTexture,bindMedalTexture,r,nullptr);
 if(r->medalTextures&&gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+scoutScale9FileTexture),r->medalTextures,nullptr)!=GUM_ATTACH_OK){
  g_object_unref(r->medalTextures);r->medalTextures=nullptr;
 }
 r->tutorialPosterGate=gum_make_call_listener(enterTutorialPosterGate,leaveTutorialPosterGate,r,nullptr);
 if(r->tutorialPosterGate&&gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+0x608ff8),r->tutorialPosterGate,nullptr)!=GUM_ATTACH_OK){
  g_object_unref(r->tutorialPosterGate);r->tutorialPosterGate=nullptr;
 }
 installed=r;
 // Only recover a Floor Clearing save during startup. A live battle must
 // reach its normal result callback so it can supply the final drop list.
 if(r->valid())[r->journal recoverInterruptedShadowyCastleClear:nil];
 r->timer=[NSTimer scheduledTimerWithTimeInterval:15 repeats:YES block:^(NSTimer *){r->recover();}];
 dispatch_async(dispatch_get_main_queue(),^{if(r->valid())r->recoverInterruptedRankingSave();r->recover();});
 return r;
}
extern "C" NSDictionary *sao_quest_rank_runtime_status(void *runtime){auto r=static_cast<Runtime *>(runtime);if(!r||r!=installed)return @{@"active":@NO};
 return @{@"active":@YES,@"quest_board_schedule_hook":@(r->boardEvents!=nullptr),@"native_starts":@(r->starts),@"result_callbacks":@(r->results),@"pvp_results_unavailable":@(r->pvpResultsUnavailable),@"ranking_attempts":@(r->rankingAttempts),@"featured_event_active":@(r->pilotOpen()),@"featured_event_promotions":@(r->featuredEventPromotions),@"ranking_saved":@(r->rankingSaved),@"ranking_multi_save_hook":@(r->rankingSave!=nullptr),@"ranking_board_hook":@(r->originalRankingFetch!=nullptr),@"ranking_board_opens":@(r->rankingBoardOpens),@"podium_palette_hook":@(r->podiumPalette!=nullptr),@"podium_palette_rows":@(r->podiumPaletteRows),@"podium_texture_hook":@(r->podiumTextures!=nullptr),@"tutorial_poster_gate":@(r->tutorialPosterGate!=nullptr),@"tutorial_poster_bindings":@(r->tutorialPosterBindings),@"tutorial_poster_failures":@(r->tutorialPosterFailures),@"medal_poster_hook":@(r->medalTextures!=nullptr),@"medal_poster_bindings":@(r->medalPosterBindings),@"medal_poster_failures":@(r->medalPosterFailures),@"podium_reward_palette_rows":@(r->podiumRewardPalettes),@"podium_reward_backgrounds_bound":@(r->podiumRewardBackgrounds),@"podium_reward_standard_backgrounds_bound":@(r->podiumRewardStandardBackgrounds),@"podium_reward_badges_bound":@(r->podiumRewardBadges),@"podium_backgrounds_bound":@(r->podiumBackgrounds),@"podium_badges_bound":@(r->podiumBadges),@"podium_artwork_missing":@(r->podiumArtworkMissing),@"podium_decode_failures":@(r->podiumDecodeFailures),@"podium_sprite_failures":@(r->podiumSpriteFailures),@"podium_binding_failures":@(r->podiumBindingFailures),@"static_score_hook":@(r->scoreWidgetMode!=nullptr),@"static_score_widgets":@(r->staticScoreWidgets),@"static_score_shows":@(r->staticScoreShows),@"ranking_save_observed":@(r->rankingSaveObserved),@"ranking_save_rejected":@(r->rankingSaveRejected),@"ranking_save_fallback":@(r->rankingFallback),@"ranking_result_witnesses":@(r->rankingResultWitnesses),@"ranking_result_accepted":@(r->rankingResultAccepted),@"ranking_result_projections":@(r->rankingResultProjections),@"ranking_rewards_hook":@(r->originalRankingRewards!=nullptr),@"event_point_rewards_hook":@(r->originalEventPointRewards!=nullptr),@"ranking_result_trace":r->rankingResultTrace?:@{},@"ranking_result_phase":r->rankingResultPhase?:@"",@"ranking_failures":@(r->rankingFailures),@"saved_receipts":@(r->awards),@"receipt_replays":@(r->replays),@"rank_result_projections":@(r->projections),@"native_drop_spawns":@(r->dropSpawns),@"native_drop_results":@(r->nativeDropResults),@"failures":@(r->failures),@"pending_http":@(r->busy),@"current":r->rank?:@{}};
}
