#include "QuestRankRuntime.h"
#include "QuestProgressRuntime.h"
#include "PvpRuntime.h"
#include "PublicNoticePage.h"
#include "QuestRankData.hpp"
#include "GameplayRuntime.h"
#include "NativeJSON.hpp"
#include "NativeCallback.hpp"
#include "NativeUserInfo.hpp"
#include "QuestRewardCatalog.hpp"
#import "../backend/SAOQuestRankJournal.h"
#include "frida-gum.h"
#include <algorithm>
#include <functional>
#include <memory>
namespace {
using Reply=std::function<void(void *,bool,const std::string &)>;
using Fetch=void(*)(void *,const std::string &,const std::string &,uint64_t,const saomd::NativeValueMap &,Reply);
using RankingTouch=void(*)(void *,void *,unsigned);
constexpr std::uint32_t pilotRankingEvent=402702,pilotQuest=4027011,pilotStage=402701101;
constexpr uintptr_t rankingTouch=0x2ea36c, multiSave=0x40e5a4;
constexpr uintptr_t extraListSort=0x30d994, extraListSortCaller=0x30ac18, eventListRowVtable=0x112b738;
struct ExtraListRow {const void *event;std::uint32_t sortKeys[4];};
static_assert(sizeof(ExtraListRow)==24);
struct ExtraListSort {ExtraListRow *begin;ExtraListRow *end;};
constexpr uintptr_t dropFactory=0x3a92a8,dropFactoryCaller=0x3a9a0c,dropVtable=0x11b0a68;
struct Runtime {
 uintptr_t image;GumInterceptor *gum;SAOBackendClient *__strong client;NSDictionary *__strong owner,*__strong rank;
 SAOQuestRankJournal *__strong journal;BOOL(^__strong current)(void);Fetch original=nullptr;GumInvocationListener *start=nullptr;
 RankingTouch originalRankingTouch=nullptr;
 GumInvocationListener *rankingSave=nullptr;
 unsigned rankingSaveObserved=0,rankingSaveRejected=0,rankingFallback=0,rankingBoardOpens=0;
 GumInvocationListener *drop=nullptr,*featuredEvent=nullptr;NSMutableArray<NSNumber *> *__strong nativeDrops=nil;
 unsigned dropSpawns=0,nativeDropResults=0,pvpResultsUnavailable=0,rankingAttempts=0,rankingSaved=0,rankingFailures=0;
 NSTimeInterval pilotUntil=0,nextPilotRead=0;unsigned featuredEventPromotions=0;
 NSTimer *__strong timer;bool busy=false,rankingBusy=false;unsigned starts=0,results=0,awards=0,replays=0,failures=0,projections=0;
 void *api(){return reinterpret_cast<void *(*)()>(image+0x3fbe0c)();}
 bool valid(){return NSThread.isMainThread&&current()&&[[client existingPublicOwner:nil]isEqual:owner];}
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
   if(error||!valid()){done(nil,error?:[NSError errorWithDomain:@"org.saomd.rank-context" code:1 userInfo:nil]);return;}
   [client completeQuestRank:row[@"completion"] completion:^(NSDictionary *reply,NSError *failure){
    if(!failure&&!accept(reply))failure=[NSError errorWithDomain:@"org.saomd.rank-checkpoint" code:1 userInfo:nil];
    if(failure){++failures;done(reply,failure);return;}
    sao_settle_gameplay_quest(row,^(NSDictionary *gameplay,NSError *deliveryError){
     if(!deliveryError)sao_record_extra_quest_clear(reply,gameplay);
     finishSettlement(row,reply,gameplay,deliveryError,done);
     if(!deliveryError&&row[@"ranking"])flushRanking();
    });
   }];
  }];
 }
 void flushRanking(){
  if(rankingBusy||!valid())return;
  auto row=[journal pendingRanking:nil].firstObject;if(!row)return;
  rankingBusy=true;++rankingAttempts;auto run=row[@"start"][@"run_id"];
  [client saveRankingResult:run evidence:row[@"ranking"] completion:^(NSDictionary *reply,NSError *error){
   rankingBusy=false;if(!valid())return;
   if(error||![journal deliveredRanking:run error:nil]){++rankingFailures;return;}
   if([reply[@"result"]isKindOfClass:NSDictionary.class])++rankingSaved;
  }];
 }
 std::uint32_t selectedEvent(){
  auto state=reinterpret_cast<const unsigned char *(*)()>(image+0x10b3c)();
  return state?reinterpret_cast<std::uint32_t(*)(const void *)>(image+0x900c)(state+0x88):0;
 }
 void observeSave(NSDictionary *value,bool multi){
  if(!valid())return;
  NSArray *drops=nativeDrops.count?[nativeDrops copy]:nil;
  if(selectedEvent()!=pilotRankingEvent){
   if(!multi&&[journal observeSave:value nativeDrops:drops error:nil])nativeDrops=nil;
   return;
  }
  auto row=[journal current:nil];
  auto selection=row[@"start"];
  if(![selection[@"quest_id"]isEqual:@(pilotQuest)]||![selection[@"difficulty"]isEqual:@1]||row[@"completion"])return;
  ++rankingSaveObserved;
  if(![value[@"quest_key"]isEqual:@(pilotQuest)]||![value[@"quest_level"]isEqual:@1]){
   ++rankingSaveRejected;return;
  }
  // The native save can omit the stage ID for this single-stage event.
  auto stage=value[@"last_stage_id"];
  if(stage&&![stage isEqual:@0]&&![stage isEqual:@(pilotStage)]){++rankingSaveRejected;return;}
  auto witness=[value mutableCopy];
  witness[@"last_stage_id"]=@(pilotStage);
  if([value[@"quest_clear"]isEqual:@1])witness[@"ranking_native_clear"]=@YES;
  if(![journal observeSave:witness nativeDrops:drops error:nil]){++rankingSaveRejected;return;}
  nativeDrops=nil;
  if(![value[@"quest_clear"]isEqual:@1])return;
  NSString *run=selection[@"run_id"];
  // Let the original result deliver the final drop list first. Some ranking
  // exits display results through the multiplayer route and skip that callback.
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW,2*NSEC_PER_SEC),dispatch_get_main_queue(),^{
   if(valid()&&completeObservedClear(run))recover();
  });
 }
 bool completeObservedClear(NSString *run){
  if(![journal completeObservedClear:run error:nil])return false;
  ++rankingFallback;return true;
 }
 void recoverInterruptedRankingSave(){
  auto row=[journal current:nil];completeObservedClear(row[@"start"][@"run_id"]);
 }
 bool pilotOpen(){return pilotUntil>NSProcessInfo.processInfo.systemUptime;}
 void refreshPilot(){
  auto now=NSProcessInfo.processInfo.systemUptime;
  if(!featuredEvent||!valid()||now<nextPilotRead)return;
  nextPilotRead=now+60;
  [client readRankingEvent:pilotRankingEvent completion:^(NSDictionary *reply,NSError *error){
   if(!valid()||error)return;
   auto season=reply[@"season"];
   pilotUntil=0;
   if(![reply[@"ep_source"]isEqual:@"pilot-50-per-clear"]||![season isKindOfClass:NSDictionary.class]||
      ![season[@"open"]isEqual:@YES]||![season[@"seconds_left"]isKindOfClass:NSNumber.class])return;
   auto seconds=[season[@"seconds_left"]integerValue];
   if(seconds>0&&seconds<=259200)pilotUntil=NSProcessInfo.processInfo.systemUptime+seconds;
  }];
 }
 void recover(){
  refreshPilot();
  flushRanking();
  if(busy||!valid())return;busy=true;
  NSError *error=nil;auto pending=[journal pending:&error];
  if(error||!pending){busy=false;++failures;return;}
  if(pending.count){settle(pending.firstObject,^(NSDictionary *,NSError *){busy=false;});return;}
  [client readPath:@"/saomd-rank/profile" completion:^(NSDictionary *reply,NSError *failure){busy=false;if(failure||!accept(reply))++failures;}];
 }
 NSDictionary *fallback(){
  if(rank)return rank;
  try{auto info=saomd::readNativeUserInfo(api(),reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
   return @{@"rank":@(info.rank),@"rank_exp":@(info.rankPoint),@"exp_into_rank":@(std::max(0,info.rankPoint-info.levelRankPoint)),@"necessary_rank_point":@(std::max(0,info.necessaryRankPoint-info.levelRankPoint))};
  }catch(...){return nil;}
 }
};
Runtime *installed=nullptr;
void openRanking(void *panel,void *sender,unsigned touch){
 auto ctx=gum_interceptor_get_current_invocation();
 auto r=static_cast<Runtime *>(gum_invocation_context_get_replacement_data(ctx));
 if(touch==2&&panel&&r->valid()&&r->selectedEvent()==pilotRankingEvent&&
    !saomd::scoutRead<std::uint8_t>(panel,0x2e8)){
  auto vtable=saomd::scoutRead<const unsigned char *>(panel,0);
  auto enabled=saomd::scoutRead<bool(*)(void *)>(vtable,0x168);
  if(enabled(panel)&&sao_present_event_ranking(pilotRankingEvent,r->client)){++r->rankingBoardOpens;return;}
 }
 r->originalRankingTouch(panel,sender,touch);
}
void observeRankingMultiSave(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 if(!r->valid()||r->selectedEvent()!=pilotRankingEvent||
    reinterpret_cast<uintptr_t>(gum_invocation_context_get_return_address(ctx))!=r->image+0x19d1c||
    gum_invocation_context_get_nth_argument(ctx,0)!=r->api())return;
 auto body=static_cast<const saomd::NativeValueMap *>(gum_invocation_context_get_nth_argument(ctx,1));
 if(!body)return;
 @try{try{r->observeSave(saomd::nativeJSONDictionary(*body),true);}catch(...){++r->rankingSaveRejected;}}
 @catch(NSException *){++r->rankingSaveRejected;}
}
// Only the Extra Quest list's sort call carries these 24-byte original rows.
void eventSortEnter(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto call=static_cast<ExtraListSort *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(ExtraListSort)));
 *call={};
 if(reinterpret_cast<uintptr_t>(gum_invocation_context_get_return_address(ctx))!=r->image+extraListSortCaller||
    !r->pilotOpen()||!r->valid())return;
 auto begin=reinterpret_cast<uintptr_t>(gum_invocation_context_get_nth_argument(ctx,0));
 auto end=reinterpret_cast<uintptr_t>(gum_invocation_context_get_nth_argument(ctx,1));
 if(!begin||begin%alignof(ExtraListRow)||end<=begin||(end-begin)%sizeof(ExtraListRow)||
    (end-begin)/sizeof(ExtraListRow)>1024)return;
 *call={reinterpret_cast<ExtraListRow *>(begin),reinterpret_cast<ExtraListRow *>(end)};
}
void eventSortLeave(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto call=static_cast<ExtraListSort *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(ExtraListSort)));
 if(!call->begin)return;
 auto row=std::find_if(call->begin,call->end,[r](const ExtraListRow &entry){
  return entry.event&&saomd::scoutRead<uintptr_t>(entry.event,0)==r->image+eventListRowVtable&&
   saomd::scoutRead<std::uint32_t>(entry.event,8)==pilotRankingEvent;
 });
 if(row!=call->begin&&row!=call->end){
  std::rotate(call->begin,row,row+1);
  ++r->featuredEventPromotions;
 }
}
void start(GumInvocationContext *ctx,gpointer data){auto r=static_cast<Runtime *>(data);if(!r->valid()||gum_invocation_context_get_nth_argument(ctx,0)!=r->api())return;
 @try{try{auto body=gum_invocation_context_get_nth_argument(ctx,1);if(!body)return;
  auto map=saomd::nativeJSONDictionary(*static_cast<const saomd::NativeValueMap *>(body));
  auto q=map[@"quest_key"],d=map[@"level"];
  if(![q isKindOfClass:NSNumber.class]||![d isKindOfClass:NSNumber.class]||!saomd::questRewardMaster([q unsignedIntValue],[d unsignedIntValue]))return;
  r->nativeDrops=nil;
  if(sao_pvp_is_battle_test_quest([q unsignedIntValue]))return;
  r->recoverInterruptedRankingSave();
  auto selection=[r->journal beginQuest:q difficulty:d gameplayContext:sao_gameplay_quest_context() error:nil];if(!selection){++r->failures;return;}++r->starts;
  r->nativeDrops=[NSMutableArray array];
  [r->client startQuestRank:selection completion:^(NSDictionary *,NSError *error){if(error)++r->failures;}];
 }catch(...){++r->failures;}}@catch(NSException *){++r->failures;}
}
void dropEnter(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto id=static_cast<uint32_t *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(uint32_t)));
 *id=0;
 if(!NSThread.isMainThread||!r->nativeDrops||reinterpret_cast<uintptr_t>(gum_invocation_context_get_return_address(ctx))!=r->image+dropFactoryCaller)return;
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
 Reply adapted=[r,retained,api,user,uid](void *result,bool ok,const std::string &message){
  if(!r->valid()||r->api()!=api||saomd::scoutRead<uint64_t>(api,0x80)!=uid||saomd::scoutRead<const void *>(api,0x60)!=user)return;
  if(!ok||!result||saomd::scoutRead<uintptr_t>(result,0)!=r->image+0x112b5a0){retained->invoke<void *,bool,const std::string &>(result,ok,message);return;}
  ++r->results;auto q=@(saomd::scoutRead<uint32_t>(result,0x68)),d=@(saomd::scoutRead<uint8_t>(result,0x6c)),elapsed=@(saomd::scoutRead<float>(result,0x70));
  if(sao_pvp_is_battle_test_quest(q.unsignedIntValue)){retained->invoke<void *,bool,const std::string &>(result,ok,message);return;}
  auto drops=sao_native_quest_result_drops(result,r->image);
  // Original result parser stores the event at +0x1b8 and drop_event_point at +0x290.
  auto event=saomd::scoutRead<uint32_t>(result,0x1b8),points=saomd::scoutRead<uint32_t>(result,0x290);
  NSDictionary *row=[r->journal completeQuest:q difficulty:d elapsed:elapsed nativeDrops:drops eventID:event eventPoints:points error:nil];
  if(row&&[row[@"save"][@"native_drops"]count])++r->nativeDropResults;
  if(!row||r->busy){auto view=r->fallback();if(view&&SAOProjectQuestRankResult(result,r->image,view,view))++r->projections;retained->invoke<void *,bool,const std::string &>(result,ok,message);return;}
  r->busy=true;auto heldMessage=std::make_shared<std::string>(message);
  r->settle(row,^(NSDictionary *reply,NSError *error){
   r->busy=false;if(!r->valid()||r->api()!=api||saomd::scoutRead<const void *>(api,0x60)!=user)return;
   auto receipt=error?nil:reply[@"receipt"];auto view=r->fallback();
   if(SAOProjectQuestRankResult(result,r->image,receipt?receipt[@"before"]:view,receipt?receipt[@"after"]:view))++r->projections;
   if(!error&&reply[@"gameplay"])sao_project_gameplay_result(result,r->image,reply[@"gameplay"]);
   retained->invoke<void *,bool,const std::string &>(result,error?false:ok,error?std::string("Reward delivery is pending. Please reconnect and reopen the game."):*heldMessage);
  });
 };
 r->original(driver,prefix,key,uid,body,std::move(adapted));
}
}
extern "C" void sao_observe_quest_rank_save(NSDictionary *value){
 auto r=installed;if(!r||!r->valid())return;
 r->observeSave(value,false);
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
 r->rankingSave=gum_make_call_listener(observeRankingMultiSave,nullptr,r,nullptr);
 if(r->rankingSave&&gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+multiSave),r->rankingSave,nullptr)!=GUM_ATTACH_OK){
  g_object_unref(r->rankingSave);r->rankingSave=nullptr;
 }
 gpointer rankingTrampoline=nullptr;
 auto rankingTarget=reinterpret_cast<void *>(image+rankingTouch);
 if(gum_interceptor_replace(r->gum,rankingTarget,reinterpret_cast<void *>(openRanking),&rankingTrampoline,&options)==GUM_REPLACE_OK){
  r->originalRankingTouch=reinterpret_cast<RankingTouch>(rankingTrampoline);
  if(!r->originalRankingTouch)gum_interceptor_revert(r->gum,rankingTarget);
 }
 installed=r;r->timer=[NSTimer scheduledTimerWithTimeInterval:15 repeats:YES block:^(NSTimer *){r->recover();}];dispatch_async(dispatch_get_main_queue(),^{if(r->valid())r->recoverInterruptedRankingSave();r->recover();});return r;
}
extern "C" NSDictionary *sao_quest_rank_runtime_status(void *runtime){auto r=static_cast<Runtime *>(runtime);if(!r||r!=installed)return @{@"active":@NO};
 return @{@"active":@YES,@"native_starts":@(r->starts),@"result_callbacks":@(r->results),@"pvp_results_unavailable":@(r->pvpResultsUnavailable),@"ranking_attempts":@(r->rankingAttempts),@"featured_event_active":@(r->pilotOpen()),@"featured_event_promotions":@(r->featuredEventPromotions),@"ranking_saved":@(r->rankingSaved),@"ranking_multi_save_hook":@(r->rankingSave!=nullptr),@"ranking_board_hook":@(r->originalRankingTouch!=nullptr),@"ranking_board_opens":@(r->rankingBoardOpens),@"ranking_save_observed":@(r->rankingSaveObserved),@"ranking_save_rejected":@(r->rankingSaveRejected),@"ranking_save_fallback":@(r->rankingFallback),@"ranking_failures":@(r->rankingFailures),@"saved_receipts":@(r->awards),@"receipt_replays":@(r->replays),@"rank_result_projections":@(r->projections),@"native_drop_spawns":@(r->dropSpawns),@"native_drop_results":@(r->nativeDropResults),@"failures":@(r->failures),@"pending_http":@(r->busy),@"current":r->rank?:@{}};
}
