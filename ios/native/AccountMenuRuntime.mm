#include "AccountMenuRuntime.h"
#include "OwnedMenuPolicy.hpp"
#include "OwnedFooterUI.hpp"
#include "PublicNoticePage.h"
#include "FreeShopPage.h"
#include "DiamondShopProducts.hpp"
#include "NativeJSON.hpp"
#include "NativeFormationData.hpp"
#include "WalletRefreshEpoch.hpp"
#include "QuestProgressRuntime.h"
#include "QuestRankRuntime.h"
#include "GameplayRuntime.h"
#include "SkillRuntime.h"
#include "StartupRuntime.h"
#include "NativeFormation.hpp"
#include "NativeEquipment.hpp"
#include <algorithm>
#include <iterator>
#include <map>
#include "ScoutListDelivery.hpp"
#include "MissionDelivery.hpp"
#include "GiftDelivery.hpp"
#include "ClaimService.h"
#import "../backend/SAORequestContract.h"
#include "ScoutRoster.hpp"
#include "ScoutDrawService.hpp"
#include "WeaponScoutService.hpp"
#include "TownPromoDelivery.hpp"
#include "TownPromoData.hpp"
#include "TownScoutRoute.hpp"
#include "TownBannerSnapshot.hpp"
extern "C" bool sao_request_original_town_promos(SAOBackendClient *,const void *,std::uintptr_t,void(^)(NSArray *),void(^)(BOOL)) noexcept;
#include "ScoutDrawDelivery.hpp"
#include <memory>
#include "ExternalAssetRuntime.h"
#include "frida-gum.h"
#include <functional>
#include <array>
extern "C" bool sao_request_original_scout_list(SAOBackendClient *,const void *,std::uintptr_t,NSDictionary *,SAOStartupLedger *) noexcept;
extern "C" NSDictionary *sao_scout_list_status();
extern "C" bool sao_request_original_mission_list(SAOBackendClient *,const void *,std::uintptr_t) noexcept;
extern "C" bool sao_request_original_gift_page(SAOBackendClient *,const void *,std::uintptr_t,std::int32_t) noexcept;
namespace {
// Signatures recovered from this iOS image's named RealDriver closures; no
// Android slot index or Android callback layout is used for dispatch.
using ScoutReply=std::function<void(const saomd::LotteryPointers &,bool,const saomd::ScoutLocks &)>;
using DrawReply=std::function<void(saomd::OriginalLotteryResult &,bool,std::int32_t,const std::string &)>;
using Draw=void(*)(void *,const std::string &,const std::string &,std::uint64_t,const saomd::NativeValueMap &,DrawReply);
using MissionReply=std::function<void(saomd::MissionVector *,saomd::MissionVector *,saomd::MissionVector *,void *,bool)>;
using GiftReply=std::function<void(saomd::GiftVector *,std::int32_t,bool,const std::string &,std::int32_t)>;
using OwnedVector=std::vector<void *>;
using PartyReadReply=std::function<void(OwnedVector *,OwnedVector *,bool,const std::string &)>;
using PartyRead=void(*)(void *,const std::string &,const std::string &,std::uint64_t,PartyReadReply,bool);
using CombinedReply=std::function<void(OwnedVector *,OwnedVector *,bool,bool,const std::string &)>;
using CombinedRead=void(*)(void *,CombinedReply,bool);
using SceneAvailable=bool(*)(std::uint32_t);
using PartyReply=std::function<void(bool,std::int32_t)>;
using PartySelect=void(*)(void *,const std::string &,const std::string &,std::uint64_t,const saomd::NativeValueMap &,PartyReply,bool);
using Release=bool(*)(std::uint32_t);
using ClaimReply=std::function<void(void *,bool,std::int32_t)>;
template<class Reply>using Read=void(*)(void *,const std::string &,const std::string &,std::uint64_t,Reply);
using GiftRead=void(*)(void *,const std::string &,const std::string &,std::uint64_t,bool,GiftReply);
using Claim=void(*)(void *,const std::string &,const std::string &,std::uint64_t,const saomd::NativeValueMap &,ClaimReply);
using ExchangeList=std::vector<void *>;
using ExchangeListReply=std::function<void(const ExchangeList *,bool)>;
using ExchangeReply=std::function<void(const saomd::NativeValueMap &,bool,std::int32_t)>;
using ExchangeRead=void(*)(void *,const std::string &,const std::string &,std::uint64_t,ExchangeListReply,bool);
using ExchangeWrite=void(*)(void *,const std::string &,const std::string &,std::uint64_t,const saomd::NativeValueMap &,ExchangeReply,bool);
struct ExchangeListParser {
 void *unusedVTable=nullptr;
 ExchangeListReply completion;
 bool connecting=false;
};
static_assert(offsetof(ExchangeListParser,connecting)==0x28);
struct Runtime;
struct FooterTag {Runtime *runtime;bool init;};
struct FooterCall {void *object;};
struct BannerCall {void *object;unsigned layout;saomd::BannerPointers *snapshot;};
struct BannerLookupCall {std::uint32_t id;bool eligible;};
struct Runtime {
 GumInterceptor *gum;std::uintptr_t image;SAOBackendClient *__strong client;SAOStartupLedger *__strong tutorialLedger;BOOL(^__strong current)(void);
 using EventNotice=void(*)(const void *,const char *);
 using BoBRewards=void(*)(void *,void *,unsigned);
 EventNotice originalEventNotice=nullptr;
 BoBRewards originalBoBRewards=nullptr;
 unsigned eventNoticeOpens=0,bobRewardOpens=0;
 void (*notice)(void *)=nullptr;unsigned noticeOpens=0,noticeFailures=0,footerTouchEnds=0;std::map<int,unsigned> footerTouchTags;
 ExchangeRead originalExchangeList=nullptr;
 ExchangeWrite originalExchangeWrite=nullptr;
 unsigned exchangeLists=0,exchangeWrites=0,exchangeFailures=0;
 Read<ScoutReply> scout=nullptr;Read<MissionReply> mission=nullptr;GiftRead gift=nullptr;
 Read<saomd::BannerReply> originalPromos=nullptr;bool promoPending=false;CFAbsoluteTime promoReadAt=0;unsigned promoReads=0,promoFailures=0;
 void refreshTownPromos(){
  if(!NSThread.isMainThread||!current()||promoPending)return;
  auto now=CFAbsoluteTimeGetCurrent();if(promoReadAt&&now-promoReadAt<15)return;promoReadAt=now;
  auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();if(api)reinterpret_cast<void(*)(void *)>(image+0x412580)(api);
 }
 Draw originalDraw=nullptr;SAOScoutNativeJournal *__strong scoutJournal;
 bool drawBusy=false;unsigned drawRequests=0,drawDeliveries=0,drawFailures=0;NSString *__strong drawPhase=@"idle";
 std::array<Claim,3> claims{};PartySelect party=nullptr;Release release=nullptr;
 PartyRead partyRead=nullptr;PartySelect originalPartyEdit=nullptr;CombinedRead combinedRead=nullptr;SceneAvailable sceneAvailable=nullptr;
 std::map<std::uint32_t,std::uint32_t> characterIDs,equipmentIDs;std::map<std::uint32_t,bool> scenes;
 unsigned partyReads=0,inventoryReads=0,inventoryRejections=0,ownedFeatureChecks=0;
 std::map<std::uint32_t,bool> releaseResults;
 std::array<GumInvocationListener *,3> footerListeners{};std::array<FooterTag,3> footerTags{};
 GumInvocationListener *bannerLookupListener=nullptr;std::map<std::pair<unsigned,unsigned>,std::unique_ptr<saomd::TownScoutBanner>> routedBanners;unsigned routedClicks=0;
 GumInvocationListener *bannerListener=nullptr;
 void (*originalShopRestore)(void *,void *,void *)=nullptr;
 void (*originalShopPurchase)(void *,const std::string &)=nullptr;
 unsigned shopEntries=0,shopOpens=0,shopFailures=0,walletRefreshes=0,shopRestores=0,shopLists=0,shopRows=0,shopCheckouts=0;
 saomd::TownBannerSnapshots bannerSnapshots;unsigned bannerSnapshotCopies=0,bannerSnapshotFailures=0;
 NSDictionary *__strong promoCacheOwner=nil;std::vector<saomd::TownBannerRecord> promoCache;
 unsigned bannerCacheUses=0,bannerEmptyInputs=0,bannerLastInputCount=0,bannerLastDisplayCount=0;
 void *quests=nullptr,*rank=nullptr,*gameplay=nullptr;
 void *skill=nullptr;
 GumInvocationListener *partyUIListener=nullptr,*partyCardListener=nullptr;
 unsigned partiesAdded=0,partyEdits=0,partyCheckpointFailures=0,enhanceButtons=0,attributeButtons=0;
 unsigned assistFlagsRestored=0,assistEligibilityFailures=0;
 unsigned footerRefreshes=0,footerEntries=0,footerRejections=0;bool footerUpdating=false;
 std::array<bool,14> hooks{};unsigned reads=0,mutations=0,rejections=0,partyRequests=0,partyAcknowledgements=0,releaseChecks=0;
 NSDictionary *__strong storyProgress=nil,*__strong storyOwner=nil;
 bool storyPending=false;CFAbsoluteTime storyReadAt=0;unsigned storyReads=0,storyFailures=0;
 void refreshStoryProgress(){
  if(!NSThread.isMainThread||!current()||storyPending)return;
  NSDictionary *owner=[client existingPublicOwner:nil];if(!owner)return;
  if(storyOwner&&![storyOwner isEqual:owner]){storyProgress=nil;storyOwner=nil;storyReadAt=0;}
  auto now=CFAbsoluteTimeGetCurrent();if(storyReadAt&&now-storyReadAt<5)return;
  storyReadAt=now;storyPending=true;++storyReads;
  auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();
  auto user=api?saomd::scoutRead<const void *>(api,0x60):nullptr;
  auto wire=api?saomd::scoutRead<std::uint64_t>(api,0x80):0;
  if(!user||!wire){storyPending=false;++storyFailures;return;}
  [client readPath:@"/saomd-api/v1/story/progress" completion:^(NSDictionary *reply,NSError *error){
   storyPending=false;
   auto currentAPI=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();
   if(error||!current()||![[client existingPublicOwner:nil]isEqual:owner]||currentAPI!=api||
      saomd::scoutRead<const void *>(api,0x60)!=user||saomd::scoutRead<std::uint64_t>(api,0x80)!=wire||
      !SAOValidStoryProgress(reply,owner[@"player_id"])){++storyFailures;return;}
   storyProgress=[reply copy];storyOwner=[owner copy];
  }];
 }
 bool inventory(void *api,bool capture=false){
  try{
   auto roster=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
   auto equipment=saomd::readNativeEquipment(api,roster);auto formation=saomd::readNativeFormations(api,roster);
   std::map<std::uint32_t,std::uint32_t> characters,items;
   for(const auto &row:roster)if(!characters.emplace(row.id,row.master).second)return false;
   for(const auto &row:equipment.records)if(!items.emplace(row.id,row.master).second)return false;
   if(capture){characterIDs=characters;equipmentIDs=items;return true;}
   return !characterIDs.empty()&&characters==characterIDs&&items==equipmentIDs;
  }catch(...){return false;}
 }
 bool valid(void *driver,std::uint64_t uid){
  if(!NSThread.isMainThread||!current())return false;
  auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();
  return api&&saomd::scoutRead<void *>(api,0x10)==driver&&saomd::scoutRead<std::uint64_t>(api,0x80)==uid;
 }
};
constexpr std::array<std::uintptr_t,14> sites{0x1dea4c,0x1df4dc,0x1dd07c,0x1df4e0,0x1df4e4,0x1dcb54,0x1dcb20,0x4fd7ac,0x1d8200,0x4032c8,0x690dc0,0x70a568,0x1dea54,0x1df8f8};
Runtime *installed=nullptr;
Runtime *context(){auto c=gum_interceptor_get_current_invocation();return c?static_cast<Runtime *>(gum_invocation_context_get_replacement_data(c)):nullptr;}
void *ownedPartyApi(Runtime *r){
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
 if(!api||!r->valid(saomd::scoutRead<void *>(api,0x10),saomd::scoutRead<std::uint64_t>(api,0x80)))return nullptr;
 return api;
}
auto partyRoster(Runtime *r,const void *api){
 return saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(r->image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(r->image+0xcc74));
}
unsigned flatFieldOffset(const unsigned char *table,unsigned index){
 auto vtable=table-saomd::scoutRead<int32_t>(table,0);
 auto field=4+2*index;
 return field+2<=saomd::scoutRead<uint16_t>(vtable,0)?saomd::scoutRead<uint16_t>(vtable,field):0;
}
bool hasSetAssistSkill(const unsigned char *slots){
 // Original slot_skill.bin entries named Set Assist Effect, joined via
 // character_slot_skill.bin. An Assist Arrival Effect alone is insufficient.
 constexpr uint32_t setAssist[]{3000101,3000102,3000201,3000202,3000203,3000301,3000302,3000401,
  3000402,3000501,3000502,3000601,3000602,3000604,3000701,3000702};
 if(!slots)return false;
 auto count=saomd::scoutRead<uint32_t>(slots,0);
 if(count>64)return false;
 for(uint32_t i=0;i<count;++i){
  auto entry=slots+4+4*i;
  auto table=entry+saomd::scoutRead<uint32_t>(entry,0);
  auto skill=flatFieldOffset(table,3);
  if(skill&&std::binary_search(std::begin(setAssist),std::end(setAssist),saomd::scoutRead<uint32_t>(table,skill)))return true;
 }
 return false;
}
bool hasAssistSwordSkill(const unsigned char *master){
 // The restoration covers the documented four-star and higher candidates
 // that have a third sword skill in the original character master.
 auto rarity=flatFieldOffset(master,1),skills=flatFieldOffset(master,35);
 if(!rarity||saomd::scoutRead<uint8_t>(master,rarity)<4||!skills)return false;
 auto cell=master+skills;
 auto vector=cell+saomd::scoutRead<uint32_t>(cell,0);
 return saomd::scoutRead<uint32_t>(vector,0)>=3&&saomd::scoutRead<uint32_t>(vector,12)!=0;
}
void restoreAssistEligibility(Runtime *r,const void *api){
 @try{try{
  auto masterCatalog=reinterpret_cast<void *(*)()>(r->image+0x66409c)();
  if(!masterCatalog)return;
  auto findCharacter=reinterpret_cast<const unsigned char *(*)(void *,uint32_t)>(r->image+0x554c8);
  auto findSlots=reinterpret_cast<const unsigned char *(*)(void *,uint32_t)>(r->image+0x1d7fe4);
  for(const auto &row:partyRoster(r,api)){
   auto master=saomd::scoutRead<const unsigned char *>(row.object,8);
   if(!master)continue;
   auto id=flatFieldOffset(master,0);
   if(!id||saomd::scoutRead<uint32_t>(master,id)!=row.master)continue;
   auto restore=[&](size_t offset,bool eligible){
    if(!eligible||saomd::scoutRead<uint32_t>(row.object,offset)!=0)return;
    const uint32_t enabled=1;
    auto object=const_cast<unsigned char *>(static_cast<const unsigned char *>(row.object));
    std::memcpy(object+offset,&enabled,sizeof(enabled));
    ++r->assistFlagsRestored;
   };
   // The original skill-slot loader uses the linked character's slots
   // when evolution_character_id resolves to a character master.
   auto skillMaster=row.master;
   auto evolution=flatFieldOffset(master,68);
   if(evolution){
    auto linked=saomd::scoutRead<uint32_t>(master,evolution);
    if(linked&&findCharacter(masterCatalog,linked))skillMaster=linked;
   }
   restore(0x7e8,hasSetAssistSkill(findSlots(masterCatalog,skillMaster)));
   restore(0x7ec,hasAssistSwordSkill(master));
  }
 }catch(...){++r->assistEligibilityFailures;}}@catch(NSException *){++r->assistEligibilityFailures;}
}
void checkpointParty(Runtime *r){
 if(!sao_checkpoint_owned_party())++r->partyCheckpointFailures;
}
void seedParties(Runtime *r,void *api){
 if(sao_gameplay_delivery_pending())return;
 auto state=saomd::readNativeFormations(api,partyRoster(r,api));
 auto missing=saomd::missingStandardFormations(state);
 if(missing.empty())return;
 // Allocate UserParty objects and their vector with the game's allocator.
 // Retain the existing objects and selected ID, including any legacy slots.
 auto alloc=reinterpret_cast<void *(*)(size_t)>(r->image+0xdaf400);
 auto free=reinterpret_cast<void(*)(void *)>(r->image+0xdaf3d0);
 using Model=std::unique_ptr<void,decltype(free)>;
 std::vector<Model> additions;
 for(auto id:missing){
  Model row(alloc(0x28),free);
  if(!row)throw std::bad_alloc();
  std::memset(row.get(),0,0x28);
  std::memcpy(row.get(),&id,4);
  std::memcpy(static_cast<unsigned char *>(row.get())+8,&state.owner,8);
  additions.push_back(std::move(row));
 }
 auto size=state.formations.size()+additions.size();
 Model storage(alloc(size*sizeof(void *)),free);
 if(!storage)throw std::bad_alloc();
 auto begin=saomd::scoutRead<void **>(api,0xf8);
 auto next=static_cast<void **>(storage.get());
 std::copy_n(begin,state.formations.size(),next);
 for(size_t i=0;i<additions.size();++i)next[state.formations.size()+i]=additions[i].get();
 std::sort(next,next+size,[](const void *a,const void *b){return saomd::scoutRead<uint32_t>(a,0)<saomd::scoutRead<uint32_t>(b,0);});
 std::array<void **,3> vector{next,next+size,next+size};
 std::memcpy(static_cast<unsigned char *>(api)+0xf8,vector.data(),sizeof(vector));
 storage.release();
 for(auto &row:additions)row.release();
 free(begin);
 r->partiesAdded+=missing.size();
}
void *partyButton(Runtime *r,void *root,const char *name){
 if(!root)return nullptr;
 auto node=reinterpret_cast<void *(*)(void *,const std::string &)>(r->image+0x15a0ec)(root,std::string(name));
 return node?reinterpret_cast<void *(*)(void *,const void *,const void *,ptrdiff_t)>(r->image+0xdaf4cc)(
  node,reinterpret_cast<const void *>(r->image+0x12a6168),reinterpret_cast<const void *>(r->image+0x10f7b08),0):nullptr;
}
void enablePartyTouch(void *button){
 auto vtable=saomd::scoutRead<const uintptr_t *>(button,0);
 reinterpret_cast<void(*)(void *,bool)>(vtable[0x560/8])(button,true);
}
void enterPartyUI(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto call=static_cast<FooterCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(FooterCall)));
 call->object=nullptr;
 if(!NSThread.isMainThread||!r->current()||gum_invocation_context_get_nth_argument(ctx,1))return;
 auto layer=gum_invocation_context_get_nth_argument(ctx,0);
 if(!layer||saomd::scoutRead<uintptr_t>(layer,0)!=r->image+0x110b768)return;
 call->object=layer;
 @try{try{
  if(auto api=ownedPartyApi(r)){
   restoreAssistEligibility(r,api);
   auto count=r->partiesAdded;seedParties(r,api);
   if(r->partiesAdded!=count)dispatch_async(dispatch_get_main_queue(),^{checkpointParty(r);});
  }
 }catch(...){++r->partyCheckpointFailures;}}@catch(NSException *){++r->partyCheckpointFailures;}
}
void leavePartyUI(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto call=static_cast<FooterCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(FooterCall)));
 if(!call->object||!gum_invocation_context_get_return_value(ctx)||!r->gameplay||!r->current())return;
 if(auto button=partyButton(r,saomd::scoutRead<void *>(call->object,0x6c8),"button_character_item")){
  enablePartyTouch(button);++r->enhanceButtons;
 }
}
void enterPartyCard(GumInvocationContext *ctx,gpointer){
 auto call=static_cast<FooterCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(FooterCall)));
 call->object=NSThread.isMainThread?gum_invocation_context_get_nth_argument(ctx,0):nullptr;
}
void leavePartyCard(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto call=static_cast<FooterCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(FooterCall)));
 auto card=call->object;
 if(!card||!r->skill||!r->current())return;
 // The Party card's ability button already has the native board callback.
 // Its offline renderer disables touch after attaching that callback.
 auto callback=saomd::scoutRead<const void *>(card,0x488);
 if(!callback||saomd::scoutRead<uintptr_t>(callback,0)!=r->image+0x110c000)return;
 auto api=ownedPartyApi(r);
 auto id=saomd::scoutRead<uint32_t>(card,0x464);
 if(!api||!id||!reinterpret_cast<void *(*)(void *,uint32_t)>(r->image+0x405cc8)(api,id))return;
 auto key=saomd::scoutRead<uint8_t>(card,0x462)?"button_ability_edit_1":"button_ability_edit";
 if(auto button=partyButton(r,saomd::scoutRead<void *>(card,0x458),key)){
  enablePartyTouch(button);++r->attributeButtons;
 }
}
void notice(void *closure){auto r=context();if(!r->current()||!closure||saomd::scoutRead<std::uintptr_t>(closure,0)!=r->image+0x12703b8){r->notice(closure);return;}if(sao_present_public_notice_page())++r->noticeOpens;else ++r->noticeFailures;}
void exchangeList(void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,ExchangeListReply reply,bool connecting){
 auto r=context();
 if(!r->valid(driver,uid)){r->originalExchangeList(driver,prefix,key,uid,std::move(reply),connecting);return;}
 if(!reply)return;
 auto callback=std::make_shared<ExchangeListReply>(std::move(reply));
 [r->client exchangeOffersWithCompletion:^(NSDictionary *response,NSError *error){
  if(!r->valid(driver,uid))return;
  id offers=response[@"offers"];
  if(error||![offers isKindOfClass:NSArray.class]||[offers count]>8){++r->exchangeFailures;(*callback)(nullptr,false);return;}
  NSMutableArray *rows=[NSMutableArray arrayWithCapacity:[offers count]];
  NSMutableSet *seen=[NSMutableSet set];
  @try{
   for(NSDictionary *offer in offers){
    NSNumber *identity=offer[@"id"];
    NSInteger idValue=identity.integerValue;
    bool essence=idValue==12050;
    auto used=offer[@"used_count"],end=offer[@"end_time"];
    if(![identity isKindOfClass:NSNumber.class]||![identity isEqual:@(idValue)]||
       (!essence&&(idValue<12001||idValue>12007))||[seen containsObject:identity]||
       ![offer[@"reward"][@"id"]isEqual:identity]||![offer[@"reward"][@"amount"]isEqual:(essence?@1:@10)]||
       ![offer[@"cost"][@"id"]isEqual:@13002]||![offer[@"cost"][@"amount"]isEqual:(essence?@1000:@100)]||
       (essence&&(!([used isEqual:@0]||[used isEqual:@1])||![end isKindOfClass:NSNumber.class]||
         [end longLongValue]<=0||[end longLongValue]>INT32_MAX||![end isEqual:@([end longLongValue])]))) {
     ++r->exchangeFailures;(*callback)(nullptr,false);return;
    }
    [seen addObject:identity];
    [rows addObject:@{@"id":identity,@"master_reward_group_id":@(essence?910617:910618+idValue-12001),
     @"master_exchange_necessary_item_group_id":@(essence?13002100:13002010),@"limit_count":@(essence?1:-1),@"used_count":essence?used:@0,
     @"master_event_id":@0,@"exchange_necessary_item_count":@1,@"end_time":essence?end:@0}];
   }
  }@catch(NSException *){++r->exchangeFailures;(*callback)(nullptr,false);return;}
  ExchangeListParser parser;
  unsigned called=0;
  parser.completion=[&](const ExchangeList *result,bool ok){
   ++called;
   // Original GameApi takes ownership of the item objects. The parser
   // releases only the temporary vector storage after this callback.
   (*callback)(result,ok);
  };
  try{
   auto payload=saomd::nativeJSONMap(@{@"data":rows});
   int32_t status=200;
   reinterpret_cast<void(*)(void *,void *,const saomd::NativeValueMap *,const int32_t *)>(r->image+0x5d803c)(&parser,nullptr,&payload.asMap(),&status);
   if(called==1)++r->exchangeLists;else if(!called){++r->exchangeFailures;(*callback)(nullptr,false);}
  }catch(...){++r->exchangeFailures;if(!called)(*callback)(nullptr,false);}
 }];
}
bool currentExchangeOffer(Runtime *r,NSNumber *identity){
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
 if(!api)return false;
 auto first=saomd::scoutRead<void *const *>(api,0x930);
 auto end=saomd::scoutRead<void *const *>(api,0x938);
 auto beginAddress=reinterpret_cast<std::uintptr_t>(first),endAddress=reinterpret_cast<std::uintptr_t>(end);
 if(!first||endAddress<beginAddress||(endAddress-beginAddress)%sizeof(void *)||endAddress-beginAddress>64*sizeof(void *))return false;
 for(auto item=first;item!=end;++item)if(*item&&saomd::scoutRead<std::uint32_t>(*item,0)==identity.unsignedIntValue)return true;
 return false;
}
void exchangeWrite(void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,const saomd::NativeValueMap &body,ExchangeReply reply,bool connecting){
 auto r=context();
 if(!r->valid(driver,uid)){r->originalExchangeWrite(driver,prefix,key,uid,body,std::move(reply),connecting);return;}
 if(!reply)return;
 NSNumber *identity=nil;
 @try{try{
  auto request=saomd::nativeJSONDictionary(body);
  identity=request[@"master_exchangeable_item_id"];
  id selected=request[@"exchange_item_ids"];
  if(![identity isKindOfClass:NSNumber.class]||(![identity isEqual:@12050]&&(identity.integerValue<12001||identity.integerValue>12007))||
     (selected&&(![selected isKindOfClass:NSArray.class]||[selected count])))identity=nil;
 }catch(...){identity=nil;}}@catch(NSException *){identity=nil;}
 auto response=std::make_shared<ExchangeReply>(std::move(reply));
 if(!identity||!currentExchangeOffer(r,identity)){saomd::NativeValueMap empty;(*response)(empty,false,409);++r->exchangeFailures;return;}
 sao_perform_gameplay_exchange(identity,^(NSDictionary *receipt,NSError *error){
  if(!r->valid(driver,uid))return;
  saomd::NativeValueMap empty;
  // Gameplay already applied the authoritative item checkpoint. The stock
  // success consumer advances its offer counter and emits the UI event.
  const bool applied=!error&&[receipt[@"awards"][@"offer"][@"id"]isEqual:identity]&&currentExchangeOffer(r,identity);
  if(applied)++r->exchangeWrites;else ++r->exchangeFailures;
  (*response)(empty,applied,applied?200:409);
 });
}
void enterBannerLookup(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);auto call=static_cast<BannerLookupCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(BannerLookupCall)));
 call->eligible=NSThread.isMainThread&&r->current()&&reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(ctx))==r->image+0x617100;
 call->id=call->eligible?static_cast<std::uint32_t>(reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_nth_argument(ctx,1))):0;
}
void leaveBannerLookup(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);auto call=static_cast<BannerLookupCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(BannerLookupCall)));
 if(!call->eligible||!NSThread.isMainThread||!r->current())return;
 try{
  auto route=SAOTownScoutRoute([r->client existingPublicOwner:nil],call->id,static_cast<NSInteger>(NSDate.date.timeIntervalSince1970));
  if(!route)return;auto source=[route[@"source"]unsignedIntValue],target=[route[@"target"]unsignedIntValue];
  // Only the original banner-click caller sees this private scalar table.
  // Layout/image lookups and all shared master bytes retain their originals.
  if(!saomd::originalTownScoutBanner(gum_invocation_context_get_return_value(ctx),call->id,source))return;
  auto key=std::make_pair(call->id,target);auto found=r->routedBanners.find(key);
  if(found==r->routedBanners.end()){
   if(r->routedBanners.size()>=128)return;
   found=r->routedBanners.emplace(key,std::make_unique<saomd::TownScoutBanner>(call->id,target)).first;
  }
  gum_invocation_context_replace_return_value(ctx,const_cast<void *>(found->second->table()));++r->routedClicks;
 }catch(...){}
}
void enterBanner(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto call=static_cast<BannerCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(BannerCall)));
 call->snapshot=nullptr;
 call->object=NSThread.isMainThread?gum_invocation_context_get_nth_argument(ctx,0):nullptr;
 call->layout=static_cast<unsigned>(reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_nth_argument(ctx,2)));
 if(!call->object||!r->current()||(call->layout!=1&&call->layout!=3)||
    saomd::scoutRead<std::uintptr_t>(call->object,0)!=r->image+0x1229748)return;
 try{
  auto source=static_cast<const saomd::BannerPointers *>(gum_invocation_context_get_nth_argument(ctx,1));
  if(!source)throw std::invalid_argument("Missing Town banner vector");
  if(source->size()>16)throw std::invalid_argument("Oversized Town banner input");
  r->bannerLastInputCount=static_cast<unsigned>(source->size());if(source->empty())++r->bannerEmptyInputs;
  saomd::BannerPointers selected=*source;
  std::vector<saomd::TownBannerRecord> active;
  if(r->promoCacheOwner&&[r->promoCacheOwner isEqual:[r->client existingPublicOwner:nil]]){
   active=saomd::activeTownBannerCache(r->promoCache,static_cast<std::int64_t>(NSDate.date.timeIntervalSince1970));
   selected.clear();for(auto &row:active)selected.push_back(&row);++r->bannerCacheUses;
  }
  auto snapshot=std::make_unique<saomd::BannerPointers>(r->bannerSnapshots.copy(selected));r->bannerLastDisplayCount=static_cast<unsigned>(snapshot->size());
  gum_invocation_context_replace_nth_argument(ctx,1,snapshot.get());call->snapshot=snapshot.release();++r->bannerSnapshotCopies;
 }catch(...){++r->bannerSnapshotFailures;}
}
void leaveBanner(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);auto call=static_cast<BannerCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(BannerCall)));
 // initWidget already copied the vector. Its immutable record pointers remain
 // owned by the runtime even after a later original GameApi banner refresh.
 std::unique_ptr<saomd::BannerPointers> snapshot(call->snapshot);call->snapshot=nullptr;
 if(!NSThread.isMainThread||!call->object||!r->current()||(call->layout!=1&&call->layout!=3)||
    saomd::scoutRead<std::uintptr_t>(call->object,0)!=r->image+0x1229748)return;
 r->refreshTownPromos();
 auto root=reinterpret_cast<void *(*)(void *,int)>(r->image+0x9f57ac)(call->object,1);if(!root)return;
 auto find=[&](const char *name){std::string text(name);return reinterpret_cast<void *(*)(void *,const std::string &)>(r->image+0x15a0ec)(root,text);};
 auto visible=[](void *node,bool value){if(node){auto table=saomd::scoutRead<const std::uintptr_t *>(node,0);reinterpret_cast<void(*)(void *,bool)>(table[0x160/8])(node,value);}};
 auto shop=find("diamond_shop_base");if(!shop)return;
 // Identical source/target RTTI and original addTouchEventListener used by
 // initWidget613830/6138cc. Darwin libc++ supplies the native std::function ABI.
 auto button=reinterpret_cast<void *(*)(void *,const void *,const void *,std::ptrdiff_t)>(r->image+0xdaf4cc)(shop,reinterpret_cast<void *>(r->image+0x12a6168),reinterpret_cast<void *>(r->image+0x10f7b08),0);
 if(!button)return;NSDictionary *owner=[r->client existingPublicOwner:nil];if(!owner)return;
 if(!r->originalShopRestore||!r->originalShopPurchase)return;
 std::function<void(void *,int)> touch=[r,owner](void *node,int event){
  if(event!=2||!NSThread.isMainThread||!r->current()||![[r->client existingPublicOwner:nil]isEqual:owner])return;
  // Dispatch the game's OpenDiamondShop event through its actual Town handler.
  reinterpret_cast<void(*)(void *,void *,const int *)>(r->image+0x6181e4)(nullptr,node,&event);
  ++r->shopOpens;
 };
 reinterpret_cast<void(*)(void *,const std::function<void(void *,int)> &)>(r->image+0x946380)(button,touch);
 auto table=saomd::scoutRead<const std::uintptr_t *>(button,0);reinterpret_cast<void(*)(void *,bool)>(table[0x568/8])(button,true);
 visible(shop,true);visible(find("announce_base"),false);++r->shopEntries;
 r->refreshStoryProgress();bool mission=r->release(1);
 if(r->storyProgress&&[r->storyOwner isEqual:owner])mission=[r->storyProgress[@"missionUnlocked"]boolValue];
 visible(find("mission_base"),mission);
}
void shopCheckout(Runtime *r,void *api,NSString *product){
 NSDictionary *owner=[r->client existingPublicOwner:nil];
 auto user=api?saomd::scoutRead<const void *>(api,0x60):nullptr;
 auto wire=api?saomd::scoutRead<std::uint64_t>(api,0x80):0;
 if(!owner||!user||!wire){++r->shopFailures;return;}
 __block saomd::WalletRefreshEpoch epoch{saomd::scoutRead<std::int32_t>(api,0x620)};
 BOOL(^current)(void)=^BOOL{
  return NSThread.isMainThread&&r->current()&&[[r->client existingPublicOwner:nil]isEqual:owner]&&
   reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)()==api&&
   saomd::scoutRead<const void *>(api,0x60)==user&&saomd::scoutRead<std::uint64_t>(api,0x80)==wire;
 };
 BOOL(^wallet)(NSInteger)=^BOOL(NSInteger amount){
  if(!current()||amount<0||amount>INT32_MAX||!epoch.unchanged(saomd::scoutRead<std::int32_t>(api,0x620)))return NO;
  NSDictionary *formation=sao_read_original_formation_witness(r->image);if(!formation)return NO;
  reinterpret_cast<void(*)(void *,std::int32_t)>(r->image+0x407734)(api,static_cast<std::int32_t>(amount));
  BOOL ok=current()&&epoch.confirm(saomd::scoutRead<std::int32_t>(api,0x620),static_cast<std::int32_t>(amount))&&
   [formation isEqual:sao_read_original_formation_witness(r->image)];
  if(ok)++r->walletRefreshes;
  return ok;
 };
 sao_run_free_checkout(r->client,product,current,wallet);
}
void shopRestore(void *library,void *success,void *failure){
 auto r=context();
 auto good=success?saomd::scoutRead<const void *>(success,0x18):nullptr;
 auto bad=failure?saomd::scoutRead<const void *>(failure,0x18):nullptr;
 // Only DiamondShopUI::init supplies this exact pair of closures. Keep
 // StoreKit restore behavior for every other native caller.
 if(!good||!bad||saomd::scoutRead<std::uintptr_t>(good,0)!=r->image+0x11ec0f0||
    saomd::scoutRead<std::uintptr_t>(bad,0)!=r->image+0x11ec270||
    !NSThread.isMainThread||!r->current()||![r->client existingPublicOwner:nil]){
  r->originalShopRestore(library,success,failure);return;
 }
 auto ui=saomd::scoutRead<void *>(good,8);
 if(!ui||ui!=saomd::scoutRead<void *>(bad,8)||saomd::scoutRead<std::uintptr_t>(ui,0)!=r->image+0x11eb698){
  ++r->shopFailures;
  reinterpret_cast<void(*)()>(r->image+0x89150)();
  return;
 }
 ++r->shopRestores;
 // The old result callback supplies no UI pointer to its product builder.
 // Run its success path with the catalog and the UI from the verified closure.
 reinterpret_cast<void(*)()>(r->image+0x89150)();
 auto products=saomd::diamondShopProducts();
 auto first=products.data(),last=first+products.size();
 reinterpret_cast<void(*)(saomd::DiamondShopProduct *,saomd::DiamondShopProduct *)>(r->image+0x4de004)(first,last);
 auto nativeProducts=static_cast<unsigned char *>(ui)+0x718;
 reinterpret_cast<void(*)(void *,const saomd::DiamondShopProduct *,const saomd::DiamondShopProduct *)>(r->image+0x43c4fc)(nativeProducts,first,last);
 ++r->shopLists;
 reinterpret_cast<void(*)(void *)>(r->image+0x4dbb94)(ui);

 // Count rows actually inserted by Cocos, including its artwork-existence check.
 auto root=saomd::scoutRead<void *>(ui,0x710);
 const std::string listName="diamond_list";
 auto list=root?reinterpret_cast<void *(*)(void *,const std::string &)>(r->image+0x15a0ec)(root,listName):nullptr;
 r->shopRows=0;
 if(list){
  auto item=reinterpret_cast<const void *(*)(const void *,std::ptrdiff_t)>(r->image+0xa2a254);
  while(r->shopRows<products.size()&&item(list,r->shopRows))++r->shopRows;
 }
 if(!r->shopRows)++r->shopFailures;
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
 shopCheckout(r,api,nil);
}
void shopPurchase(void *api,const std::string &sku){
 auto r=context();auto offer=saomd::diamondShopOffer(sku);
 if(!offer){r->originalShopPurchase(api,sku);return;}
 // Native Confirm started the StoreKit spinner. End it before handing off to
 // hosted checkout. Delivery is still decided by the server receipt.
 reinterpret_cast<void(*)()>(r->image+0x89150)();
 if(!NSThread.isMainThread||!r->current()||![r->client existingPublicOwner:nil]){++r->shopFailures;return;}
 ++r->shopCheckouts;
 shopCheckout(r,api,[NSString stringWithUTF8String:offer->checkout]);
}
void observeFooterTouch(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);if(!NSThread.isMainThread||!r->current()||reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_nth_argument(ctx,2))!=2)return;
 ++r->footerTouchEnds;auto node=gum_invocation_context_get_nth_argument(ctx,1);if(!node)return;
 auto widget=reinterpret_cast<void *(*)(void *,const void *,const void *,std::ptrdiff_t)>(r->image+0xdaf4cc)(node,reinterpret_cast<void *>(r->image+0x12bf418),reinterpret_cast<void *>(r->image+0x12adf88),0);
 if(widget){auto v=saomd::scoutRead<const std::uintptr_t *>(widget,0);int tag=reinterpret_cast<int(*)(void *)>(v[0x2a0/8])(widget);if(tag>=0&&tag<64)++r->footerTouchTags[tag];}
}
void enterFooter(GumInvocationContext *ctx,gpointer data){
 auto tag=static_cast<FooterTag *>(data);auto call=static_cast<FooterCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(FooterCall)));
 call->object=NSThread.isMainThread?gum_invocation_context_get_nth_argument(ctx,0):nullptr;
}
void leaveFooter(GumInvocationContext *ctx,gpointer data){
 auto tag=static_cast<FooterTag *>(data);auto r=tag->runtime;
 auto call=static_cast<FooterCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(FooterCall)));
 if(!call->object||r->footerUpdating||!NSThread.isMainThread||!r->current()||(tag->init&&!gum_invocation_context_get_return_value(ctx)))return;
 void *footer=call->object;auto table=saomd::scoutRead<std::uintptr_t>(footer,0);
 if(!tag->init){
  // FooterMenuLayer is a DIFFERENT, smaller object. Its original init4fbc7c
  // adds the FooterMenuUI child with tag1000. Never read UI+6b0 on the layer.
  if(table!=r->image+0x11f55a0){++r->footerRejections;return;}
  footer=reinterpret_cast<void *(*)(void *,std::int32_t)>(r->image+0x9f57ac)(footer,1000);
 }
 if(!footer||saomd::scoutRead<std::uintptr_t>(footer,0)!=r->image+0x10e0968){++r->footerRejections;return;}
 auto root=saomd::scoutRead<void *>(footer,0x6b0);if(!root){++r->footerRejections;return;}
 r->footerUpdating=true;
 try{
  r->footerEntries+=saomd::refreshOwnedFooter(true,root,
   [r](unsigned scene,unsigned release){
    auto network=saomd::scoutRead<const void *>(reinterpret_cast<const void *>(r->image),0x1557f30);
    bool valid=network&&saomd::scoutRead<std::uintptr_t>(network,0)==r->image+0x1193bf8;
    bool busy=!valid||saomd::scoutRead<std::uint8_t>(network,0x298)==5;
    bool locked=reinterpret_cast<bool(*)(std::uint32_t)>(r->image+0x4fd890)(release);
    return saomd::ownedFooterSceneAvailable(true,scene,valid,busy,release,r->release(release),locked);
   },
   [r](void *node,const char *name){return reinterpret_cast<void *(*)(void *,const std::string &)>(r->image+0x15a0ec)(node,std::string(name));},
   [](void *node,bool value){auto v=saomd::scoutRead<const std::uintptr_t *>(node,0);reinterpret_cast<void(*)(void *,bool)>(v[0x160/8])(node,value);},
   [r](void *node,bool value){
    auto widget=reinterpret_cast<void *(*)(void *,const void *,const void *,std::ptrdiff_t)>(r->image+0xdaf4cc)(node,reinterpret_cast<const void *>(r->image+0x12a6168),reinterpret_cast<const void *>(r->image+0x1298f38),0);
    if(!widget)return false;auto v=saomd::scoutRead<const std::uintptr_t *>(widget,0);reinterpret_cast<void(*)(void *,bool)>(v[0x560/8])(widget,value);return true;
   });
  ++r->footerRefreshes;
 }catch(...){++r->footerRejections;}
 r->footerUpdating=false;
}
bool sceneAvailable(std::uint32_t id){
 auto r=context();bool result=false;
 if(NSThread.isMainThread&&r->current()&&id>=19&&id<=25){
  constexpr unsigned releases[]={4,8,0,6,0,2,3};auto release=releases[id-19];
  auto network=saomd::scoutRead<const void *>(reinterpret_cast<const void *>(r->image),0x1557f30);
  bool valid=network&&saomd::scoutRead<std::uintptr_t>(network,0)==r->image+0x1193bf8;
  bool busy=!valid||saomd::scoutRead<std::uint8_t>(network,0x298)==5;
  bool locked=reinterpret_cast<bool(*)(std::uint32_t)>(r->image+0x4fd890)(release);
  // Match the footer's exact native rule directly. Calling original690dc0
  // from a Gum replacement must not rely on nested releasePresence hooks.
  result=saomd::ownedFooterSceneAvailable(true,id,valid,busy,release,r->release(release),locked);
 }else result=r->sceneAvailable(id);
 if(NSThread.isMainThread&&id<=64)r->scenes[id]=result;return result;
}
void partyRead(void *driver,const std::string &,const std::string &,std::uint64_t uid,PartyReadReply reply,bool){
 auto r=context();++r->partyReads;auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
 auto closure=saomd::scoutRead<const void *>(&reply,24);
 bool valid=r->valid(driver,uid)&&closure&&saomd::scoutRead<std::uintptr_t>(closure,0)==r->image+0x11b89b8&&saomd::scoutRead<const void *>(closure,8)==api&&r->inventory(api);
 if(valid){
  restoreAssistEligibility(r,api);
  // Original4277f8 explicitly skips vector assignment for these exact native
  // registry addresses. The following inventory utility is intercepted below
  // to avoid the offline equipment consumer's destructive400988 refresh.
  reply(reinterpret_cast<OwnedVector *>(static_cast<unsigned char *>(api)+0xf8),reinterpret_cast<OwnedVector *>(static_cast<unsigned char *>(api)+0x110),true,std::string());
 }else{++r->inventoryRejections;if(reply)reply(nullptr,nullptr,false,std::string("Owned party data unavailable"));}
}
void combinedRead(void *api,CombinedReply reply,bool){
 auto r=context();++r->inventoryReads;
 auto currentAPI=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
 bool valid=api==currentAPI&&api&&r->valid(saomd::scoutRead<void *>(api,0x10),saomd::scoutRead<std::uint64_t>(api,0x80))&&r->inventory(api);
 // Original cached branch403400..40342c returns success=true,cached=true.
 // cached=true is forwarded by4276bc to3fe04c/4026a4, which schedules the
 // event through Cocos instead of firing before UI listeners are installed.
 // Original4032c8 returns BORROWED GameApi vectors to its consumer. Calling
 // the consumer directly preserves that contract without clearing equipment
 // or loading the offline all-character roster. No models/vectors are copied,
 // freed, replaced, selected or persisted by either of these read hooks.
 if(valid)reply(reinterpret_cast<OwnedVector *>(static_cast<unsigned char *>(api)+0x188),reinterpret_cast<OwnedVector *>(static_cast<unsigned char *>(api)+0xe0),true,true,std::string());
 else{++r->inventoryRejections;if(reply)reply(nullptr,nullptr,false,false,std::string("Owned inventory unavailable"));}
}
bool release(std::uint32_t id){
 auto r=context();bool original=r->release(id);
 if(!NSThread.isMainThread)return original; // no shared diagnostic map writes from rendering threads
 ++r->releaseChecks;bool owned=r->current();if(owned)++r->ownedFeatureChecks;
 bool result=saomd::ownedMenuRelease(original,owned,id);
 if(owned&&id==1){r->refreshStoryProgress();
  if(r->storyProgress&&[r->storyOwner isEqual:[r->client existingPublicOwner:nil]])result=[r->storyProgress[@"missionUnlocked"]boolValue];}
 if(id<=32)r->releaseResults[id]=result;return result;
}
void party(void *driver,const std::string &route,const std::string &,std::uint64_t uid,const saomd::NativeValueMap &body,PartyReply reply,bool){
 auto r=context();++r->partyRequests;bool accepted=false;
 if(r->valid(driver,uid)&&route=="user/current-party"){
  @try{try{
  auto closure=saomd::scoutRead<const void *>(&reply,24);
  if(closure&&saomd::scoutRead<std::uintptr_t>(closure,0)==r->image+0x11b8bb8){
   auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
   auto state=saomd::readNativeFormations(api,partyRoster(r,api));
   auto requested=saomd::scoutRead<uint32_t>(closure,0x10);
   accepted=saomd::scoutRead<const void *>(closure,8)==api&&requested<=10&&
     (requested==state.selected||!sao_gameplay_delivery_pending())&&
     [saomd::nativeJSONDictionary(body)[@"party_id"] isEqual:@(requested)]&&saomd::selectableFormation(state,requested);
  }
  }catch(...){accepted=false;}}@catch(NSException *){accepted=false;}
 }
 if(accepted)++r->partyAcknowledgements;else ++r->rejections;
 if(reply)reply(accepted,accepted?0:-1);
 if(accepted)checkpointParty(r);
}
bool partyCell(id value,uint32_t expected){
 return expected?[value isEqual:@(expected)]:(value==NSNull.null||[value isEqual:@0]);
}
bool validPartyEdit(Runtime *r,void *api,const void *draft,const saomd::NativeValueMap &body,bool select){
 if(!draft)return false;
 auto requested=saomd::scoutRead<uint32_t>(draft,0);
 if(requested<1||requested>10)return false;
 auto existing=reinterpret_cast<void *(*)(void *,uint32_t)>(r->image+0x4024a0)(api,requested);
 if(!existing||existing==draft)return false;
 auto roster=partyRoster(r,api);
 auto state=saomd::readNativeFormations(api,roster);
 auto draftOwner=saomd::scoutRead<uint64_t>(draft,8);
 if(draftOwner&&draftOwner!=state.owner)return false;
 NSDictionary *data=saomd::nativeJSONDictionary(body);
 NSArray *slots=data[@"slot"];
 if(![data[@"party_id"] isEqual:@(requested)]||![data[@"is_update_current_party"] isEqual:@(select)]||
    ![slots isKindOfClass:NSArray.class]||slots.count!=3)return false;
 std::unordered_set<uint32_t> owned,main,assist;
 for(const auto &row:roster)owned.insert(row.id);
 for(unsigned i=0;i<3;++i){
  NSDictionary *slot=slots[i];if(![slot isKindOfClass:NSDictionary.class])return false;
  auto character=saomd::scoutRead<uint32_t>(draft,0x10+4*i),helper=saomd::scoutRead<uint32_t>(draft,0x1c+4*i);
  if(![slot[@"slot_id"] isEqual:@(i+1)]||!partyCell(slot[@"character_id"],character)||
     !partyCell(slot[@"assist_character_id"],helper))return false;
  if(character&&(!owned.count(character)||!main.insert(character).second))return false;
  if(helper&&(!character||helper==character||!owned.count(helper)||!assist.insert(helper).second))return false;
 }
 return (!(select||requested==state.selected)||saomd::scoutRead<uint32_t>(draft,0x10))&&
        std::none_of(assist.begin(),assist.end(),[&](auto id){return main.count(id);});
}
void partyEdit(void *driver,const std::string &route,const std::string &key,std::uint64_t uid,const saomd::NativeValueMap &body,PartyReply reply,bool report){
 auto r=context();bool accepted=false;
 @try{try{
  if(r->valid(driver,uid)&&route=="party"&&!sao_gameplay_delivery_pending()){
   auto api=ownedPartyApi(r);
   auto closure=saomd::scoutRead<const void *>(&reply,24);
   if(api&&closure&&saomd::scoutRead<uintptr_t>(closure,0)==r->image+0x11b8b38&&
      saomd::scoutRead<const void *>(closure,8)==api){
    accepted=validPartyEdit(r,api,saomd::scoutRead<const void *>(closure,0x10),body,saomd::scoutRead<uint8_t>(closure,0x18)!=0);
   }
  }
 }catch(...){}}@catch(NSException *){}
 if(!accepted){++r->rejections;if(reply)reply(false,-1);return;}
 // The native write persists the three slots and feeds the original
 // GameApi callback, which applies them to this one formation.
 r->originalPartyEdit(driver,route,key,uid,body,std::move(reply),report);
 ++r->partyEdits;checkpointParty(r);
}
void scout(void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,ScoutReply reply){
 auto r=context();if(!r->valid(driver,uid)){++r->rejections;saomd::LotteryPointers rows;saomd::ScoutLocks locks;reply(rows,false,locks);return;}
 ++r->reads;
 if(!sao_request_original_scout_list(r->client,&reply,r->image,@{},r->tutorialLedger)){++r->rejections;saomd::LotteryPointers rows;saomd::ScoutLocks locks;reply(rows,false,locks);}
}
void promos(void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,saomd::BannerReply reply){
 auto r=context();if(!r->valid(driver,uid)){r->originalPromos(driver,prefix,key,uid,std::move(reply));return;}
 if(r->promoPending){saomd::BannerPointers empty;reply(empty,false);return;}
 r->promoPending=true;++r->promoReads;
 NSDictionary *owner=[[r->client existingPublicOwner:nil]copy];
 if(!sao_request_original_town_promos(r->client,&reply,r->image,^(NSArray *rows){
  if(!NSThread.isMainThread||!r->current()||!owner||![[r->client existingPublicOwner:nil]isEqual:owner]||![rows isKindOfClass:NSArray.class]||rows.count>16)return;
  std::vector<saomd::TownBannerRecord> next;for(NSDictionary *row in rows)
   next.push_back({[row[@"id"]unsignedIntValue],2,{0,0,0},[row[@"closed_at"]intValue]});
  // The service has already validated IDs, images, schedule and downloaded
  // hashes. Keep private values, not pointers owned by the original GameApi.
  r->promoCache=saomd::activeTownBannerCache(next,static_cast<std::int64_t>(NSDate.date.timeIntervalSince1970));r->promoCacheOwner=owner;
 },^(BOOL ok){r->promoPending=false;if(!ok)++r->promoFailures;})){
  r->promoPending=false;++r->promoFailures;saomd::BannerPointers empty;reply(empty,false);
 }
}
void draw(void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,const saomd::NativeValueMap &body,DrawReply reply){
 auto r=context();if(!r->valid(driver,uid)){r->originalDraw(driver,prefix,key,uid,body,std::move(reply));return;}
 auto held=std::make_shared<DrawReply>(std::move(reply));
 if(r->drawBusy||!r->scoutJournal||sao_gameplay_delivery_pending()){sao_fail_original_scout_draw(held.get(),r->image);return;}
 r->drawBusy=true;++r->drawRequests;r->drawPhase=@"verify-existing-resources";
 NSDictionary *owner=[r->client existingPublicOwner:nil];
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();auto user=saomd::scoutRead<const void *>(api,0x60);
 BOOL(^current)(void)=^BOOL{return r->valid(driver,uid)&&[[r->client existingPublicOwner:nil]isEqual:owner]&&saomd::scoutRead<const void *>(api,0x60)==user;};
 sao_prepare_scout_resources(^(BOOL ready){
  if(!ready||!current()){r->drawPhase=@"resource-preflight-failed";r->drawBusy=false;++r->drawFailures;sao_fail_original_scout_draw(held.get(),r->image);return;}
  BOOL(^resources)(NSDictionary *)=^BOOL(NSDictionary *selection){
   if(!current()||!sao_scout_resources_ready())return NO;
   auto master=reinterpret_cast<void *(*)()>(r->image+0x66409c)();if(!master)return NO;
   for(NSDictionary *entry in selection[@"pool"])if(!reinterpret_cast<void *(*)(void *,std::uint32_t)>(r->image+0x554c8)(master,[entry[@"characterId"]unsignedIntValue]))return NO;
   return YES;
  };
  r->drawPhase=@"transaction-or-recovery";
  SAOReply finished=^(NSDictionary *result,NSError *error){
    r->drawBusy=false;if(error){++r->drawFailures;r->drawPhase=@"failed-or-pending";}
    else{++r->drawDeliveries;r->drawPhase=@"delivered-and-checkpointed";}
  };
  if(sao_request_original_tutorial_scout(r->client,r->tutorialLedger,held.get(),r->image,current,resources,finished))return;
  if(sao_request_original_weapon_draw(r->client,held.get(),r->image,current,^BOOL{return current()&&sao_scout_resources_ready();},finished))return;
  if(!sao_request_original_scout_draw(r->client,r->scoutJournal,held.get(),r->image,@{},@[],current,resources,finished)){
    r->drawBusy=false;++r->drawFailures;r->drawPhase=@"unsupported-selection";sao_fail_original_scout_draw(held.get(),r->image);
  }
 });
}
void mission(void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,MissionReply reply){
 auto r=context();if(!r->valid(driver,uid)||!sao_request_original_mission_list(r->client,&reply,r->image)){++r->rejections;reply(nullptr,nullptr,nullptr,nullptr,false);return;}++r->reads;
}
void gift(void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,bool reset,GiftReply reply){
 auto r=context();
 // The iOS parameter is reset, NOT a page number. Until cursor pagination is
 // recovered, request page0 on every open; never guess a later server cursor.
 if(!r->valid(driver,uid)||!sao_request_original_gift_page(r->client,&reply,r->image,0)){++r->rejections;reply(nullptr,0,false,std::string(),-1);return;}++r->reads;
}
void claim(unsigned operation,void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,const saomd::NativeValueMap &body,ClaimReply reply){
 auto r=context();if(!r->valid(driver,uid)||sao_gameplay_delivery_pending()){++r->rejections;reply(nullptr,false,-1);return;}
 auto original=saomd::scoutRead<const void *>(&reply,24);auto table=original?saomd::scoutRead<std::uintptr_t>(original,0):0;
 NSString *kind=nil;bool all=operation==1;NSArray *ids=nil;
 if(operation==2&&table==r->image+0x11b9908){
  kind=@"gifts";auto first=saomd::scoutRead<std::uintptr_t>(original,0x10),last=saomd::scoutRead<std::uintptr_t>(original,0x18),cap=saomd::scoutRead<std::uintptr_t>(original,0x20);
  if(first&&first%4==0&&last>=first&&cap>=last&&(last-first)%4==0&&(last-first)/4<=100){NSMutableArray *values=[NSMutableArray array];for(auto p=first;p<last;p+=4)[values addObject:@(saomd::scoutRead<std::uint32_t>(reinterpret_cast<const void *>(p),0))];ids=values;all=values.count!=1;}
 }else if(operation<2){
  if(table==r->image+(all?0x11bb2c8:0x11bb1b8))kind=@"normal";
  if(table==r->image+(all?0x11bb4e8:0x11bb248))kind=@"daily";
  if(kind)ids=all?@[]:@[@(saomd::scoutRead<std::uint32_t>(original,0x10))];
 }
 // The existing receipt adapter performs durable intent, exact native readback,
 // no-replay recovery and ACK. No grant is generated by this dispatcher.
 if(!kind||!ids||!sao_request_original_claim(r->client,&reply,r->image,kind,ids,all,^BOOL{return r->valid(driver,uid);},nil)){++r->rejections;reply(nullptr,false,-1);return;}++r->mutations;
}
std::uint32_t selectedEvent(Runtime *r){
 auto state=reinterpret_cast<const unsigned char *(*)()>(r->image+0x10b3c)();
 return state?reinterpret_cast<std::uint32_t(*)(const void *)>(r->image+0x900c)(state+0x88):0;
}
void eventNotice(const void *event,const char *channel){
 auto r=context();
 auto call=gum_interceptor_get_current_invocation();
 auto site=reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(call))-r->image;
 // Original BoB Rules and ordinary Event Details each post either the
 // announcement or fallback event message. Use their selected event in both cases.
 switch(site){
  case 0x2c59b8: case 0x2c5a0c: // button_pvp_rule
  case 0x2ea12c: case 0x2ea180: // button_event_detail
  case 0x2ea86c: case 0x2ea8c0: // button_event_detail on alternate layouts
   if(NSThread.isMainThread&&r->current()&&sao_present_event_notice_page(selectedEvent(r),NO)){
    ++r->eventNoticeOpens;return;
   }
   break;
 }
 r->originalEventNotice(event,channel);
}
void bobRewards(void *panel,void *sender,unsigned touch){
 auto r=context();
 if(touch==2&&NSThread.isMainThread&&r->current()){
  auto event=selectedEvent(r);
  if((event==460101||event==460201||event==460301||event==460401)&&sao_present_event_notice_page(event,YES)){
   reinterpret_cast<void(*)(void *,void *,unsigned,unsigned)>(r->image+0x2c6ec0)(panel,sender,touch,1);
   ++r->bobRewardOpens;return;
  }
 }
 r->originalBoBRewards(panel,sender,touch);
}
void one(void *d,const std::string &p,const std::string &k,std::uint64_t u,const saomd::NativeValueMap &b,ClaimReply c){claim(0,d,p,k,u,b,std::move(c));}
void all(void *d,const std::string &p,const std::string &k,std::uint64_t u,const saomd::NativeValueMap &b,ClaimReply c){claim(1,d,p,k,u,b,std::move(c));}
void gifts(void *d,const std::string &p,const std::string &k,std::uint64_t u,const saomd::NativeValueMap &b,ClaimReply c){claim(2,d,p,k,u,b,std::move(c));}
}
extern "C" void *sao_install_account_menu_runtime(void *interceptor,std::uintptr_t image,SAOBackendClient *client,BOOL(^current)(void),SAOStartupLedger *ledger){
 if(installed)return installed;if(!interceptor||!image||!client||!current||!NSThread.isMainThread||!current())return nullptr;
 auto r=new Runtime;r->gum=static_cast<GumInterceptor *>(interceptor);r->image=image;r->client=client;r->current=[current copy];r->tutorialLedger=ledger;
 auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();if(!api||!r->inventory(api,true)){delete r;return nullptr;}
 NSURL *support=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
 r->scoutJournal=[[SAOScoutNativeJournal alloc]initWithDirectory:[support URLByAppendingPathComponent:@"SAOMDOnline/scout-native-v1"]];
 std::array<void *,14> replacements{reinterpret_cast<void *>(scout),reinterpret_cast<void *>(mission),reinterpret_cast<void *>(gift),reinterpret_cast<void *>(one),reinterpret_cast<void *>(all),reinterpret_cast<void *>(gifts),reinterpret_cast<void *>(party),reinterpret_cast<void *>(release),reinterpret_cast<void *>(partyRead),reinterpret_cast<void *>(combinedRead),reinterpret_cast<void *>(sceneAvailable),reinterpret_cast<void *>(notice),reinterpret_cast<void *>(draw),reinterpret_cast<void *>(promos)};
 GumReplaceOptions options{};options.replacement_data=r;bool ok=true;
 gum_interceptor_begin_transaction(r->gum);
 for(unsigned i=0;i<sites.size();++i){gpointer original=nullptr;auto result=gum_interceptor_replace(r->gum,reinterpret_cast<void *>(image+sites[i]),replacements[i],&original,&options);r->hooks[i]=result==GUM_REPLACE_OK&&original;ok=ok&&r->hooks[i];
  if(i==0)r->scout=reinterpret_cast<Read<ScoutReply>>(original);else if(i==1)r->mission=reinterpret_cast<Read<MissionReply>>(original);else if(i==2)r->gift=reinterpret_cast<GiftRead>(original);else if(i<6)r->claims[i-3]=reinterpret_cast<Claim>(original);else if(i==6)r->party=reinterpret_cast<PartySelect>(original);else if(i==7)r->release=reinterpret_cast<Release>(original);else if(i==8)r->partyRead=reinterpret_cast<PartyRead>(original);else if(i==9)r->combinedRead=reinterpret_cast<CombinedRead>(original);else if(i==10)r->sceneAvailable=reinterpret_cast<SceneAvailable>(original);else if(i==11)r->notice=reinterpret_cast<void(*)(void *)>(original);else if(i==12)r->originalDraw=reinterpret_cast<Draw>(original);else r->originalPromos=reinterpret_cast<Read<saomd::BannerReply>>(original);
 }
 const std::array<std::uintptr_t,3> footerSites{0xf8d08,0x4fbdb0,0xfb334};
 for(unsigned i=0;i<footerSites.size()&&ok;++i){
  r->footerTags[i]={r,i==0};r->footerListeners[i]=i==2?gum_make_call_listener(observeFooterTouch,nullptr,r,nullptr):gum_make_call_listener(enterFooter,leaveFooter,&r->footerTags[i],nullptr);
  ok=r->footerListeners[i]&&gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+footerSites[i]),r->footerListeners[i],nullptr)==GUM_ATTACH_OK;
 }
 if(ok){r->bannerListener=gum_make_call_listener(enterBanner,leaveBanner,r,nullptr);ok=r->bannerListener&&gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+0x61377c),r->bannerListener,nullptr)==GUM_ATTACH_OK;}
 if(ok){r->bannerLookupListener=gum_make_call_listener(enterBannerLookup,leaveBannerLookup,r,nullptr);ok=r->bannerLookupListener&&gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+0x4383a4),r->bannerLookupListener,nullptr)==GUM_ATTACH_OK;}
 if(ok){
  r->partyUIListener=gum_make_call_listener(enterPartyUI,leavePartyUI,r,nullptr);
  r->partyCardListener=gum_make_call_listener(enterPartyCard,leavePartyCard,r,nullptr);
  gpointer edit=nullptr;
  auto editSite=reinterpret_cast<void *>(image+0x1d854c);
  auto uiSite=reinterpret_cast<void *>(image+0x175b68);
  auto cardSite=reinterpret_cast<void *>(image+0x748890);
  bool write=gum_interceptor_replace(r->gum,editSite,reinterpret_cast<void *>(partyEdit),&edit,&options)==GUM_REPLACE_OK;
  bool ui=r->partyUIListener&&gum_interceptor_attach(r->gum,uiSite,r->partyUIListener,nullptr)==GUM_ATTACH_OK;
  bool card=r->partyCardListener&&gum_interceptor_attach(r->gum,cardSite,r->partyCardListener,nullptr)==GUM_ATTACH_OK;
  if(write&&edit&&ui&&card)r->originalPartyEdit=reinterpret_cast<PartySelect>(edit);
  else {
   if(write)gum_interceptor_revert(r->gum,editSite);
   if(ui)gum_interceptor_detach(r->gum,r->partyUIListener);
   if(card)gum_interceptor_detach(r->gum,r->partyCardListener);
  }
 }
 if(ok){
  gpointer read=nullptr,write=nullptr;
  bool listOK=gum_interceptor_replace(r->gum,reinterpret_cast<void *>(image+0x1dfeb0),reinterpret_cast<void *>(exchangeList),&read,&options)==GUM_REPLACE_OK&&read;
  bool writeOK=gum_interceptor_replace(r->gum,reinterpret_cast<void *>(image+0x1dfebc),reinterpret_cast<void *>(exchangeWrite),&write,&options)==GUM_REPLACE_OK&&write;
  if(listOK&&writeOK){r->originalExchangeList=reinterpret_cast<ExchangeRead>(read);r->originalExchangeWrite=reinterpret_cast<ExchangeWrite>(write);}
  else {
   if(listOK)gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+0x1dfeb0));
   if(writeOK)gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+0x1dfebc));
  }
 }
 if(ok){
  const std::array<std::uintptr_t,2> shopSites{0x4eaba4,0x41452c};
  const std::array<void *,2> callbacks{reinterpret_cast<void *>(shopRestore),reinterpret_cast<void *>(shopPurchase)};
  std::array<gpointer,2> original{};
  unsigned installedCount=0;
  for(unsigned i=0;i<shopSites.size();++i){
   if(gum_interceptor_replace(r->gum,reinterpret_cast<void *>(image+shopSites[i]),callbacks[i],&original[i],&options)!=GUM_REPLACE_OK)break;
   ++installedCount;
   if(!original[i])break;
  }
  if(installedCount==shopSites.size()&&original.back()){
   r->originalShopRestore=reinterpret_cast<decltype(r->originalShopRestore)>(original[0]);
   r->originalShopPurchase=reinterpret_cast<decltype(r->originalShopPurchase)>(original[1]);
  }else{
   while(installedCount)gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+shopSites[--installedCount]));
   ++r->shopFailures;
  }
 }
 if(ok){
  gpointer dispatch=nullptr,rewards=nullptr;
  auto eventSite=reinterpret_cast<void *>(image+0xd2d8);
  auto rewardSite=reinterpret_cast<void *>(image+0x2c5a68);
  if(gum_interceptor_replace(r->gum,eventSite,reinterpret_cast<void *>(eventNotice),&dispatch,&options)==GUM_REPLACE_OK){
   if(dispatch)r->originalEventNotice=reinterpret_cast<Runtime::EventNotice>(dispatch);
   else gum_interceptor_revert(r->gum,eventSite);
  }
  if(gum_interceptor_replace(r->gum,rewardSite,reinterpret_cast<void *>(bobRewards),&rewards,&options)==GUM_REPLACE_OK){
   if(rewards)r->originalBoBRewards=reinterpret_cast<Runtime::BoBRewards>(rewards);
   else gum_interceptor_revert(r->gum,rewardSite);
  }
 }
 if(!ok&&r->bannerLookupListener)gum_interceptor_detach(r->gum,r->bannerLookupListener);
 if(!ok&&r->bannerListener)gum_interceptor_detach(r->gum,r->bannerListener);
 if(!ok)for(auto listener:r->footerListeners)if(listener)gum_interceptor_detach(r->gum,listener);
 if(!ok)for(unsigned i=0;i<sites.size();++i)if(r->hooks[i])gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+sites[i]));
 gum_interceptor_end_transaction(r->gum);if(!ok){for(auto listener:r->footerListeners)if(listener)g_object_unref(listener);if(r->bannerListener)g_object_unref(r->bannerListener);if(r->bannerLookupListener)g_object_unref(r->bannerLookupListener);delete r;return nullptr;}installed=r;r->gameplay=sao_install_gameplay_runtime(interceptor,image,client,current);r->skill=sao_install_skill_runtime(interceptor,image,client,current);r->quests=sao_install_quest_progress_runtime(interceptor,image,client,current);r->rank=sao_install_quest_rank_runtime(interceptor,image,client,current);dispatch_async(dispatch_get_main_queue(),^{r->refreshTownPromos();});return r;
}
extern "C" BOOL sao_account_menu_adopt_verified_roster(void *value){
 auto r=static_cast<Runtime *>(value);if(!r||r!=installed||!NSThread.isMainThread||!r->current())return NO;
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();return api&&r->inventory(api,true);
}
extern "C" NSDictionary *sao_account_menu_runtime_status(void *value){
 auto r=static_cast<Runtime *>(value);if(!r)return @{@"active":@NO};
 NSMutableDictionary *state=[@{@"active":@YES,@"hooks":@19,@"notice_opens":@(r->noticeOpens),@"notice_failures":@(r->noticeFailures),@"footer_touch_ends":@(r->footerTouchEnds),@"footer_refreshes":@(r->footerRefreshes),@"footer_entries_restored":@(r->footerEntries),@"footer_rejections":@(r->footerRejections),@"party_reads":@(r->partyReads),@"inventory_reads":@(r->inventoryReads),@"inventory_rejections":@(r->inventoryRejections),@"party_requests":@(r->partyRequests),@"party_acknowledgements":@(r->partyAcknowledgements),@"feature_checks":@(r->releaseChecks),@"owned_feature_checks":@(r->ownedFeatureChecks),@"reads":@(r->reads),@"claim_requests":@(r->mutations),@"rejections":@(r->rejections),@"draw_hook_active":@(r->hooks[12]),@"draw_phase":r->drawPhase,@"draw_requests":@(r->drawRequests),@"draw_deliveries":@(r->drawDeliveries),@"draw_failures":@(r->drawFailures),@"shop_hook_active":@NO}mutableCopy];
 state[@"party_growth_ui"]=@{@"active":@(r->originalPartyEdit!=nullptr),@"added_formations":@(r->partiesAdded),
  @"saved_edits":@(r->partyEdits),@"checkpoint_failures":@(r->partyCheckpointFailures),@"enhance_buttons":@(r->enhanceButtons),
  @"assist_flags_restored":@(r->assistFlagsRestored),@"assist_eligibility_failures":@(r->assistEligibilityFailures),
  @"attribute_buttons":@(r->attributeButtons)};
 state[@"town_scout_routed_clicks"]=@(r->routedClicks);state[@"town_scout_route_hook"]=@(r->bannerLookupListener!=nullptr);
 state[@"town_promo_reads"]=@(r->promoReads);state[@"town_promo_failures"]=@(r->promoFailures);state[@"town_promo_pending"]=@(r->promoPending);
 state[@"town_banner_snapshots"]=@(r->bannerSnapshots.size());state[@"town_banner_snapshot_copies"]=@(r->bannerSnapshotCopies);state[@"town_banner_snapshot_failures"]=@(r->bannerSnapshotFailures);
 state[@"town_banner_cache_uses"]=@(r->bannerCacheUses);state[@"town_banner_empty_inputs"]=@(r->bannerEmptyInputs);state[@"town_banner_last_input_count"]=@(r->bannerLastInputCount);state[@"town_banner_last_display_count"]=@(r->bannerLastDisplayCount);
 state[@"story_progress_reads"]=@(r->storyReads);state[@"story_progress_failures"]=@(r->storyFailures);
 state[@"shop_hook_active"]=@(r->originalShopRestore&&r->originalShopPurchase);state[@"native_shop_restores"]=@(r->shopRestores);state[@"native_shop_lists"]=@(r->shopLists);state[@"native_shop_visible_rows"]=@(r->shopRows);state[@"native_shop_checkouts"]=@(r->shopCheckouts);state[@"shop_entries_restored"]=@(r->shopEntries);state[@"shop_opens"]=@(r->shopOpens);state[@"shop_failures"]=@(r->shopFailures);state[@"shop_wallet_refreshes"]=@(r->walletRefreshes);
 state[@"exchange_shop_hook_active"]=@(r->originalExchangeList&&r->originalExchangeWrite);
 state[@"exchange_shop_lists"]=@(r->exchangeLists);state[@"exchange_shop_writes"]=@(r->exchangeWrites);state[@"exchange_shop_failures"]=@(r->exchangeFailures);
 state[@"quest_progress"]=sao_quest_progress_runtime_status(r->quests);
 state[@"quest_rank"]=sao_quest_rank_runtime_status(r->rank);
 state[@"gameplay"]=sao_gameplay_runtime_status(r->gameplay);state[@"skills"]=sao_skill_runtime_status(nullptr);
 if(NSThread.isMainThread)state[@"scout_list"]=sao_scout_list_status();
 state[@"story_progress_verified"]=@(r->storyProgress!=nil);state[@"story_progress_pending"]=@(r->storyPending);
 if(r->storyProgress){state[@"mission_unlocked_by_saved_progress"]=r->storyProgress[@"missionUnlocked"];state[@"saved_story_clear_count"]=@([r->storyProgress[@"clearedQuestIds"]count]);}
 if(NSThread.isMainThread&&r->current()){
  // Read an existing singleton only. The getter would create one and alter
  // lifecycle merely by exporting diagnostics.
  auto network=saomd::scoutRead<const void *>(reinterpret_cast<const void *>(r->image),0x1557f30);
  if(network&&saomd::scoutRead<std::uintptr_t>(network,0)==r->image+0x1193bf8)state[@"native_coop_state"]=@(saomd::scoutRead<std::uint8_t>(network,0x298));
  NSMutableDictionary *locks=[NSMutableDictionary dictionary];for(unsigned id=1;id<=18;++id)locks[[NSString stringWithFormat:@"%u",id]]=@(reinterpret_cast<bool(*)(std::uint32_t)>(r->image+0x4fd890)(id));state[@"native_function_locks"]=locks;
  auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();auto user=saomd::scoutRead<const void *>(api,0x60);
  if(user)state[@"party_capacity"]=@(reinterpret_cast<std::int32_t(*)(const void *)>(r->image+0xcc74)(static_cast<const unsigned char *>(user)+0x68));
 }
 NSMutableDictionary *touches=[NSMutableDictionary dictionary];for(auto row:r->footerTouchTags)touches[[NSString stringWithFormat:@"%d",row.first]]=@(row.second);state[@"footer_touch_tags"]=touches;
 NSMutableDictionary *availability=[NSMutableDictionary dictionary];for(const auto &entry:r->scenes)availability[[NSString stringWithFormat:@"%u",entry.first]]=@(entry.second);state[@"scene_availability"]=availability;
 NSMutableDictionary *releases=[NSMutableDictionary dictionary];for(const auto &entry:r->releaseResults)releases[[NSString stringWithFormat:@"%u",entry.first]]=@(entry.second);state[@"release_availability"]=releases;
 return state;
}
