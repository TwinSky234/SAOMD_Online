#include "AccountMenuRuntime.h"
#include "OwnedMenuPolicy.hpp"
#include "OwnedFooterUI.hpp"
#include "PublicNoticePage.h"
#include "FreeShopPage.h"
#include "DiamondShopProducts.hpp"
#include "NativeJSON.hpp"
#include "NativeFormationData.hpp"
#include "NativeProfileSnapshot.hpp"
#include "TutorialScoutScreens.hpp"
#import "../backend/SAOProfileResumeCheckpoint.h"
#include "WalletRefreshEpoch.hpp"
#include "QuestProgressRuntime.h"
#include "QuestRankRuntime.h"
#include "PhotonRuntime.h"
#include "QuestRankData.hpp"
#include "GameplayRuntime.h"
#include "ItemExchangeOffer.hpp"
#include "SkillRuntime.h"
#include "StartupRuntime.h"
#include "NativeFormation.hpp"
#include "TutorialProfileReset.hpp"
#include "NativeTitles.hpp"
#include "NativeUserInfo.hpp"
#include "NativeEquipment.hpp"
#include "NativeSocialRoutes.hpp"
#include "NativeCallback.hpp"
#include "CharacterHydrationState.hpp"
#include <algorithm>
#include <iterator>
#include <map>
#include "ScoutListDelivery.hpp"
#include "MissionDelivery.hpp"
#include "GiftDelivery.hpp"
#include "ClaimService.h"
#import "../backend/SAORequestContract.h"
#include "ScoutRoster.hpp"
#include "MedalScoutData.hpp"
#include "ScoutDrawService.hpp"
#include "WeaponScoutService.hpp"
#include "RecordCrystalSelection.hpp"
NSDictionary *SAOShownRecordCrystalQuote(NSString *owner,std::uint32_t banner);
#include "TownPromoDelivery.hpp"
#include "TownPromoData.hpp"
#include "TownScoutRoute.hpp"
#include "TownBannerSnapshot.hpp"
#include "TownWalking.hpp"
#include "TownSeason.hpp"
extern "C" bool sao_request_original_town_promos(SAOBackendClient *,const void *,std::uintptr_t,void(^)(NSArray *),void(^)(BOOL)) noexcept;
#include "ScoutDrawDelivery.hpp"
#include <memory>
#include <type_traits>
#include "ExternalAssetRuntime.h"
#include "frida-gum.h"
#include <functional>
#include <array>
#import <UIKit/UIKit.h>
#import <CoreText/CoreText.h>
#include "UnderworldStory.inc"
extern "C" bool sao_request_original_scout_list(SAOBackendClient *,const void *,std::uintptr_t,NSDictionary *,SAOStartupLedger *,std::uint32_t,bool) noexcept;
extern "C" BOOL sao_ordinary_scout_catalog_ready();
extern "C" NSDictionary *sao_scout_list_status();
extern "C" BOOL sao_open_scout_details(std::uint32_t id);
extern "C" bool sao_request_original_mission_list(SAOBackendClient *,const void *,std::uintptr_t) noexcept;
extern "C" bool sao_request_original_gift_page(SAOBackendClient *,const void *,std::uintptr_t,std::int32_t) noexcept;

static UIFont *townShortcutFont(CGFloat size){
 static dispatch_once_t once;
 dispatch_once(&once,^{
  NSURL *url=[NSBundle.mainBundle URLForResource:@"SAOFont-Medium_v1" withExtension:@"ttf" subdirectory:@"en/fonts"];
  if(url)CTFontManagerRegisterFontsForURL((__bridge CFURLRef)url,kCTFontManagerScopeProcess,nullptr);
 });
 return [UIFont fontWithName:@"SAOFont-Medium" size:size]?:[UIFont systemFontOfSize:size weight:UIFontWeightSemibold];
}

@interface SAOTownShortcutPanel : UIView
- (instancetype)initWithTitle:(NSString *)title artwork:(UIImage *)artwork glyph:(NSString *)glyph
                   actionText:(NSString *)actionText handler:(void (^)(void))handler;
- (void)addUnderworldAction:(void (^)(void))handler;
@end

@implementation SAOTownShortcutPanel {
 UIView *_heading;
 UILabel *_title;
 UIImageView *_artwork;
 UIButton *_enter;
 UIButton *_underworld;
}
- (instancetype)initWithTitle:(NSString *)title artwork:(UIImage *)artwork glyph:(NSString *)glyph
                   actionText:(NSString *)actionText handler:(void (^)(void))handler {
 self=[super initWithFrame:CGRectZero];
 if(!self)return nil;
 self.opaque=NO;
 self.backgroundColor=UIColor.clearColor;
 _heading=[[UIView alloc]initWithFrame:CGRectZero];
 _heading.backgroundColor=[UIColor colorWithRed:.30 green:.23 blue:.14 alpha:.85];
 _heading.layer.cornerRadius=4;
 _heading.clipsToBounds=YES;
 [self addSubview:_heading];
 _title=[[UILabel alloc]initWithFrame:CGRectZero];
 _title.text=title;
 _title.textColor=UIColor.whiteColor;
 _title.font=townShortcutFont(25);
 _title.adjustsFontSizeToFitWidth=YES;
 _title.minimumScaleFactor=.65;
 _title.textAlignment=NSTextAlignmentCenter;
 _title.shadowColor=[UIColor colorWithWhite:0 alpha:.75];
 _title.shadowOffset=CGSizeMake(0,1);
 [_heading addSubview:_title];
 _artwork=[[UIImageView alloc]initWithImage:artwork?:[UIImage systemImageNamed:glyph]];
 _artwork.contentMode=UIViewContentModeScaleAspectFit;
 _artwork.tintColor=[UIColor colorWithRed:1 green:.88 blue:.63 alpha:1];
 _artwork.clipsToBounds=YES;
 [_heading addSubview:_artwork];
 _enter=[UIButton buttonWithType:UIButtonTypeCustom];
 UIImage *normal=[UIImage imageNamed:@"SAOMDTownShortcutNormal"];
 UIImage *pressed=[UIImage imageNamed:@"SAOMDTownShortcutPressed"];
 if(normal&&pressed){
  const UIEdgeInsets caps=UIEdgeInsetsMake(39,42,39,42);
  [_enter setBackgroundImage:[normal resizableImageWithCapInsets:caps] forState:UIControlStateNormal];
  [_enter setBackgroundImage:[pressed resizableImageWithCapInsets:caps] forState:UIControlStateHighlighted];
 }else{
  _enter.backgroundColor=[UIColor colorWithRed:.09 green:.52 blue:.84 alpha:1];
  _enter.layer.cornerRadius=22;
 }
 [_enter setTitle:actionText forState:UIControlStateNormal];
 [_enter setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
 _enter.titleLabel.font=townShortcutFont(22);
 [_enter addAction:[UIAction actionWithHandler:^(__kindof UIAction *action){
  handler();
 }] forControlEvents:UIControlEventTouchUpInside];
 _enter.accessibilityLabel=[NSString stringWithFormat:@"%@ %@",actionText,title];
 [self addSubview:_enter];
 return self;
}
- (void)addUnderworldAction:(void (^)(void))handler {
 _underworld=[UIButton buttonWithType:UIButtonTypeSystem];
 [_underworld setTitle:@"Underworld" forState:UIControlStateNormal];
 [_underworld setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
 _underworld.titleLabel.font=townShortcutFont(20);
 _underworld.titleLabel.adjustsFontSizeToFitWidth=YES;
 _underworld.titleLabel.minimumScaleFactor=.75;
 _underworld.backgroundColor=[UIColor colorWithRed:.17 green:.20 blue:.32 alpha:.96];
 _underworld.layer.cornerRadius=17;
 [_underworld addAction:[UIAction actionWithHandler:^(__kindof UIAction *action){handler();}]
    forControlEvents:UIControlEventTouchUpInside];
 [self addSubview:_underworld];
}
- (void)layoutSubviews {
 [super layoutSubviews];
 const CGFloat width=CGRectGetWidth(self.bounds),height=CGRectGetHeight(self.bounds);
 const CGFloat headingWidth=MIN(220,round(width*.46)),headingHeight=round(height*.35);
 const CGFloat artworkWidth=round(headingWidth*.36);
 _heading.frame=CGRectMake(round((width-headingWidth)*.5),round(height*.12),headingWidth,headingHeight);
 _title.frame=CGRectMake(5,0,headingWidth-artworkWidth-7,headingHeight);
 _artwork.frame=CGRectMake(headingWidth-artworkWidth,0,artworkWidth,headingHeight);
 const CGFloat buttonWidth=MIN(200,round(width*.39));
 const CGFloat y=round(height*.56),buttonHeight=MAX(44,round(height*.35));
 if(_underworld){
  constexpr CGFloat spacing=10;
  const CGFloat start=round((width-buttonWidth*2-spacing)*.5);
  _enter.frame=CGRectMake(start,y,buttonWidth,buttonHeight);
  _underworld.frame=CGRectMake(start+buttonWidth+spacing,y,buttonWidth,buttonHeight);
 }else _enter.frame=CGRectMake(round((width-buttonWidth)*.5),y,buttonWidth,buttonHeight);
}
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
 // Walking and all other Town controls keep receiving touches around the button.
 return CGRectContainsPoint(_enter.frame,point)||(_underworld&&CGRectContainsPoint(_underworld.frame,point));
}
- (void)drawRect:(CGRect)rect {
 CGContextRef context=UIGraphicsGetCurrentContext();
 const CGFloat width=CGRectGetWidth(self.bounds),height=CGRectGetHeight(self.bounds);
 UIBezierPath *frame=[UIBezierPath bezierPath];
 [frame moveToPoint:CGPointMake(1,1)];
 [frame addLineToPoint:CGPointMake(width-46,1)];
 [frame addLineToPoint:CGPointMake(width-30,14)];
 [frame addLineToPoint:CGPointMake(width-1,14)];
 [frame addLineToPoint:CGPointMake(width-1,height-1)];
 [frame addLineToPoint:CGPointMake(31,height-1)];
 [frame addLineToPoint:CGPointMake(15,height-14)];
 [frame addLineToPoint:CGPointMake(1,height-14)];
 [frame closePath];
 CGContextSaveGState(context);
 [frame addClip];
 NSArray *colors=@[
  (__bridge id)[UIColor colorWithRed:.87 green:.93 blue:.96 alpha:.84].CGColor,
  (__bridge id)[UIColor colorWithRed:.54 green:.64 blue:.70 alpha:.68].CGColor,
  (__bridge id)[UIColor colorWithRed:.68 green:.79 blue:.84 alpha:.78].CGColor
 ];
 CGGradientRef gradient=CGGradientCreateWithColors(nullptr,(__bridge CFArrayRef)colors,nullptr);
 if(gradient){
  CGContextDrawLinearGradient(context,gradient,CGPointZero,CGPointMake(0,height),0);
  CGGradientRelease(gradient);
 }
 CGContextRestoreGState(context);
 [[UIColor colorWithRed:.90 green:.98 blue:1 alpha:.95]setStroke];
 frame.lineWidth=2;
 [frame stroke];
}
@end

extern "C" void sao_record_bridge_diagnostics(void);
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
using CurrentUserReply=std::function<void(void *,bool,const std::string &)>;
void fetchCurrentUser(void *,const std::string &,const std::string &,std::uint64_t,CurrentUserReply,bool);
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
using EventExchangeRead=void(*)(void *,const std::string &,const std::string &,std::uint64_t,
 const saomd::NativeValueMap &,ExchangeListReply,bool);
using ExchangeWrite=void(*)(void *,const std::string &,const std::string &,std::uint64_t,const saomd::NativeValueMap &,ExchangeReply,bool);
constexpr uint32_t chaosDrakeEvent=412301;
constexpr unsigned eventExchangeSlot=139;
constexpr uintptr_t eventExchangeOffline=0x1dfeb8;
constexpr uint32_t firstNativeMarketOffer=1500000000;
void eventExchangeList(void *,const std::string &,const std::string &,std::uint64_t,
 const saomd::NativeValueMap &,ExchangeListReply,bool);
void guildOrExchangeWrite(void *,const std::string &,const std::string &,std::uint64_t,
 const saomd::NativeValueMap &,ExchangeReply,bool);
using DungeonResetReply=std::function<void(bool,const std::string &,std::int32_t)>;
void resetGuildDungeon(void *,const std::string &,const std::string &,std::uint64_t,
 const saomd::NativeValueMap &,DungeonResetReply);
void guardedEquipmentUpdate(void *,const std::string &,const std::string &,std::uint64_t,
 const saomd::NativeValueMap &,PartyReply);
struct ExchangeListParser {
 void *unusedVTable=nullptr;
 ExchangeListReply completion;
 bool connecting=false;
};
static_assert(offsetof(ExchangeListParser,connecting)==0x28);
struct Runtime;
void presentCastleInvite(Runtime *r,NSArray *invites);
struct FooterTag {Runtime *runtime;bool init;};
struct FooterCall {void *object;};
struct BannerCall {void *object;unsigned layout;saomd::BannerPointers *snapshot;};
struct BannerLookupCall {std::uint32_t id;bool eligible;};
struct CastleInviteLoad {
 void *popup;
 std::uint32_t event;
 NSDictionary *__strong room;
 void (*release)(void *);
 CastleInviteLoad(void *popup,std::uint32_t event,NSDictionary *room,std::uintptr_t image)
  :popup(popup),event(event),room(room),release(reinterpret_cast<void(*)(void *)>(image+0xb6a9b4)){
  reinterpret_cast<void(*)(void *)>(image+0xb6a9a4)(popup);
 }
 ~CastleInviteLoad(){release(popup);}
};
struct Runtime {
 GumInterceptor *gum;std::uintptr_t image;SAOBackendClient *__strong client;SAOStartupLedger *__strong tutorialLedger;BOOL(^__strong current)(void);
 using EventNotice=void(*)(const void *,const char *);
 using BoBRewards=void(*)(void *,void *,unsigned);
 BoBRewards originalBoBRewards=nullptr;
 unsigned eventNoticeOpens=0,bobRewardOpens=0,epMarketOpens=0;
 std::uint32_t pendingScoutEvent=0,activeScoutEvent=0;
 bool activeRecordCrystalScout=false;
 NSTimeInterval scoutEventDeadline=0;
 void (*notice)(void *)=nullptr;unsigned noticeOpens=0,noticeFailures=0,footerTouchEnds=0;std::map<int,unsigned> footerTouchTags;
 void (*originalScoutDetails)(void *,void *,const int *)=nullptr;
 void (*originalScoutCrystalButton)(void *,void *,const int *)=nullptr;
 void (*originalScoutLayout)(void *)=nullptr;
 void *recordCrystalScoutUI=nullptr;
 unsigned recordCrystalScoutLayouts=0,recordCrystalScoutMissingWidget=0,recordCrystalScoutBindings=0;
 unsigned recordCrystalScoutOpens=0,recordCrystalScoutFailures=0;
 void (*originalScoutFeatured)(void *,std::uint32_t)=nullptr;
 void (*originalCostumeResult)(void *,const bool *,const int *)=nullptr;
 unsigned costumeSaves=0,trialButtons=0;
 ExchangeRead originalExchangeList=nullptr;
 ExchangeWrite originalExchangeWrite=nullptr;
 void (*originalPopulateEpMarket)(void *)=nullptr;
 NSDictionary *__strong epMarketCatalog=nil;
 NSDictionary *__strong epMarketOwner=nil;
 NSDictionary<NSNumber *,NSDictionary *> *__strong epMarketOffers=nil;
 unsigned epMarketReadGeneration=0;
 bool epMarketRedeeming=false;
 unsigned epMarketReads=0,epMarketWrites=0,epMarketFailures=0;
 unsigned exchangeLists=0,exchangeWrites=0,exchangeFailures=0;
 Read<ScoutReply> scout=nullptr;Read<MissionReply> mission=nullptr;GiftRead gift=nullptr;
 Read<SAORecordCrystalSelectionReply> originalRecordCrystalSelection=nullptr;
 unsigned recordCrystalSelectionLoads=0,recordCrystalSelectionFailures=0;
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
 void (*originalFloorRewardButton)(void *,void *,unsigned)=nullptr;
 unsigned floorPartyRequests=0,floorPartyEdits=0,soloFloorRewardOpens=0;
 std::map<std::uint32_t,std::uint32_t> characterIDs,equipmentIDs;std::map<std::uint32_t,bool> scenes;
 unsigned partyReads=0,inventoryReads=0,inventoryRejections=0,ownedFeatureChecks=0;
 unsigned tutorialPartyRestores=0,partyTransitionRetries=0;
 unsigned preservedTutorialProfiles=0;
 void (*originalProfileReset)(void *)=nullptr;
 NSString *__strong partyReadPhase=@"idle";
 void *partyInventoryReadApi=nullptr;
 NSDictionary *__strong partyProfileOwner;
 NSString *__strong partyProfileEnrollment;
 uint64_t partyProfileUid=0;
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
 std::array<GumInvocationListener *,2> townListeners{};
 std::array<GumInvocationListener *,4> profileListeners{};
 saomd::TownWalking townWalking;
 void *townScene=nullptr,*townFooter=nullptr;
 bool townLandmarkLayout=false,townChatConnected=false;
 std::uint64_t townPromptSerial=0;
 SAOTownShortcutPanel *__strong townPrompt=nil;
 NSTimer *__strong townPromptTimer=nil;
 saomd::TownShortcut townPromptShortcut=saomd::TownShortcut::none;
 CFAbsoluteTime townLastSample=0;
 unsigned townChatEnables=0,townChatTaps=0;
 unsigned townChatMessages=0,townChatRejected=0,townPrompts=0,townPromptDismissals=0,townTitleUpdates=0;
 unsigned townChatMissionSaved=0,townChatMissionFailed=0;
 void *townTitleNode=nullptr;
 std::uint32_t townTitleID=0;
 NSDictionary *__strong townTitleRenderer=nil;
 unsigned townFrames=0,townFooters=0,townWalkSamples=0,townLayout=0;
 unsigned profileButtonsEnabled=0,profileEditorOpens=0;
 using SocialTransport=void(*)(int,const void *,std::uint64_t,const std::string &,const saomd::NativeValueMap &,
                               const void *,const void *,int);
 SocialTransport originalSocialTransport=nullptr;
 using UpdateMaterial=void(*)(void *,std::uint32_t,std::int32_t);
 UpdateMaterial originalUpdateMaterial=nullptr;
 bool applyingGuildUpgrade=false;
 std::array<std::uintptr_t,saomd::driverTableSize+2> socialDriver{};
 unsigned socialDriverBindings=0,socialRequests=0,socialFailures=0,currentUserCacheReplies=0;
 void (*originalCastleInviteOpen)(void *)=nullptr;
 void (*originalCastleInviteGuildEvent)(void *,const void *)=nullptr;
 std::shared_ptr<CastleInviteLoad> castleInvite;
 bool openingCastleInvite=false;
 unsigned castleInviteOpens=0,castleInviteLists=0,castleInviteFailures=0;
 void (*originalTownDailyBonus)(void *)=nullptr;
 std::shared_ptr<void> dailyBonusScene;
 void *projectedDailyBonus=nullptr;
 NSTimeInterval dailyBonusCheckedUntil=0;
 std::uint64_t dailyBonusUID=0;
 unsigned dailyBonusChecks=0,dailyBonusPresentations=0,dailyBonusFailures=0;
 bool guildStatePending=false,guildButtonVisible=false;
 std::uint64_t guildStateGeneration=0;
 CFAbsoluteTime guildStateReadAt=0;
 NSDictionary *__strong guildStateOwner=nil;
 using TitleAction=void(*)(void *,std::uint32_t,std::uint32_t,std::uint32_t);
 std::array<TitleAction,2> originalTitles{};
 using SendComment=void(*)(void *,unsigned,unsigned,std::uint64_t,const std::string &,bool,unsigned);
 SendComment originalSendComment=nullptr;
 bool displayTitlePending=false;
 unsigned displayTitlesSaved=0,displayTitleLabels=0;
 std::array<unsigned,5> townShortcuts{};
 std::array<bool,14> hooks{};unsigned reads=0,mutations=0,rejections=0,partyRequests=0,partyAcknowledgements=0,releaseChecks=0;
 NSDictionary *__strong storyProgress=nil,*__strong storyOwner=nil;
 bool storyPending=false;CFAbsoluteTime storyReadAt=0;unsigned storyReads=0,storyFailures=0;
 bool guildUnlocked() const {
  return storyProgress&&[storyOwner isEqual:[client existingPublicOwner:nil]]&&
    [storyProgress[@"clearedQuestIds"] containsObject:@1002008];
 }
 void bindSocialDriver(){
  if(!originalSocialTransport||!current())return;
  auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();
  auto driver=api?saomd::scoutRead<void *>(api,0x10):nullptr;
  auto table=driver?saomd::scoutRead<const std::uintptr_t *>(driver,0):nullptr;
  if(reinterpret_cast<std::uintptr_t>(table)!=image+saomd::offlineDriverTable)return;
  if(table[17]!=image+0x1d6550||table[28]!=image+0x1d8e88||table[114]!=image+0x1dfca0)return;
  for(const auto &route:saomd::socialRoutes)
   if(table[route.slot]!=image+route.offlineMethod)return;
  // Retain both Itanium RTTI words and every unmodified slot. Each selected
  // method now builds its original HTTP closure with the original signature.
  std::copy_n(table-2,socialDriver.size(),socialDriver.begin());
  for(const auto &route:saomd::socialRoutes)socialDriver[route.slot+2]=image+route.onlineMethod;
  socialDriver[17+2]=reinterpret_cast<std::uintptr_t>(fetchCurrentUser);
  socialDriver[28+2]=reinterpret_cast<std::uintptr_t>(guardedEquipmentUpdate);
  socialDriver[114+2]=reinterpret_cast<std::uintptr_t>(resetGuildDungeon);
  socialDriver[saomd::exchangeWriteSlot+2]=reinterpret_cast<std::uintptr_t>(guildOrExchangeWrite);
  if(originalPopulateEpMarket&&originalExchangeWrite&&table[eventExchangeSlot]==image+eventExchangeOffline)
   socialDriver[eventExchangeSlot+2]=reinterpret_cast<std::uintptr_t>(eventExchangeList);
  const auto replacement=socialDriver.data()+2;
  std::memcpy(driver,&replacement,sizeof(replacement));
  ++socialDriverBindings;
 }
 void refreshGuildState(){
  if(!socialDriverBindings||!guildUnlocked()||guildStatePending)return;
  NSDictionary *owner=[client existingPublicOwner:nil];
  if(!owner)return;
  const auto now=CFAbsoluteTimeGetCurrent();
  if([guildStateOwner isEqual:owner]&&now-guildStateReadAt<15)return;
  auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();
  auto user=api?saomd::scoutRead<void *>(api,0x60):nullptr;
  auto uid=api?saomd::scoutRead<std::uint64_t>(api,0x80):0;
  if(!user||!uid)return;
  const auto generation=guildStateGeneration;
  guildStatePending=true;guildStateReadAt=now;guildStateOwner=[owner copy];
  [client requestSocialAction:@"guild-state" input:@{@"castle_invites":@YES} completion:^(NSDictionary *reply,NSError *error){
   guildStatePending=false;
   if(error||generation!=guildStateGeneration||!current()||![[client existingPublicOwner:nil]isEqual:owner]||
      reinterpret_cast<void *(*)()>(image+0x3fbe0c)()!=api||
      saomd::scoutRead<void *>(api,0x60)!=user||saomd::scoutRead<std::uint64_t>(api,0x80)!=uid||
      ![reply[@"unlocked"]isEqual:@YES]||![reply[@"guild_id"]isKindOfClass:NSNumber.class])return;
   const auto guild=[reply[@"guild_id"] unsignedLongLongValue];
   std::memcpy(static_cast<unsigned char *>(user)+0x128,&guild,sizeof(guild));
   if(guild)presentCastleInvite(this,reply[@"castle_invites"]);
  }];
 }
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
 bool inventory(void *api,bool capture=false,bool requireFormation=true){
  try{
   auto roster=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
   auto equipment=saomd::readNativeEquipment(api,roster);
   if(requireFormation)saomd::readNativeFormations(api,roster);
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
void resetGuildDungeon(void *driver,const std::string &route,const std::string &key,std::uint64_t uid,
 const saomd::NativeValueMap &body,DungeonResetReply reply){
 auto r=installed;
 auto state=reinterpret_cast<const unsigned char *(*)()>(r->image+0x10b3c)();
 auto event=state?reinterpret_cast<uint32_t(*)(const void *)>(r->image+0x900c)(state+0x88):0;
 if(!NSThread.isMainThread||route!="event/dungeon/reset"||!saomd::guildCastleEvent(event)){
  reinterpret_cast<decltype(&resetGuildDungeon)>(r->image+0x1dfca0)(driver,route,key,uid,body,std::move(reply));return;
 }
 auto owner=[r->client existingPublicOwner:nil];
 try{
  auto game=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
  auto callable=saomd::scoutRead<const void *>(&reply,24);
  if(!r->current()||!owner||!game||!callable||saomd::scoutRead<const void *>(callable,8)!=game||
     saomd::scoutRead<void *>(game,0x10)!=driver||saomd::scoutRead<uint64_t>(game,0x80)!=uid)
   throw std::runtime_error("Invalid guild dungeon reset");
  auto completion=std::make_shared<saomd::NativeCallback>(&reply,reinterpret_cast<void *>(r->image+0x11bba58));
  [r->client requestSocialAction:@"guild-castle-reset" input:@{@"event_id":@(event)} completion:^(NSDictionary *response,NSError *error){
   if(!r->current()||![[r->client existingPublicOwner:nil] isEqual:owner]||
      reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)()!=game)return;
   try{
    const std::string message=error?(error.localizedDescription.UTF8String?:""):"";
    completion->invoke<bool,const std::string &,int32_t>(!error,message,error?409:200);
    if(!error)sao_apply_guild_castle_statuses(response[@"castle_statuses"]);
   }catch(...){++r->socialFailures;}
  }];
 }catch(...){if(reply)reply(false,{},409);}
}
void guardedEquipmentUpdate(void *driver,const std::string &route,const std::string &key,std::uint64_t uid,
 const saomd::NativeValueMap &body,PartyReply reply){
 auto r=installed;
 if(NSThread.isMainThread&&r->current())try{
  auto request=saomd::nativeJSONDictionary(body);
  for(NSString *field in @[@"current_character",@"before_character",@"target_character"]){
   auto value=request[field];
   if(![value isKindOfClass:NSDictionary.class])continue;
   if(sao_guild_castle_gear_locked([value[@"character_id"]unsignedIntValue],0)){
    if(reply)reply(false,409);return;
   }
   auto slots=value[@"slot"];
   if([slots isKindOfClass:NSArray.class])for(NSDictionary *slot in slots)
    if([slot isKindOfClass:NSDictionary.class]&&sao_guild_castle_gear_locked(0,[slot[@"equipment_id"]unsignedIntValue])){
     if(reply)reply(false,409);return;
    }
  }
 }catch(...){++r->socialFailures;}
 reinterpret_cast<decltype(&guardedEquipmentUpdate)>(r->image+0x1d8e88)(driver,route,key,uid,body,std::move(reply));
}
void updatePersonalMaterial(void *api,std::uint32_t id,std::int32_t amount){
 auto r=installed;
 const auto invocation=gum_interceptor_get_current_invocation();
 const auto caller=reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(invocation));
 if(NSThread.isMainThread&&r->applyingGuildUpgrade&&caller==r->image+0x445f08)return;
 r->originalUpdateMaterial(api,id,amount);
}
void guildOrExchangeWrite(void *driver,const std::string &route,const std::string &key,std::uint64_t uid,
 const saomd::NativeValueMap &body,ExchangeReply reply,bool progress){
 const auto address=route==saomd::guildInvestmentRoute?0x58bf0c:0x1dfebc;
 reinterpret_cast<ExchangeWrite>(installed->image+address)(driver,route,key,uid,body,std::move(reply),progress);
}
void fetchCurrentUser(void *driver,const std::string &route,const std::string &key,std::uint64_t uid,
                      CurrentUserReply reply,bool progress){
 auto r=installed;
 const auto original=reinterpret_cast<void(*)(void *,const std::string &,const std::string &,std::uint64_t,CurrentUserReply,bool)>(r->image+0x1d6550);
 if(route!="user/@me"||!NSThread.isMainThread){original(driver,route,key,uid,std::move(reply),progress);return;}
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
 auto user=api?saomd::scoutRead<const void *>(api,0x60):nullptr;
 auto closure=saomd::scoutRead<const void *>(&reply,24);
 if(!r->valid(driver,uid)||!user||saomd::scoutRead<std::uint64_t>(user,0)!=uid||
    !closure||saomd::scoutRead<std::uintptr_t>(closure,0)!=r->image+0x11b8568||
    saomd::scoutRead<void *>(closure,8)!=api){
  if(reply)reply(nullptr,false,std::string());
  return;
 }
 // The original cached branch of GameApi::fetchCurrentUser schedules this
 // event with the live profile. The forced offline path constructs a demo
 // UserInfo and copies it over the live one before dispatching the event.
 static_cast<unsigned char *>(api)[0x61c]=0;
 ++r->currentUserCacheReplies;
 const std::string event("GameApiEvent::fetchCurrentUserEventName");
 reinterpret_cast<void(*)(void *,const std::string &,const void *,bool,bool)>(r->image+0x3fe04c)(api,event,user,true,true);
}
std::uint32_t selectedEvent(Runtime *r);
constexpr std::uintptr_t userDailyBonusTable=0x1284bb0;
void destroyDailyBonus(void *bonus){
 if(!bonus)return;
 auto table=saomd::scoutRead<const std::uintptr_t *>(bonus,0);
 reinterpret_cast<void(*)(void *)>(table[1])(bonus);
}
bool applyDailyBonus(Runtime *r,void *api,NSDictionary *reply){
 NSArray *campaigns=reply[@"daily_bonus"];
 NSNumber *count=reply[@"new_added_gift_count"];
 if(![campaigns isKindOfClass:NSArray.class]||campaigns.count>16||![count isKindOfClass:NSNumber.class]||
    count.longLongValue<0||count.longLongValue>1024||(!campaigns.count&&count.longLongValue))return false;
 auto slot=static_cast<unsigned char *>(api)+0x4d0;
 auto prior=saomd::scoutRead<void *>(slot,0);
 if(prior&&saomd::scoutRead<std::uintptr_t>(prior,0)!=r->image+userDailyBonusTable)return false;
 if(!campaigns.count){
  if(prior&&prior==r->projectedDailyBonus){
   void *empty=nullptr;
   std::memcpy(slot,&empty,sizeof(empty));
   r->projectedDailyBonus=nullptr;
   destroyDailyBonus(prior);
  }
  return true;
 }
 const auto values=saomd::nativeJSONMap(@{@"daily_bonus":campaigns,@"new_added_gift_count":count,@"received_rewards":@{}});
 auto allocator=reinterpret_cast<void *(*)(std::size_t,const void *)>(r->image+0xdaf40c);
 auto tag=saomd::scoutRead<const void *>(reinterpret_cast<const void *>(r->image+0x1090538),0);
 auto bonus=allocator(0x30,tag);
 if(!bonus)return false;
 std::memset(bonus,0,0x30);
 const auto table=r->image+userDailyBonusTable;
 std::memcpy(bonus,&table,sizeof(table));
 try{
  reinterpret_cast<void(*)(void *,const saomd::NativeValueMap &)>(r->image+0x7426f8)(bonus,values.asMap());
  const auto first=saomd::scoutRead<std::uintptr_t>(bonus,8),end=saomd::scoutRead<std::uintptr_t>(bonus,16);
  if(!first||end<first||end-first!=campaigns.count*0x18){destroyDailyBonus(bonus);return false;}
 }catch(...){destroyDailyBonus(bonus);return false;}
 std::memcpy(slot,&bonus,sizeof(bonus));
 r->projectedDailyBonus=bonus;
 destroyDailyBonus(prior);
 auto badge=static_cast<unsigned char *>(api)+0x624;
 const auto current=saomd::scoutRead<std::int32_t>(badge,0);
 if(current>=0&&current<=INT32_MAX-count.intValue){
  const auto total=current+count.intValue;
  std::memcpy(badge,&total,sizeof(total));
 }
 return true;
}
void townDailyBonus(void *scene){
 auto r=installed;
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
 auto user=api?saomd::scoutRead<void *>(api,0x60):nullptr;
 const auto uid=api?saomd::scoutRead<std::uint64_t>(api,0x80):0;
 if(!NSThread.isMainThread||!scene||!user||!r->current()||!uid||saomd::scoutRead<std::uint64_t>(user,0)!=uid){
  r->originalTownDailyBonus(scene);
  return;
 }
 if(r->dailyBonusScene.get()==scene)return;
 if(r->dailyBonusUID==uid&&r->dailyBonusCheckedUntil>NSProcessInfo.processInfo.systemUptime){
  applyDailyBonus(r,api,@{@"daily_bonus":@[],@"new_added_gift_count":@0});
  r->originalTownDailyBonus(scene);
  return;
 }
 NSDictionary *owner=[r->client existingPublicOwner:nil];
 if(!owner){r->originalTownDailyBonus(scene);return;}
 reinterpret_cast<void(*)(void *)>(r->image+0xb6a9a4)(scene);
 const auto release=reinterpret_cast<void(*)(void *)>(r->image+0xb6a9b4);
 auto lease=std::shared_ptr<void>(scene,release);
 r->dailyBonusScene=lease;
 ++r->dailyBonusChecks;
 void (^finish)(NSDictionary *)=^(NSDictionary *reply){
  if(r->dailyBonusScene!=lease)return;
  r->dailyBonusScene.reset();
  if(!saomd::scoutRead<std::uint8_t>(scene,0x211))return;
  bool sameOwner=r->current()&&[[r->client existingPublicOwner:nil]isEqual:owner]&&
    reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)()==api&&saomd::scoutRead<void *>(api,0x60)==user&&
    saomd::scoutRead<std::uint64_t>(api,0x80)==uid;
  bool applied=false;
  if(sameOwner)try{
   NSNumber *seconds=reply[@"seconds_until_reset"];
   if([seconds isKindOfClass:NSNumber.class]&&seconds.longLongValue>0&&seconds.longLongValue<=86400&&
      applyDailyBonus(r,api,reply)){
    r->dailyBonusUID=uid;
    r->dailyBonusCheckedUntil=NSProcessInfo.processInfo.systemUptime+seconds.doubleValue;
    if([reply[@"daily_bonus"] count])++r->dailyBonusPresentations;
    applied=true;
   }
  }catch(...){}
  if(!applied)++r->dailyBonusFailures;
  r->originalTownDailyBonus(scene);
 };
 [r->client requestSocialAction:@"login-bonus" input:@{} completion:^(NSDictionary *reply,NSError *error){
  finish(error?nil:reply);
 }];
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,5*NSEC_PER_SEC),dispatch_get_main_queue(),^{finish(nil);});
}
void finishCastleInvite(Runtime *r,std::shared_ptr<CastleInviteLoad> load,bool loaded){
 if(!load||r->castleInvite!=load)return;
 r->castleInvite.reset();
 reinterpret_cast<void(*)()>(r->image+0x89150)();
 if(loaded&&r->current()&&[sao_guild_castle_invite_context(load->event)isEqual:load->room]&&
    saomd::scoutRead<std::uint8_t>(load->popup,0x211)){
  reinterpret_cast<void(*)(void *)>(r->image+0xf0c4c)(load->popup);
  ++r->castleInviteLists;
 }else ++r->castleInviteFailures;
}
void castleInviteOpen(void *popup){
 auto r=installed;
 const auto event=sao_guild_castle_invite_event();
 auto room=sao_guild_castle_invite_context(event);
 if(!popup||!room){r->originalCastleInviteOpen(popup);return;}
 finishCastleInvite(r,r->castleInvite,false);
 auto load=std::make_shared<CastleInviteLoad>(popup,event,room,r->image);
 r->castleInvite=load;
 ++r->castleInviteOpens;
 r->openingCastleInvite=true;
 r->originalCastleInviteOpen(popup);
 r->openingCastleInvite=false;
 const std::weak_ptr<CastleInviteLoad> pending=load;
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,12*NSEC_PER_SEC),dispatch_get_main_queue(),^{
  finishCastleInvite(r,pending.lock(),false);
 });
}
void castleInviteGuildEvent(void *popup,const void *event){
 auto r=installed;
 // The same native popup listens for the shared Guild Data event. For a
 // castle its scoped request completes from the actual transport reply.
 if(sao_guild_castle_invite_event())return;
 r->originalCastleInviteGuildEvent(popup,event);
}
void loadCastleInviteMembers(Runtime *r,const std::shared_ptr<CastleInviteLoad> &load,NSDictionary *payload,std::uint64_t uid){
 if(r->castleInvite!=load)return;
 NSDictionary *data=payload[@"data"];
 NSArray *members=[data isKindOfClass:NSDictionary.class]?data[@"members"]:nil;
 if(![members isKindOfClass:NSArray.class]||!members.count||members.count>10){
  finishCastleInvite(r,load,false);
  return;
 }
 NSMutableArray<NSNumber *> *others=[NSMutableArray array];
 bool hasSelf=false;
 for(NSDictionary *member in members){
  NSNumber *idValue=[member isKindOfClass:NSDictionary.class]?member[@"user_id"]:nil;
  if(![idValue isKindOfClass:NSNumber.class]){
   finishCastleInvite(r,load,false);
   return;
  }
  if(idValue.unsignedLongLongValue==uid)hasSelf=true;
  else [others addObject:idValue];
 }
 if(!hasSelf){finishCastleInvite(r,load,false);return;}
 if(!others.count){finishCastleInvite(r,load,true);return;}
 const auto pending=load;
 if(!sao_load_castle_invite_profiles(others,^(BOOL loaded){finishCastleInvite(r,pending,loaded);}))
  finishCastleInvite(r,load,false);
}
void socialTransport(int method,const void *token,std::uint64_t uid,const std::string &route,
 const saomd::NativeValueMap &body,const void *success,const void *failure,int flags){
 auto invocation=gum_interceptor_get_current_invocation();
 auto r=static_cast<Runtime *>(gum_invocation_context_get_replacement_data(invocation));
 auto callable=success?saomd::scoutRead<const void *>(success,24):nullptr;
 const auto table=callable?saomd::scoutRead<std::uintptr_t>(callable,0):0;
 const auto *binding=std::find_if(std::begin(saomd::socialRoutes),std::end(saomd::socialRoutes),
  [&](const auto &item){
   return table==r->image+item.successTable&&
     (item.slot!=saomd::exchangeWriteSlot||route==saomd::guildInvestmentRoute);
  });
 if(binding==std::end(saomd::socialRoutes)){
  r->originalSocialTransport(method,token,uid,route,body,success,failure,flags);
  return;
 }
 const auto invite=binding->slot==153&&r->openingCastleInvite?r->castleInvite:nullptr;
 std::shared_ptr<saomd::NativeCallback> rejected;
 try{
  rejected=std::make_shared<saomd::NativeCallback>(failure,reinterpret_cast<const void *>(r->image+binding->failureTable));
  auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
  auto user=api?saomd::scoutRead<void *>(api,0x60):nullptr;
  auto owner=[r->client existingPublicOwner:nil];
  if(!NSThread.isMainThread||!r->current()||!owner||!user||saomd::scoutRead<std::uint64_t>(api,0x80)!=uid)
   throw std::invalid_argument("Social owner unavailable");
  auto accepted=std::make_shared<saomd::NativeCallback>(success,reinterpret_cast<const void *>(table));
  NSString *action=@(binding->action);
  NSMutableDictionary *input=[saomd::nativeJSONDictionary(body) mutableCopy];
  const bool upgrade=binding->slot==190;
  if(upgrade&&!r->originalUpdateMaterial)throw std::runtime_error("Guild upgrade unavailable");
  const bool investment=binding->slot==saomd::exchangeWriteSlot;
  const auto getNumber=reinterpret_cast<saomd::ScoutLevelGetter>(r->image+0xcc74);
  auto gold=static_cast<unsigned char *>(user)+0xc0;
  const auto goldBefore=investment?getNumber(gold):0;
  if(investment){
   input[@"expected_col"]=@(goldBefore);
   input[@"request_key"]=NSUUID.UUID.UUIDString.lowercaseString;
  }
  if(binding->slot==153){
   const auto guild=saomd::nativeGuildDetailID(route);
   if(guild)input[@"guild_id"]=@(guild);
   else if(route!="guild/0")throw std::invalid_argument("Invalid Guild detail route");
   input[@"guild_features"]=@1;
  }
  if(binding->slot==171){
   auto context=sao_guild_castle_invite_context([input[@"master_event_id"]unsignedIntValue]);
   if(route!="push/event/guild/invite"||!context)
    throw std::invalid_argument("Guild castle room unavailable");
   [input addEntriesFromDictionary:context];
  }
  if([action isEqual:@"guild-castle-status"])input[@"build"]=@61045;
  if(binding->slot==99||binding->slot==100){
   const auto slash=route.rfind('/');
   if(slash==std::string::npos)throw std::invalid_argument("Missing Guild mission ID");
   const auto selection=route.substr(slash+1);
   if(selection.empty()||selection.size()>10||selection.find_first_not_of("0123456789")!=std::string::npos)
    throw std::invalid_argument("Invalid Guild mission ID");
   input[@"route_id"]=@(std::stoull(selection));
  }
  if([action isEqual:@"guild-chat-send"])input[@"request_key"]=NSUUID.UUID.UUIDString.lowercaseString;
  if(binding->slot==158&&route=="guild"&&[input[@"id"]isKindOfClass:NSString.class]){
   const std::string ids=[input[@"id"]UTF8String];
   if(!ids.empty()&&ids.find_first_not_of("0123456789,")==std::string::npos)
    action=@"guild-directory-by-id";
  }
  if([action isEqual:@"guild-search"]&&!input[@"id"]){
   const auto slash=route.find('/');
   if(slash!=std::string::npos&&route.size()<=128){
    const auto query=route.substr(slash+1);
    if(!query.empty()&&query.find_first_not_of("0123456789")==std::string::npos)
     input[@"id"]=@(std::stoull(query));
    else if(query.find('/')==std::string::npos)input[@"id"]=@(query.c_str());
   }
  }
  ++r->socialRequests;
  [r->client requestSocialAction:action input:input completion:^(NSDictionary *reply,NSError *error){
   if(!r->current()||![[r->client existingPublicOwner:nil]isEqual:owner]||
      reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)()!=api||
      saomd::scoutRead<void *>(api,0x60)!=user||saomd::scoutRead<std::uint64_t>(api,0x80)!=uid){
    finishCastleInvite(r,invite,false);
    return;
   }
   bool invoking=false;
   try{
    if(error||!reply)throw std::runtime_error("Social service unavailable");
    NSMutableDictionary *payload=[reply mutableCopy];
    if([action isEqual:@"guild-castle-status"]){
     if(![payload[@"castle_statuses"]isKindOfClass:NSArray.class])throw std::runtime_error("Invalid guild castle status");
     sao_apply_guild_castle_statuses(payload[@"castle_statuses"]);
     [payload removeObjectForKey:@"castle_statuses"];
    }
    auto membership=payload[@"guild_membership_id"];
    if([membership isKindOfClass:NSNumber.class]){
     const auto guild=[membership unsignedLongLongValue];
     ++r->guildStateGeneration;
     std::memcpy(static_cast<unsigned char *>(user)+0x128,&guild,sizeof(guild));
     [payload removeObjectForKey:@"guild_membership_id"];
    }
    if(investment){
     NSNumber *balance=payload[@"wallet_gold"];
     if(![balance isKindOfClass:NSNumber.class]||balance.longLongValue<0||
        balance.longLongValue>goldBefore||getNumber(gold)!=goldBefore)
      throw std::runtime_error("Guild investment wallet changed");
     [payload removeObjectForKey:@"wallet_gold"];
     reinterpret_cast<void(*)(void *,std::int32_t)>(r->image+0x28680)(gold,balance.intValue);
     if(!sao_checkpoint_owned_party())++r->socialFailures;
    }
    NSNumber *buildingPoints=upgrade?payload[@"guild_build_point"]:nil;
    if(upgrade){
     if(![buildingPoints isKindOfClass:NSNumber.class]||buildingPoints.longLongValue<0||
        buildingPoints.longLongValue>INT32_MAX)throw std::runtime_error("Invalid Guild Building Points");
     [payload removeObjectForKey:@"guild_build_point"];
    }
    const auto native=saomd::nativeJSONMap(payload);
    // Guild request lists can change while the app stays open. Keep the
    // decoded rows for the current screen, but refetch on the next visit.
    auto &guildRequestsCached=static_cast<unsigned char *>(api)[0x990];
    if(binding->slot==148||binding->slot==150||binding->slot==151||binding->slot==153)
     guildRequestsCached=0;
    invoking=true;
    if(upgrade){
     struct RestoreFlag { bool &active; ~RestoreFlag(){active=false;} } restore{r->applyingGuildUpgrade};
     r->applyingGuildUpgrade=true;
     accepted->invoke<void *,const saomd::NativeValueMap &,std::int32_t>(nullptr,native.asMap(),200);
     auto guild=reinterpret_cast<unsigned char *(*)(void *)>(r->image+0x4186b8)(api);
     if(guild)reinterpret_cast<void(*)(void *,std::int32_t)>(r->image+0x28680)(guild+0x158,buildingPoints.intValue);
    }else{
     accepted->invoke<void *,const saomd::NativeValueMap &,std::int32_t>(nullptr,native.asMap(),200);
    }
    if(binding->slot==157)guildRequestsCached=0;
    if(binding->slot==167){
     auto bytes=static_cast<unsigned char *>(api);
     bytes[0xad8]=0; // user/guild/request
     bytes[0xaf8]=0; // user/guild/invite/request
    }
    if(invite)loadCastleInviteMembers(r,invite,payload,uid);
    return;
   }catch(...){++r->socialFailures;}
   if(!invoking)rejected->invoke<void *,std::int32_t,std::string>(nullptr,503,{});
   finishCastleInvite(r,invite,false);
  }];
  return;
 }catch(...){++r->socialFailures;}
 if(rejected)rejected->invoke<void *,std::int32_t,std::string>(nullptr,503,{});
 finishCastleInvite(r,invite,false);
}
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
bool prepareEventScout(Runtime *r,uint32_t event){
 if(!event)return false;
 r->pendingScoutEvent=event;
 r->activeScoutEvent=0;
 r->activeRecordCrystalScout=false;
 r->scoutEventDeadline=NSProcessInfo.processInfo.systemUptime+8;
 return true;
}
void (^eventScoutOpener(Runtime *r))(uint32_t){
 NSDictionary *owner=[[r->client existingPublicOwner:nil] copy];
 return [^(uint32_t event){
  if(!NSThread.isMainThread||installed!=r||!r->current()||!owner||
     ![[r->client existingPublicOwner:nil]isEqual:owner]||!prepareEventScout(r,event))return;
  // Same scene message used by the original event Medal Scout button.
  struct {uint8_t scene;uint8_t padding[3];uint32_t argument,mode;} message{10,{},106,0};
  auto channel=saomd::scoutRead<const char *>(reinterpret_cast<const void *>(r->image+0x137e7f0),0);
  reinterpret_cast<Runtime::EventNotice>(r->image+0xd2d8)(&message,channel);
 } copy];
}
void notice(void *closure){
 auto r=context();
 if(!r->current()||!closure||saomd::scoutRead<std::uintptr_t>(closure,0)!=r->image+0x12703b8){r->notice(closure);return;}
 if(sao_present_public_notice_page(r->client,eventScoutOpener(r)))++r->noticeOpens;else ++r->noticeFailures;
}
bool isTopLotteryUI(const void *ui,std::uintptr_t image){
 if(!ui)return false;
 const auto table=saomd::scoutRead<std::uintptr_t>(ui,0);
 // The standard Scout controller creates the derived LotteryUI from TopLotteryUI.
 return table==image+0x111b4f8||table==image+0x1134390;
}
std::uint32_t focusedScoutBanner(void *ui,std::uintptr_t image){
 if(!isTopLotteryUI(ui,image))return 0;
 auto pager=saomd::scoutRead<void *>(ui,0x748);
 if(!pager)return 0;
 auto index=reinterpret_cast<std::size_t(*)(void *)>(image+0xafcf58)(pager);
 auto row=reinterpret_cast<void *(*)(void *,std::size_t)>(image+0xafcf60)(pager,index);
 if(!row)return 0;
 auto table=saomd::scoutRead<const std::uintptr_t *>(row,0);
 return reinterpret_cast<std::uint32_t(*)(void *)>(table[0x2a0/8])(row);
}
void scoutDetailsButton(void *closure,void *sender,const int *touch){
 auto r=context();
 if(closure&&touch&&*touch==2&&NSThread.isMainThread&&r->current()&&
    saomd::scoutRead<std::uintptr_t>(closure,0)==r->image+0x1134c70&&
    sao_open_scout_details(focusedScoutBanner(saomd::scoutRead<void *>(closure,8),r->image)))return;
 r->originalScoutDetails(closure,sender,touch);
}
bool isOwnedMainScout(Runtime *r){
 return NSThread.isMainThread&&r->current()&&!r->activeScoutEvent&&!r->pendingScoutEvent&&
        sao_ordinary_scout_catalog_ready();
}
void scoutLayout(void *ui){
 auto r=context();
 r->originalScoutLayout(ui);
 if(!ui||!NSThread.isMainThread)return;
 ++r->recordCrystalScoutLayouts;
 r->recordCrystalScoutUI=nullptr;
 if(!isOwnedMainScout(r))return;
 auto root=saomd::scoutRead<void *>(ui,0x740);
 auto button=partyButton(r,root,"button_crystal");
 if(!button){++r->recordCrystalScoutMissingWidget;return;}
 if(auto selection=partyButton(r,root,"button_selection")){
  auto table=saomd::scoutRead<const std::uintptr_t *>(selection,0);
  if(reinterpret_cast<bool(*)(const void *)>(table[0x168/8])(selection))return;
 }
 // Reuse the original named widget and its stock touch binding after layout.
 reinterpret_cast<void(*)(void *)>(r->image+0x20e7b0)(ui);
 enablePartyTouch(button);
 r->recordCrystalScoutUI=ui;
 ++r->recordCrystalScoutBindings;
}
void scoutCrystalButton(void *closure,void *sender,const int *touch){
 auto r=context();
 if(closure&&touch&&*touch==2&&
    saomd::scoutRead<std::uintptr_t>(closure,0)==r->image+0x1134bd8&&
    saomd::scoutRead<std::uintptr_t>(closure,8)==r->image+0x20f6ac&&
    saomd::scoutRead<std::uintptr_t>(closure,0x10)==0&&
    r->recordCrystalScoutUI&&saomd::scoutRead<void *>(closure,0x18)==r->recordCrystalScoutUI&&isOwnedMainScout(r)){
  ++r->recordCrystalScoutOpens;
  r->originalScoutCrystalButton(closure,sender,touch);
  sao_record_bridge_diagnostics();
  return;
 }
 r->originalScoutCrystalButton(closure,sender,touch);
}
void scoutFeatured(void *view,std::uint32_t id){
 auto r=context();
 r->originalScoutFeatured(view,id);
 if(!view||!NSThread.isMainThread||!r->current()||
    saomd::scoutRead<std::uintptr_t>(view,0)!=r->image+0x1111838)return;
 auto button=saomd::scoutRead<void *>(view,0x768);
 auto lottery=saomd::scoutRead<const void *>(view,0x750);
 if(!button||!lottery)return;
 const auto selected=saomd::scoutRead<std::uint32_t>(view,0x730);
 const auto begin=saomd::scoutRead<std::uintptr_t>(lottery,0),end=saomd::scoutRead<std::uintptr_t>(lottery,8);
 // The verified Scout catalogue permits 24 featured characters.
 if(!selected||!begin||end<=begin||end-begin>24*0x28||(end-begin)%0x28)return;
 for(auto row=begin;row<end;row+=0x28){
  if(saomd::scoutRead<std::uint32_t>(reinterpret_cast<const void *>(row),4)!=selected)continue;
  auto table=saomd::scoutRead<const std::uintptr_t *>(button,0);
  reinterpret_cast<void(*)(void *,bool)>(table[0x160/8])(button,true);
  enablePartyTouch(button);
  ++r->trialButtons;
  break;
 }
}
void costumeResult(void *closure,const bool *success,const int *error){
 auto r=context();
 if(!closure||!success||!*success||!NSThread.isMainThread||!r->current()||
    saomd::scoutRead<std::uintptr_t>(closure,0)!=r->image+0x11be858){
  r->originalCostumeResult(closure,success,error);
  return;
 }
 auto api=ownedPartyApi(r);
 auto id=saomd::scoutRead<std::uint32_t>(closure,0x10);
 auto color=saomd::scoutRead<std::uint32_t>(closure,0x14);
 auto character=api&&saomd::scoutRead<const void *>(closure,8)==api?
  reinterpret_cast<void *(*)(void *,std::uint32_t)>(r->image+0x405cc8)(api,id):nullptr;
 bool accepted=false;
 try{
  if(character&&!sao_gameplay_delivery_pending()){
   auto getter=reinterpret_cast<saomd::ScoutMasterGetter>(r->image+0x900c);
   auto state=saomd::readCharacterHydrationState(character,getter);
   accepted=color<=1||std::find(state.colors.begin(),state.colors.end(),color)!=state.colors.end();
  }
 }catch(...){}
 const int declined=-1;
 r->originalCostumeResult(closure,&accepted,accepted?error:&declined);
 if(accepted&&saomd::scoutRead<std::uint32_t>(character,0x7c8)==color){
  ++r->costumeSaves;
  checkpointParty(r);
 }
}
void exchangeList(void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,ExchangeListReply reply,bool connecting){
 auto r=context();
 if(!r->valid(driver,uid)){r->originalExchangeList(driver,prefix,key,uid,std::move(reply),connecting);return;}
 if(!reply)return;
 auto callback=std::make_shared<ExchangeListReply>(std::move(reply));
 [r->client exchangeOffersWithCompletion:^(NSDictionary *response,NSError *error){
  if(!r->valid(driver,uid))return;
  id offers=response[@"offers"];
  if(error||![offers isKindOfClass:NSArray.class]||[offers count]>10){++r->exchangeFailures;(*callback)(nullptr,false);return;}
  NSMutableArray *rows=[NSMutableArray arrayWithCapacity:[offers count]];
  NSMutableSet *seen=[NSMutableSet set];
  @try{
   for(NSDictionary *offer in offers){
    NSNumber *identity=offer[@"id"];
    const auto spec=saomd::itemExchangeOffer(identity);
    auto used=offer[@"used_count"],end=offer[@"end_time"];
    if(!spec.quantity||[seen containsObject:identity]||
       ![offer[@"reward"][@"id"]isEqual:identity]||![offer[@"reward"][@"amount"]isEqual:@(spec.quantity)]||
       ![offer[@"cost"][@"id"]isEqual:@13002]||![offer[@"cost"][@"amount"]isEqual:@(spec.cost)]||
       (spec.monthly&&(!([used isEqual:@0]||[used isEqual:@1])||![end isKindOfClass:NSNumber.class]||
         [end longLongValue]<=0||[end longLongValue]>INT32_MAX||![end isEqual:@([end longLongValue])]))) {
     ++r->exchangeFailures;(*callback)(nullptr,false);return;
    }
    [seen addObject:identity];
    [rows addObject:@{@"id":identity,@"master_reward_group_id":@(spec.rewardGroup),
     @"master_exchange_necessary_item_group_id":@(spec.costGroup),@"limit_count":@(spec.monthly?1:-1),@"used_count":spec.monthly?used:@0,
     @"master_event_id":@0,@"exchange_necessary_item_count":@1,@"end_time":spec.monthly?end:@0}];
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
bool marketNumber(id value,long long minimum,long long maximum){
 return SAOMedalNumber(value,minimum)&&[value longLongValue]<=maximum;
}
bool boundEpMarket(Runtime *r,uint32_t event,NSDictionary *owner){
 return event&&owner&&selectedEvent(r)==event&&[r->epMarketOwner isEqual:owner]&&
  [r->epMarketCatalog[@"event_id"]isEqual:@(event)];
}
void eventExchangeList(void *driver,const std::string &route,const std::string &key,std::uint64_t uid,
 const saomd::NativeValueMap &body,ExchangeListReply reply,bool connecting){
 auto r=installed;
 if(!r){if(reply)reply(nullptr,false);return;}
 NSDictionary *request=nil;
 if(NSThread.isMainThread&&route=="item/exchange"){
  @try{try{request=saomd::nativeJSONDictionary(body);}catch(...){}}
  @catch(NSException *){}
 }
 NSNumber *requestedEvent=request[@"master_event_id"];
 if(request.count!=1||!marketNumber(requestedEvent,1,INT32_MAX)||!r->valid(driver,uid)||
    selectedEvent(r)!=requestedEvent.unsignedIntValue){
  reinterpret_cast<EventExchangeRead>(r->image+eventExchangeOffline)(driver,route,key,uid,body,std::move(reply),connecting);
  return;
 }
 if(!reply)return;
 ++r->epMarketOpens;
 auto owner=[r->client existingPublicOwner:nil];
 if(!owner){++r->epMarketFailures;reply(nullptr,false);return;}
 const uint32_t event=requestedEvent.unsignedIntValue;
 const auto generation=++r->epMarketReadGeneration;
 const std::string requestRoute(route),requestKey(key);
 auto callback=std::make_shared<ExchangeListReply>(std::move(reply));
 [r->client readRankingEpExchange:event completion:^(NSDictionary *catalog,NSError *error){
  if(!r->valid(driver,uid)||![[r->client existingPublicOwner:nil]isEqual:owner])return;
  if(error||selectedEvent(r)!=event||generation!=r->epMarketReadGeneration){
   ++r->epMarketFailures;(*callback)(nullptr,false);return;
  }
  NSDictionary *window=[catalog[@"window"]isKindOfClass:NSDictionary.class]?catalog[@"window"]:nil;
  if(![window[@"market_kind"]isEqual:@"event"]){
   if(boundEpMarket(r,event,owner)){
    r->epMarketCatalog=nil;r->epMarketOwner=nil;r->epMarketOffers=nil;
   }
   try{
    auto payload=saomd::nativeJSONMap(request);
    reinterpret_cast<EventExchangeRead>(r->image+eventExchangeOffline)(driver,requestRoute,requestKey,
      uid,payload.asMap(),std::move(*callback),connecting);
   }catch(...){if(*callback)(*callback)(nullptr,false);}
   return;
  }
  NSArray *offers=catalog[@"offers"];
  NSNumber *ends=window[@"ends_at_unix"];
  if(!marketNumber(ends,1,INT32_MAX)||!marketNumber(catalog[@"available_ep"],0,INT32_MAX)||
      ![catalog[@"event_id"]isEqual:@(event)]||![catalog[@"player_id"]isEqual:owner[@"player_id"]]){
   ++r->epMarketFailures;(*callback)(nullptr,false);return;
  }
  NSMutableArray *rows=[NSMutableArray array];
  NSMutableDictionary *projected=[NSMutableDictionary dictionary];
  NSMutableSet *slugs=[NSMutableSet set];
  for(NSDictionary *offer in offers){
   NSNumber *identity=offer[@"native_offer_id"];
   id group=offer[@"native_reward_group_id"];
   if(group==NSNull.null||!group)continue;
   if(!marketNumber(identity,firstNativeMarketOffer,INT32_MAX)||!marketNumber(group,1,INT32_MAX)||
      !marketNumber(offer[@"item_id"],1,INT32_MAX)||!marketNumber(offer[@"amount"],1,10000)||
      !marketNumber(offer[@"cost_ep"],1,1000000)||projected[identity]||[slugs containsObject:offer[@"offer_id"]]){
    ++r->epMarketFailures;(*callback)(nullptr,false);return;
   }
   [slugs addObject:offer[@"offer_id"]];
   projected[identity]=offer;
   [rows addObject:@{@"id":identity,@"master_reward_group_id":group,
    @"master_event_id":@(event),@"event_point_amount":offer[@"cost_ep"],@"limit_count":@1,
    @"used_count":@([offer[@"redeemed"]boolValue]?1:0),@"end_time":ends}];
  }
  ExchangeListParser parser;
  unsigned called=0;
  parser.completion=[&](const ExchangeList *result,bool ok){
   ++called;
   if(!ok||!result||result->size()!=rows.count){++r->epMarketFailures;(*callback)(nullptr,false);return;}
   r->epMarketCatalog=catalog;
   r->epMarketOwner=owner;
   r->epMarketOffers=[projected copy];
   ++r->epMarketReads;
   (*callback)(result,true);
  };
  try{
   auto payload=saomd::nativeJSONMap(@{@"data":rows});
   int32_t status=200;
   reinterpret_cast<void(*)(void *,void *,const saomd::NativeValueMap *,const int32_t *)>(r->image+0x5d9974)(&parser,nullptr,&payload.asMap(),&status);
   if(!called){++r->epMarketFailures;(*callback)(nullptr,false);}
  }catch(...){if(!called){++r->epMarketFailures;(*callback)(nullptr,false);}}
 }];
}
void populateEpMarket(void *popup){
 auto r=context();
 if(NSThread.isMainThread&&r->current()&&popup&&saomd::scoutRead<uintptr_t>(popup,0)==r->image+0x10e2dc8&&
    boundEpMarket(r,saomd::scoutRead<uint32_t>(popup,0x718),[r->client existingPublicOwner:nil])){
  const int32_t available=[r->epMarketCatalog[@"available_ep"]intValue];
  std::memcpy(static_cast<unsigned char *>(popup)+0x720,&available,sizeof(available));
  reinterpret_cast<void(*)(void *)>(r->image+0x1043fc)(popup);
 }
 r->originalPopulateEpMarket(popup);
}
const void *currentExchangeOffer(Runtime *r,NSNumber *identity){
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
 if(!api)return nullptr;
 auto first=saomd::scoutRead<void *const *>(api,0x930);
 auto end=saomd::scoutRead<void *const *>(api,0x938);
 auto beginAddress=reinterpret_cast<std::uintptr_t>(first),endAddress=reinterpret_cast<std::uintptr_t>(end);
 if(!first||endAddress<beginAddress||(endAddress-beginAddress)%sizeof(void *)||endAddress-beginAddress>64*sizeof(void *))return nullptr;
 for(auto item=first;item!=end;++item)if(*item&&saomd::scoutRead<std::uint32_t>(*item,0)==identity.unsignedIntValue)return *item;
 return nullptr;
}
bool marketOfferIsCurrent(Runtime *r,NSNumber *identity,uint32_t event,NSDictionary *offer){
 auto row=currentExchangeOffer(r,identity);
 return row&&saomd::scoutRead<uint32_t>(row,0x4)==[offer[@"native_reward_group_id"]unsignedIntValue]&&
   saomd::scoutRead<uint32_t>(row,0xc)==0&&saomd::scoutRead<uint32_t>(row,0x14)==event&&
   saomd::scoutRead<int32_t>(row,0x1c)==[offer[@"cost_ep"]intValue];
}
void redeemEpMarket(Runtime *r,void *driver,uint64_t uid,NSNumber *identity,ExchangeReply reply){
 auto owner=[r->client existingPublicOwner:nil];
 NSDictionary *offer=r->epMarketOffers[identity],*window=r->epMarketCatalog[@"window"];
 const auto event=[r->epMarketCatalog[@"event_id"]unsignedIntValue];
 if(!boundEpMarket(r,event,owner)||r->epMarketRedeeming||
    !offer||[offer[@"redeemed"]boolValue]||[r->epMarketCatalog[@"available_ep"]longLongValue]<[offer[@"cost_ep"]longLongValue]||
    !marketOfferIsCurrent(r,identity,event,offer)){
  saomd::NativeValueMap empty;reply(empty,false,409);++r->epMarketFailures;return;
 }
 auto response=std::make_shared<ExchangeReply>(std::move(reply));
 NSDictionary *selection=@{@"event_id":@(event),@"offer_id":offer[@"offer_id"],
   @"pack_id":window[@"pack_id"],@"revision":window[@"revision"]};
 r->epMarketRedeeming=true;
 [r->client redeemRankingEpExchange:selection completion:^(NSDictionary *claim,NSError *error){
  r->epMarketRedeeming=false;
  if(!r->valid(driver,uid)||![[r->client existingPublicOwner:nil]isEqual:owner])return;
  NSNumber *available=claim[@"available_ep"];
  if(error||!boundEpMarket(r,event,owner)||![r->epMarketCatalog[@"window"]isEqual:window]||
     !marketOfferIsCurrent(r,identity,event,offer)||![claim[@"spent_ep"]isEqual:offer[@"cost_ep"]]||
     ![claim[@"gift"]isEqual:@{@"item_id":offer[@"item_id"],@"amount":offer[@"amount"]}]||
     !marketNumber(available,0,INT32_MAX)){
   saomd::NativeValueMap empty;(*response)(empty,false,409);++r->epMarketFailures;return;
  }
  auto catalog=[r->epMarketCatalog mutableCopy];catalog[@"available_ep"]=available;r->epMarketCatalog=catalog;
  auto updated=[offer mutableCopy];updated[@"redeemed"]=@YES;
  auto offers=[r->epMarketOffers mutableCopy];offers[identity]=updated;r->epMarketOffers=[offers copy];
  auto payload=saomd::nativeJSONMap(@{@"remain_event_point":available,
    @"new_added_gift_count":@([claim[@"replayed"]isEqual:@NO]?1:0)});
  ++r->epMarketWrites;
  (*response)(payload.asMap(),true,200);
 }];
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
  if(prefix=="item/exchange"&&marketNumber(identity,firstNativeMarketOffer,INT32_MAX)&&
     (!selected||[selected isEqual:@[]])){
   redeemEpMarket(r,driver,uid,identity,std::move(reply));return;
  }
  if(!saomd::itemExchangeOffer(identity).quantity||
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
  auto type=[route[@"type"]unsignedCharValue];
  if(!saomd::originalTownScoutBanner(gum_invocation_context_get_return_value(ctx),call->id,source,type))return;
  auto key=std::make_pair(call->id,target);auto found=r->routedBanners.find(key);
  if(found==r->routedBanners.end()){
   if(r->routedBanners.size()>=128)return;
   found=r->routedBanners.emplace(key,std::make_unique<saomd::TownScoutBanner>(call->id,target,type)).first;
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
 if(widget){auto v=saomd::scoutRead<const std::uintptr_t *>(widget,0);int tag=reinterpret_cast<int(*)(void *)>(v[0x2a0/8])(widget);if(tag>=0&&tag<64)++r->footerTouchTags[tag];
  if(tag==17&&r->townChatConnected)++r->townChatTaps;
 }
}
void *originalMenuButton(Runtime *r,void *root,const char *name){
 if(!root)return nullptr;
 auto node=reinterpret_cast<void *(*)(void *,const std::string &)>(r->image+0x15a0ec)(root,name);
 if(!node)return nullptr;
 return reinterpret_cast<void *(*)(void *,const void *,const void *,std::ptrdiff_t)>(r->image+0xdaf4cc)(
  node,reinterpret_cast<const void *>(r->image+0x12a6168),reinterpret_cast<const void *>(r->image+0x12adf88),0);
}
void enableTownChat(Runtime *r,void *footer){
 auto button=originalMenuButton(r,saomd::scoutRead<void *>(footer,0x6b0),"button_footer_talk");
 if(!button)return;
 auto v=saomd::scoutRead<const std::uintptr_t *>(button,0);
 if(!reinterpret_cast<bool(*)(const void *)>(v[0x168/8])(button)||
    reinterpret_cast<int(*)(void *)>(v[0x2a0/8])(button)!=17)return;
 // The original footer already registered the native touch callback for tag17.
 // Restore its touch and tint. Keep the game's own show, hide and modal events.
 const std::uint8_t white[]={255,255,255};
 reinterpret_cast<void(*)(void *,const std::uint8_t *)>(v[0x4a8/8])(button,white);
 reinterpret_cast<void(*)(void *,bool)>(v[0x560/8])(button,true);
 ++r->townChatEnables;
}
struct TownChatCall {void *footer;bool enable;};
void enterTownChatToggle(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto call=static_cast<TownChatCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(TownChatCall)));
 call->footer=gum_invocation_context_get_nth_argument(ctx,0);
 // The original Show Chat button path calls the offline toggle with false
 // after making the chat control visible.
 call->enable=gum_invocation_context_get_nth_argument(ctx,1)!=nullptr||
  reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(ctx))==r->image+0xfb508;
}
void leaveTownChatToggle(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto call=static_cast<TownChatCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(TownChatCall)));
 if(NSThread.isMainThread&&call->enable&&r->townChatConnected&&call->footer==r->townFooter&&r->current()){
  auto director=reinterpret_cast<void *(*)()>(r->image+0x9ccc70)();
  if(director&&saomd::scoutRead<void *>(director,0x168)==r->townScene)
   try{enableTownChat(r,call->footer);}catch(...){}
 }
}
void captureNativeObject(GumInvocationContext *ctx,gpointer){
 auto call=static_cast<FooterCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(FooterCall)));
 call->object=gum_invocation_context_get_nth_argument(ctx,0);
}
void captureEditProfileLookup(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto call=static_cast<FooterCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(FooterCall)));
 call->object=reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(ctx))==r->image+0x715358?
  gum_invocation_context_get_nth_argument(ctx,0):nullptr;
}
void *ownProfileApi(Runtime *r,const void *status){
 if(!status||!r->current())return nullptr;
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
 if(!api)return nullptr;
 const auto owner=saomd::scoutRead<std::uint64_t>(api,0x80);
 return owner&&saomd::scoutRead<std::uint64_t>(status,0x710)==owner&&
  saomd::scoutRead<const void *>(api,0x60)?api:nullptr;
}
void leaveOwnStatusSetup(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto call=static_cast<FooterCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(FooterCall)));
 if(!NSThread.isMainThread||!ownProfileApi(r,call->object))return;
 try{
  auto button=originalMenuButton(r,saomd::scoutRead<void *>(call->object,0x720),"button_user_edit");
  if(!button)return;
  auto v=saomd::scoutRead<const std::uintptr_t *>(button,0);
  reinterpret_cast<void(*)(void *,bool)>(v[0x560/8])(button,true);
  ++r->profileButtonsEnabled;
 }catch(...){}
}
void leaveOwnStatusLookup(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 if(!NSThread.isMainThread)return;
 auto call=static_cast<FooterCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(FooterCall)));
 auto api=ownProfileApi(r,call->object);
 if(!api)return;
 // This callback reads UserInfo* from offset zero, like the self-profile
 // renderer. Use the actual signed-in player's live UserInfo slot.
 gum_invocation_context_replace_return_value(ctx,static_cast<unsigned char *>(api)+0x60);
 ++r->profileEditorOpens;
}
void renderDisplayTitle(Runtime *r,void *root,const char *containerName,const void *api){
 if(!root||!api)return;
 auto user=saomd::scoutRead<const void *>(api,0x60);
 if(!user)return;
 auto id=saomd::scoutRead<std::uint32_t>(user,0x118);
 if(!id)return;
 auto lookup=reinterpret_cast<void *(*)(void *,const std::string &)>(r->image+0x15a0ec);
 auto container=lookup(root,containerName);
 auto label=container?lookup(container,"text_title_name"):nullptr;
 if(!label)return;
 auto title=reinterpret_cast<std::string(*)(std::uint32_t,bool)>(r->image+0x28adf4)(id,false);
 if(title.empty())return;
 // Use the standard Cocos text binding for the native title widget. This
 // also handles bitmap text and avoids the old auto-fit path hiding it.
 reinterpret_cast<void(*)(void *,const std::string &)>(r->image+0x279520)(label,title);
 auto v=saomd::scoutRead<const std::uintptr_t *>(label,0);
 reinterpret_cast<void(*)(void *,bool)>(v[0x160/8])(label,true);
 ++r->displayTitleLabels;
}
void leaveStatusTitle(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto call=static_cast<FooterCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(FooterCall)));
 if(!NSThread.isMainThread||!call->object)return;
 try{renderDisplayTitle(r,saomd::scoutRead<void *>(call->object,0x720),"image_degree_background",ownProfileApi(r,call->object));}catch(...){}
}
void leaveEquippedTitle(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto call=static_cast<FooterCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(FooterCall)));
 if(!NSThread.isMainThread||!call->object||!r->current())return;
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
 try{renderDisplayTitle(r,saomd::scoutRead<void *>(call->object,0x728),"node_display",api);}catch(...){}
}
void changeTitle(bool remove,void *api,std::uint32_t id,std::uint32_t slot,std::uint32_t party){
 auto r=context();
 if(!NSThread.isMainThread||slot!=1||party||!r->current()||
    reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)()!=api){
  r->originalTitles[remove](api,id,slot,party);return;
 }
 auto owner=[r->client existingPublicOwner:nil];
 auto user=saomd::scoutRead<const void *>(api,0x60);
 if(!owner||!user||r->displayTitlePending)return;
 struct OriginalTitleReply {
  std::uintptr_t vtable;
  void *api;
  std::uint32_t id,slot,party;
 };
 static_assert(offsetof(OriginalTitleReply,id)==0x10);
 auto acknowledge=[r,api,id,slot,remove](bool saved){
  OriginalTitleReply reply{r->image+(remove?0x11b95e8:0x11b9568),api,id,slot,0};
  const int code=saved?0:500;
  reinterpret_cast<void(*)(void *,const bool *,const int *)>(r->image+(remove?0x42b3dc:0x42b160))(&reply,&saved,&code);
 };
 try{
  const auto titles=saomd::readNativeTitles(api,reinterpret_cast<saomd::ScoutMasterGetter>(r->image+0x900c));
  auto earned=std::find_if(titles.begin(),titles.end(),[id](const auto &title){return title.id==id;});
  if(earned==titles.end()||earned->master>INT32_MAX||
     (remove&&saomd::scoutRead<std::uint32_t>(user,0x118)!=earned->master)){
   acknowledge(false);return;
  }
  const auto master=remove?0:earned->master;
  r->displayTitlePending=true;
  [r->client saveDisplayTitle:master owner:owner[@"player_id"] completion:^(NSDictionary *receipt,NSError *error){
   r->displayTitlePending=false;
   if(!r->current()||![[r->client existingPublicOwner:nil]isEqual:owner]||
      reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)()!=api||saomd::scoutRead<const void *>(api,0x60)!=user)return;
   const bool accepted=receipt!=nil&&!error;
   if(accepted){
    try{saomd::normalizeNativeDisplayTitleSlots(api,remove?0:id,reinterpret_cast<saomd::ScoutMasterGetter>(r->image+0x900c));}
    catch(...){}
   }
   acknowledge(accepted);
   if(accepted&&saomd::scoutRead<std::uint32_t>(user,0x118)==master){
    ++r->displayTitlesSaved;
    sao_checkpoint_owned_party();
   }
  }];
 }catch(...){r->displayTitlePending=false;acknowledge(false);}
}
void setTitle(void *api,std::uint32_t id,std::uint32_t slot,std::uint32_t party){changeTitle(false,api,id,slot,party);}
void removeTitle(void *api,std::uint32_t id,std::uint32_t slot,std::uint32_t party){changeTitle(true,api,id,slot,party);}
void *townFooter(Runtime *r,void *scene){
 // Town adds its footer at Z-order 600, without a tag. The footer layer
 // vtable and its own child tag 1000 identify the original controls.
 auto first=saomd::scoutRead<const unsigned char *>(scene,0x188);
 auto last=saomd::scoutRead<const unsigned char *>(scene,0x190);
 auto start=reinterpret_cast<std::uintptr_t>(first),end=reinterpret_cast<std::uintptr_t>(last);
 if(!start||end<start||(end-start)%sizeof(void *)||end-start>256*sizeof(void *))return nullptr;
 auto child=reinterpret_cast<void *(*)(void *,int)>(r->image+0x9f57ac);
 for(auto at=start;at<end;at+=sizeof(void *)){
  auto node=saomd::scoutRead<void *>(reinterpret_cast<const void *>(at),0);
  if(!node||saomd::scoutRead<std::uintptr_t>(node,0)!=r->image+0x11f55a0)continue;
  auto footer=child(node,1000);
  if(footer&&saomd::scoutRead<std::uintptr_t>(footer,0)==r->image+0x10e0968)return footer;
 }
 return nullptr;
}
void *activeTown(Runtime *r){
 auto director=reinterpret_cast<void *(*)()>(r->image+0x9ccc70)();
 if(!director||saomd::scoutRead<void *>(director,0x170))return nullptr;
 auto scene=saomd::scoutRead<void *>(director,0x168);
 return scene&&saomd::scoutRead<std::uintptr_t>(scene,0)==r->image+0x10f8348?scene:nullptr;
}
void sendComment(void *api,unsigned category,unsigned audience,std::uint64_t target,const std::string &message,bool typed,unsigned stamp){
 auto r=context();
 auto call=gum_interceptor_get_current_invocation();
 auto site=reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(call))-r->image;
 if(!NSThread.isMainThread||category!=1||audience!=1||target||
    (site!=0x3159f8&&site!=0x31636c)||!r->current()){
  r->originalSendComment(api,category,audience,target,message,typed,stamp);return;
 }
 auto scene=activeTown(r);
 auto network=scene?saomd::scoutRead<void *>(scene,0x360):nullptr;
 const auto sender=api?saomd::scoutRead<std::uint64_t>(api,0x80):0;
 if(!sender||reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)()!=api||
    !network||saomd::scoutRead<std::uintptr_t>(network,0)!=r->image+0x1099788||
    !reinterpret_cast<bool(*)(const void *)>(r->image+0x10e454)(network)){
  ++r->townChatRejected;return;
 }
 @autoreleasepool{
  NSString *text=[[NSString alloc] initWithBytes:message.data() length:message.size() encoding:NSUTF8StringEncoding];
  if(message.size()>1024||message.find('\0')!=std::string::npos||
     ![text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length){
   ++r->townChatRejected;return;
  }
  // This is the same event the game's successful comment callback produces.
  // Its Town listener builds Photon packet 0x2a and echoes into native history.
  struct Comment {
   std::uint8_t type=1,category=1,flags=0;
   std::uint64_t target=0;
   std::string text;
   std::uint64_t timestamp=0;
   std::uint32_t stamp=0;
  };
  static_assert(sizeof(Comment)==0x38&&offsetof(Comment,text)==0x10&&offsetof(Comment,stamp)==0x30);
  NSString *player=[r->client existingPublicOwner:nil][@"player_id"];
  const Comment comment{1,1,0,0,message,0,stamp};
  struct {const Comment *message;bool accepted;} event{&comment,true};
  auto channel=saomd::scoutRead<const char *>(reinterpret_cast<const void *>(r->image+0x137e050),0);
  reinterpret_cast<Runtime::EventNotice>(r->image+0xd2d8)(&event,channel);
  ++r->townChatMessages;
  if(player)[r->client recordTownChatMissionForPlayer:player completion:^(NSDictionary *reply,NSError *error){
   if(installed!=r||!r->current())return;
   if(error)++r->townChatMissionFailed;
   else ++r->townChatMissionSaved;
   sao_record_bridge_diagnostics();
  }];
 }
}
void renderTownTitle(Runtime *r,void *scene,void *avatar){
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
 auto user=api?saomd::scoutRead<const void *>(api,0x60):nullptr;
 if(!user)return;
 const auto id=saomd::scoutRead<std::uint32_t>(user,0x118);
 if(saomd::scoutRead<std::uint32_t>(avatar,0x2b4)!=id)
  std::memcpy(static_cast<unsigned char *>(avatar)+0x2b4,&id,sizeof(id));
 auto layer=saomd::scoutRead<const void *>(scene,0x300);
 if(!layer||saomd::scoutRead<std::uintptr_t>(layer,0)!=r->image+0x1263a50)return;
 auto field=saomd::scoutRead<void *>(layer,0x2e0);
 if(!field)return;
 auto fieldMethods=saomd::scoutRead<const std::uintptr_t *>(field,0);
 auto objects=reinterpret_cast<void *(*)(void *)>(fieldMethods[0x528/8])(field);
 if(!objects)return;
 auto node=reinterpret_cast<void *(*)(void *,void *)>(r->image+0x3b4ac0)(objects,avatar);
 if(!node||saomd::scoutRead<std::uintptr_t>(node,0)!=r->image+0x12597c0)return;
 auto name=saomd::scoutRead<void *>(node,0x3e8);
 if(!name||saomd::scoutRead<std::uintptr_t>(name,0)!=r->image+0x12a7938)return;
 auto visible=reinterpret_cast<bool(*)(const void *)>(r->image+0x9f5430);
 auto setVisible=reinterpret_cast<void(*)(void *,bool)>(r->image+0x9f5438);
 auto child=reinterpret_cast<void *(*)(void *,int)>(r->image+0x9f57ac);
 auto title=saomd::scoutRead<void *>(node,0x410);
 const bool changed=r->townTitleNode!=node||r->townTitleID!=id;
 if(changed){
  reinterpret_cast<void(*)(void *)>(r->image+0x633f00)(node);
  r->townTitleNode=node;r->townTitleID=id;
 }
 auto nativeText=title?saomd::scoutRead<void *>(title,0x2b0):nullptr;
 if(!nativeText)return;
 auto source=saomd::scoutRead<void *>(nativeText,0x458);
 auto shadow=saomd::scoutRead<void *>(nativeText,0x460);
 if(!source)return;
 // The authoring widget requests DFSoGeiStd, which the English archive does
 // not contain. Use the game's own normal-font selector for these original
 // Text nodes; the native title widget retains its sizing, outline and masks.
 auto originalFont=reinterpret_cast<const char *(*)()>(r->image+0x468e34)();
 if(!originalFont||!*originalFont)return;
 const std::string font(originalFont);
 const auto currentFont=saomd::readNativeDarwinString(static_cast<unsigned char *>(source)+0x468);
 const bool fontChanged=currentFont!=font;
 if(fontChanged){
  auto setFont=reinterpret_cast<void(*)(void *,const std::string &)>(r->image+0x9ba744);
  setFont(source,font);
  if(shadow)setFont(shadow,font);
 }
 // The masked-text layout helper returns immediately for auto-sized Text.
 // Restore the original widget's bounded sizing before asking it to rebuild.
 const bool sizingChanged=saomd::scoutRead<std::uint8_t>(source,0x31f)!=0;
 if(sizingChanged){
  auto boundedText=reinterpret_cast<void(*)(void *,bool)>(r->image+0x9456c0);
  boundedText(source,false);
  if(shadow)boundedText(shadow,false);
 }
 if(fontChanged||sizingChanged){
  const std::uint8_t dirty=1;
  std::memcpy(static_cast<unsigned char *>(nativeText)+0x4b8,&dirty,sizeof(dirty));
 }
 if(changed||fontChanged||sizingChanged){
  // This is the complete original renderer. It selects the original title
  // name or artwork, outline, mask texture, badge and Town positioning.
  reinterpret_cast<void(*)(void *)>(r->image+0x633f00)(node);
  ++r->townTitleUpdates;
 }
 // Build the original layered glyphs at twice their logical resolution.
 // The renderer's fixed outline padding otherwise overwhelms 24px English
 // glyphs and makes the cloned outline labels wrap within the title strip.
 // Scale only this widget back down, retaining its original Town placement.
 const float rasterFont=48.f;
 const float rasterSize[]={500.f,48.f};
 const bool rasterChanged=saomd::scoutRead<float>(source,0x480)!=rasterFont||
   saomd::scoutRead<float>(source,0x334)!=rasterSize[0]||
   saomd::scoutRead<float>(source,0x338)!=rasterSize[1];
 if(rasterChanged){
  auto setFontSize=reinterpret_cast<void(*)(void *,float)>(r->image+0x9ba888);
  auto setArea=reinterpret_cast<void(*)(void *,const float *)>(r->image+0x9baaf4);
  for(void *textNode:{source,shadow})if(textNode){
   setFontSize(textNode,rasterFont);
   setArea(textNode,rasterSize);
  }
  std::memcpy(static_cast<unsigned char *>(nativeText)+0x4bc,&rasterFont,sizeof(rasterFont));
  auto methods=saomd::scoutRead<const std::uintptr_t *>(nativeText,0);
  reinterpret_cast<void(*)(void *,float)>(methods[0x50/8])(nativeText,.5f);
  reinterpret_cast<void(*)(void *,float)>(methods[0x60/8])(nativeText,.5f);
  const std::uint8_t dirty=1;
  std::memcpy(static_cast<unsigned char *>(nativeText)+0x4b8,&dirty,sizeof(dirty));
 }
 // Remove earlier bridge captions if an existing Town node is reused.
 constexpr int legacyCaptionTag=0x534154;
 auto root=title?saomd::scoutRead<void *>(title,0x2b8):nullptr;
 auto art=root?reinterpret_cast<void *(*)(void *,const std::string &)>(r->image+0x15a0ec)(root,"image_title_name"):nullptr;
 for(void *parent:{node,art?saomd::scoutRead<void *>(art,0x1a0):nullptr})
  if(parent)if(auto caption=child(parent,legacyCaptionTag))setVisible(caption,false);
 if(changed||fontChanged||sizingChanged||rasterChanged||!r->townTitleRenderer||r->townFrames%120==0){
  const auto text=saomd::readNativeDarwinString(static_cast<unsigned char *>(nativeText)+0x4a0);
  const auto mask=saomd::readNativeDarwinString(static_cast<unsigned char *>(nativeText)+0x480);
  const auto first=saomd::scoutRead<std::uintptr_t>(nativeText,0x468);
  const auto last=saomd::scoutRead<std::uintptr_t>(nativeText,0x470);
  const auto rendered=last>=first&&(last-first)%8==0&&(last-first)/8<=256?(last-first)/8:0;
  r->townTitleRenderer=@{@"rendered_lines":@(rendered),@"mode":@"original-masked-title",@"original_font":@(originalFont),
    @"text_present":@(!text.empty()),@"mask_present":@(!mask.empty()),
    @"original_widget_visible":@(visible(title)),@"original_text_visible":@(visible(nativeText)),
    @"source_font_rebound":@(fontChanged),@"bounded_text_layout":@(saomd::scoutRead<std::uint8_t>(source,0x31f)==0),
    @"title_raster_scale":@2,@"replacement_caption":@NO};
 }

}
void openTownShortcut(Runtime *r,saomd::TownShortcut shortcut){
 auto dispatch=reinterpret_cast<void(*)(std::uint64_t)>(r->image+0x6901d4);
 using saomd::TownShortcut;
 switch(shortcut){
  case TownShortcut::quest: dispatch(18);break;
  case TownShortcut::scout: dispatch(23);break;
  case TownShortcut::multi: dispatch(20);break;
  case TownShortcut::shop: dispatch(21);break;
  case TownShortcut::exchange:
   if(!r->originalExchangeList||!r->originalExchangeWrite||
      !reinterpret_cast<bool(*)(std::uint64_t)>(r->image+0x690dc0)(21))return;
   reinterpret_cast<void(*)(void *)>(r->image+0x70b53c)(nullptr);break;
  case TownShortcut::none: return;
 }
 ++r->townShortcuts[static_cast<unsigned>(shortcut)-1];
}
UIViewController *townShortcutPresenter(){
 for(UIScene *scene in UIApplication.sharedApplication.connectedScenes){
  if(scene.activationState!=UISceneActivationStateForegroundActive||![scene isKindOfClass:UIWindowScene.class])continue;
  for(UIWindow *window in ((UIWindowScene *)scene).windows){
   if(window.isKeyWindow)return window.rootViewController;
  }
 }
 return UIApplication.sharedApplication.keyWindow.rootViewController;
}
void presentCastleInvite(Runtime *r,NSArray *invites){
 if(![invites isKindOfClass:NSArray.class]||invites.count>5)return;
 auto town=activeTown(r);
 auto root=townShortcutPresenter();
 if(!town||!root.viewIfLoaded.window||root.presentedViewController||
    UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
 for(NSDictionary *invite in invites){
  if(![invite isKindOfClass:NSDictionary.class])continue;
  NSString *number=invite[@"room_number"],*host=invite[@"host_name"],*session=invite[@"session_id"];
  NSNumber *event=invite[@"event_id"],*expiry=invite[@"expires_at"];
  if(![number isKindOfClass:NSString.class]||number.length!=5||[number rangeOfCharacterFromSet:
       [NSCharacterSet characterSetWithCharactersInString:@"0123456789"].invertedSet].location!=NSNotFound||
     ![host isKindOfClass:NSString.class]||host.length>128||
     ![session isKindOfClass:NSString.class]||![[NSUUID alloc]initWithUUIDString:session]||
     ![event isKindOfClass:NSNumber.class]||!saomd::guildCastleEvent(event.unsignedIntValue)||
     ![expiry isKindOfClass:NSNumber.class]||expiry.doubleValue<=NSDate.date.timeIntervalSince1970)continue;
  static NSMutableDictionary<NSString *,NSNumber *> *shown;
  if(!shown)shown=[NSMutableDictionary dictionary];
  for(NSString *key in shown.allKeys)
   if(shown[key].doubleValue<=NSDate.date.timeIntervalSince1970)[shown removeObjectForKey:key];
  NSString *key=[NSString stringWithFormat:@"%@/%@",[r->client existingPublicOwner:nil][@"player_id"],session];
  if(shown[key])continue;
  shown[key]=expiry;
  NSString *castle=event.unsignedIntValue==450101?@"Castle Ocean":@"Gleaming Rock Castle";
  NSString *message=[NSString stringWithFormat:@"%@ invited you to %@. Find party %@ in Guild Party.",host,castle,number];
  auto alert=[UIAlertController alertControllerWithTitle:@"Guild Party Invitation" message:message
     preferredStyle:UIAlertControllerStyleAlert];
  [alert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:nil]];
  [alert addAction:[UIAlertAction actionWithTitle:@"Open Multi-Quest" style:UIAlertActionStyleDefault handler:^(UIAlertAction *){
   if(installed==r&&r->current()&&activeTown(r)==town&&expiry.doubleValue>NSDate.date.timeIntervalSince1970)
    openTownShortcut(r,saomd::TownShortcut::multi);
  }]];
  [root presentViewController:alert animated:YES completion:nil];
  return;
 }
}
void dismissTownShortcut(Runtime *r){
 if(!r->townPrompt)return;
 [r->townPromptTimer invalidate];
 r->townPromptTimer=nil;
 [r->townPrompt removeFromSuperview];
 r->townPrompt=nil;
 r->townPromptShortcut=saomd::TownShortcut::none;
 ++r->townPromptSerial;
 ++r->townPromptDismissals;
}
void promptTownShortcut(Runtime *r,void *scene,saomd::TownShortcut shortcut){
 if(shortcut==saomd::TownShortcut::none||r->townPrompt)return;
 auto root=townShortcutPresenter();
 auto view=root.viewIfLoaded;
 if(!view.window||root.presentedViewController)return;
 NSString *names[]={@"Quest",@"Scout",@"Multi-Quest",@"Diamond Shop",@"Exchange Shop"};
 NSString *actions[]={@"Depart",@"Enter",@"View",@"Enter",@"Enter"};
 NSString *glyphs[]={@"flag.fill",@"person.fill",@"person.2.fill",@"diamond.fill",@"arrow.left.arrow.right"};
 NSString *artNames[]={@"SAOMDTownQuest",@"SAOMDTownScout",@"SAOMDTownMulti",@"SAOMDTownDiamond",@"SAOMDTownExchange"};
 const auto index=static_cast<unsigned>(shortcut)-1;
 const auto serial=++r->townPromptSerial;
 UIImage *artwork=[UIImage imageNamed:artNames[index]];
 auto panel=[[SAOTownShortcutPanel alloc]initWithTitle:names[index] artwork:artwork glyph:glyphs[index]
  actionText:actions[index] handler:^{
   if(installed!=r||serial!=r->townPromptSerial)return;
   dismissTownShortcut(r);
   if(activeTown(r)==scene&&r->current())openTownShortcut(r,shortcut);
  }];
 if(shortcut==saomd::TownShortcut::quest&&underworldEpisodeURL()){
  NSString *owner=[r->client existingPublicOwner:nil][@"player_id"];
  if([owner isKindOfClass:NSString.class]&&owner.length==36){
   [panel addUnderworldAction:^{
    if(installed!=r||serial!=r->townPromptSerial||activeTown(r)!=scene||root.presentedViewController||!r->current())return;
    BOOL (^current)(void)=^BOOL{
     return installed==r&&r->current()&&[[r->client existingPublicOwner:nil][@"player_id"] isEqual:owner];
    };
    if(!current())return;
    auto episode=[[SAOUnderworldStory alloc]initWithOwner:owner current:current];
    if(!episode)return;
    dismissTownShortcut(r);
    [root presentViewController:episode animated:YES completion:nil];
   }];
  }
 }
 const auto bounds=view.bounds;
 panel.frame=CGRectMake(CGRectGetMinX(bounds),CGRectGetMinY(bounds)+round(CGRectGetHeight(bounds)*.13),
   CGRectGetWidth(bounds),std::clamp(round(CGRectGetWidth(bounds)*.34),115.0,188.0));
 panel.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleBottomMargin;
 [view addSubview:panel];
 r->townPrompt=panel;
 r->townPromptShortcut=shortcut;
 ++r->townPrompts;
 r->townPromptTimer=[NSTimer timerWithTimeInterval:.15 repeats:YES block:^(NSTimer *timer){
  if(installed!=r||serial!=r->townPromptSerial){[timer invalidate];return;}
  if(!r->current()||activeTown(r)!=scene||root.presentedViewController||
     UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)
   dismissTownShortcut(r);
 }];
 [NSRunLoop.mainRunLoop addTimer:r->townPromptTimer forMode:NSRunLoopCommonModes];
}
void leaveTownUpdate(GumInvocationContext *ctx,gpointer data){
 auto r=static_cast<Runtime *>(data);
 auto call=static_cast<FooterCall *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(FooterCall)));
 auto scene=call->object;
 if(!NSThread.isMainThread||!scene||saomd::scoutRead<std::uintptr_t>(scene,0)!=r->image+0x10f8348)return;
 ++r->townFrames;
 auto now=CFAbsoluteTimeGetCurrent();
 if(scene==r->townScene&&now>=r->townLastSample&&now-r->townLastSample<.04)return;
 const bool resumed=scene!=r->townScene||now-r->townLastSample>.5;
 r->townLastSample=now;
 if(!r->current()){dismissTownShortcut(r);return;}
 try{
  auto director=reinterpret_cast<void *(*)()>(r->image+0x9ccc70)();
  if(!director||saomd::scoutRead<void *>(director,0x168)!=scene||saomd::scoutRead<void *>(director,0x170))return;
  sao_finish_post_scout_resources(scene,r->partyProfileOwner[@"player_id"]);
  auto child=reinterpret_cast<void *(*)(void *,int)>(r->image+0x9f57ac);
  auto footer=townFooter(r,scene);
  if(!footer)return;
  ++r->townFooters;
  if(resumed||footer!=r->townFooter){
   dismissTownShortcut(r);
   r->townScene=scene;r->townFooter=footer;r->townWalking.reset();
   r->townChatConnected=false;
   r->guildButtonVisible=false;
   r->townTitleNode=nullptr;
   r->townLayout=reinterpret_cast<unsigned(*)()>(r->image+0x1efe70)();
   r->townLandmarkLayout=saomd::townUsesLandmarkLayout(r->townLayout);
  }
  auto network=saomd::scoutRead<void *>(scene,0x360);
  bool connected=network&&saomd::scoutRead<std::uintptr_t>(network,0)==r->image+0x1099788&&
   reinterpret_cast<bool(*)(const void *)>(r->image+0x10e454)(network);
  if(connected!=r->townChatConnected){
   r->townChatConnected=connected;
   if(connected)enableTownChat(r,footer);
   else reinterpret_cast<void(*)(void *,bool)>(r->image+0xfd734)(footer,false);
  }
  auto world=saomd::scoutRead<void *>(scene,0x330);
  auto visible=reinterpret_cast<bool(*)(const void *)>(r->image+0x9f5430);
  auto chat=child(scene,0x756e),quickChat=child(scene,0x756f);
  auto avatar=world?reinterpret_cast<void *(*)(void *)>(r->image+0x54563c)(world):nullptr;
  if(avatar)renderTownTitle(r,scene,avatar);
  r->bindSocialDriver();
  if(resumed||!r->storyReadAt)r->refreshStoryProgress();
  r->refreshGuildState();
  if(r->socialDriverBindings&&r->guildUnlocked()&&!r->guildButtonVisible){
   auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
   auto root=child(scene,1);
   auto guild=root?reinterpret_cast<void *(*)(void *,const std::string &)>(r->image+0x15a0ec)(root,"button_guild"):nullptr;
   if(guild&&api&&reinterpret_cast<bool(*)(void *,std::uint32_t)>(r->image+0x41161c)(api,16)){
    reinterpret_cast<void(*)(void *,bool)>(r->image+0x9f5438)(guild,true);
    r->guildButtonVisible=true;
   }
  }
  // The quick-message layer is always present. It blocks walking only while visible.
  if(!r->townLandmarkLayout||!avatar||!saomd::scoutRead<std::uint8_t>(scene,0x36c)||
     !saomd::scoutRead<std::uint8_t>(footer,0x6c8)||(chat&&visible(chat))||(quickChat&&visible(quickChat))){
   dismissTownShortcut(r);
   r->townWalking.reset();return;
  }
  const auto width=saomd::scoutRead<float>(world,0x2c8);
  const auto depth=saomd::scoutRead<float>(world,0x2cc);
  const auto slope=reinterpret_cast<float(*)()>(r->image+0x15c84c)();
  const auto point=saomd::townWalkPoint(saomd::scoutRead<float>(avatar,0x80),saomd::scoutRead<float>(avatar,0x88),
   saomd::scoutRead<float>(world,0x2c0),saomd::scoutRead<float>(world,0x2c4),width,depth,slope);
  ++r->townWalkSamples;
  if(r->townPrompt&&saomd::townLandmark(point)!=r->townPromptShortcut)dismissTownShortcut(r);
  promptTownShortcut(r,scene,r->townWalking.observe(point));
 }catch(...){}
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
bool partyProfileMatches(Runtime *r,const void *api,std::uint64_t uid){
 if(!NSThread.isMainThread||!api||!uid||uid!=r->partyProfileUid||
    uid!=saomd::scoutRead<uint64_t>(api,0x80)||!r->partyProfileEnrollment.length)return false;
 auto owner=[r->client existingPublicOwner:nil];
 auto state=[r->tutorialLedger snapshotForOwner:owner[@"player_id"]];
 return owner&&[owner isEqual:r->partyProfileOwner]&&[state[@"enrollment"]isEqual:r->partyProfileEnrollment]&&
   ( [state[@"phase"]isEqual:@"ACCOUNT_BOUND"]||[state[@"phase"]isEqual:@"COMPLETE"]);
}
void resetOwnedTutorialProfile(void *api){
 auto invocation=gum_interceptor_get_current_invocation();
 auto r=static_cast<Runtime *>(gum_invocation_context_get_replacement_data(invocation));
 auto caller=reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(invocation))-r->image;
 bool preserve=false;
 if(saomd::tutorialProfileResetCaller(caller)&&NSThread.isMainThread&&api&&
    reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)()==api&&r->current()){
  const auto uid=saomd::scoutRead<std::uint64_t>(api,0x80);
  const auto state=[r->tutorialLedger snapshotForOwner:r->partyProfileOwner[@"player_id"]];
  const auto registration=state[@"original_registration"];
  bool fresh=[state[@"phase"]isEqual:@"ACCOUNT_BOUND"]&&[state[@"original_flow_revision"]isEqual:@1]&&
    ![state[@"device_transfer"]isEqual:@YES]&&
    [registration[@"player_id"]isEqual:r->partyProfileOwner[@"player_id"]]&&
    [registration[@"player_code"]isEqual:r->partyProfileOwner[@"player_code"]];
  preserve=saomd::preserveTutorialProfileOnReset(caller,fresh,![state[@"tutorial_ids"]containsObject:@2],
    partyProfileMatches(r,api,uid)&&r->inventory(api));
 }
 if(!preserve){r->originalProfileReset(api);return;}
 {
  saomd::RetainedTutorialProfile owned(api);
  r->originalProfileReset(api);
 }
 ++r->preservedTutorialProfiles;
}
NSDictionary *ownedPartyCheckpoint(Runtime *r,std::uint64_t uid){
 auto checkpoint=[[SAOProfileResumeCheckpoint alloc]initWithURL:SAOProfileStateURL(@"owned-profile-resume-v1.json")];
 NSDictionary *saved=[checkpoint readOwner:r->partyProfileOwner enrollment:r->partyProfileEnrollment error:nil];
 return [saved[@"payload"][@"user"][@"info"][@"id"]isEqual:@(uid)]?saved:nil;
}
bool restoreOwnedPartyRegistry(Runtime *r,void *api,std::uint64_t uid,NSDictionary *saved){
 @try{try{
  auto registry=static_cast<unsigned char *>(api)+0xf8;
  auto begin=saomd::scoutRead<std::uintptr_t>(registry,0);
  auto end=saomd::scoutRead<std::uintptr_t>(registry,8);
  auto capacity=saomd::scoutRead<std::uintptr_t>(registry,16);
  if(begin!=end||capacity<end||begin%8||capacity%8||(!begin&&capacity))return false;
  if(!r->inventory(api,false,false))return false;
  NSDictionary *formation=saved[@"formation"];
  NSDictionary *info=saved[@"payload"][@"user"][@"info"];
  NSArray *rows=formation[@"formations"];
  auto user=saomd::scoutRead<const void *>(api,0x60);
  if(!user||![info[@"id"]isEqual:@(uid)]||saomd::scoutRead<std::uint64_t>(user,0)!=uid||
     ![formation[@"selected_formation"]isEqual:@(saomd::scoutRead<std::uint32_t>(user,0x90))]||
     ![saved[@"preferences"][@"OfflinePartyId"]isEqual:formation[@"selected_formation"]]||
     ![rows isKindOfClass:NSArray.class]||!rows.count||rows.count>128)return false;
  auto roster=partyRoster(r,api);
  auto alloc=reinterpret_cast<void *(*)(size_t)>(r->image+0xdaf400);
  auto free=reinterpret_cast<void (*)(void *)>(r->image+0xdaf3d0);
  using Model=std::unique_ptr<void,decltype(free)>;
  Model storage(alloc(rows.count*sizeof(void *)),free);
  if(!storage)return false;
  auto pointers=static_cast<void **>(storage.get());
  std::vector<Model> models;
  auto number=[](id value)->uint32_t{
   if(![value isKindOfClass:NSNumber.class]||[value doubleValue]!=[value longLongValue]||
      [value longLongValue]<0||[value longLongValue]>INT32_MAX)throw std::invalid_argument("Invalid saved party field");
   return [value unsignedIntValue];
  };
  for(NSDictionary *row in rows){
   auto id=number(row[@"id"]);
   NSArray *characters=row[@"characters"],*assists=row[@"assists"];
   if(![characters isKindOfClass:NSArray.class]||![assists isKindOfClass:NSArray.class]||
      characters.count!=3||assists.count!=3)return false;
   Model model(alloc(0x28),free);
   if(!model)return false;
   auto bytes=static_cast<unsigned char *>(model.get());
   std::memset(bytes,0,0x28);
   std::memcpy(bytes,&id,4);
   std::memcpy(bytes+8,&uid,8);
   for(unsigned i=0;i<3;++i){
    auto character=number(characters[i]),assist=number(assists[i]);
    std::memcpy(bytes+0x10+4*i,&character,4);
    std::memcpy(bytes+0x1c+4*i,&assist,4);
   }
   pointers[models.size()]=model.get();
   models.push_back(std::move(model));
  }
  std::array<void **,3> vector{pointers,pointers+models.size(),pointers+models.size()};
  alignas(8) unsigned char view[0x110]{};
  std::memcpy(view+0x60,&user,8);
  std::memcpy(view+0x80,&uid,8);
  std::memcpy(view+0xf8,vector.data(),sizeof(vector));
  if(![SAONativeFormationWitness(saomd::readNativeFormations(view,roster))isEqual:formation])return false;
  // Publish the validated rows only to the empty normal registry. The
  // selection, roster, equipment, extra parties and stored save stay intact.
  std::memcpy(registry,vector.data(),sizeof(vector));
  storage.release();
  for(auto &model:models)model.release();
  if(begin)free(reinterpret_cast<void *>(begin));
  return true;
 }catch(...){return false;}}@catch(NSException *){return false;}
}
bool preparePartyRead(Runtime *r,void *api,uint64_t uid){
 auto user=saomd::scoutRead<const void *>(api,0x60);
 if(!user||saomd::scoutRead<uint64_t>(user,0)!=uid){r->partyReadPhase=@"party-user-loading";return false;}
 if(r->inventory(api))return true;
 if(!r->inventory(api,false,false)){r->partyReadPhase=@"party-inventory-loading";return false;}
 NSDictionary *saved=ownedPartyCheckpoint(r,uid);
 if(!saved){r->partyReadPhase=@"party-checkpoint-missing";return false;}
 if(!restoreOwnedPartyRegistry(r,api,uid,saved)){r->partyReadPhase=@"party-formation-rejected";return false;}
 ++r->tutorialPartyRestores;
 return true;
}
struct ScopedPartyRead {
 Runtime *runtime;
 void *prior;
 ScopedPartyRead(Runtime *r,void *api):runtime(r),prior(r->partyInventoryReadApi){r->partyInventoryReadApi=api;}
 ~ScopedPartyRead(){runtime->partyInventoryReadApi=prior;}
};
void retryPartyRead(Runtime *r,void *api,uint64_t uid,
                    std::shared_ptr<saomd::NativeCallback> completion,unsigned remaining){
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,100*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
  if(reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)()!=api||!partyProfileMatches(r,api,uid))return;
  if(!preparePartyRead(r,api,uid)){
   if(remaining>1){retryPartyRead(r,api,uid,completion,remaining-1);return;}
   ++r->inventoryRejections;
   sao_record_bridge_diagnostics();
   completion->invoke<OwnedVector *,OwnedVector *,bool,const std::string &>(
     nullptr,nullptr,false,std::string("Owned party data unavailable"));
   return;
  }
  restoreAssistEligibility(r,api);
  auto base=static_cast<unsigned char *>(api);
  ScopedPartyRead read(r,api);
  r->partyReadPhase=@"ready-after-transition";
  completion->invoke<OwnedVector *,OwnedVector *,bool,const std::string &>(
    reinterpret_cast<OwnedVector *>(base+0xf8),reinterpret_cast<OwnedVector *>(base+0x110),true,std::string());
  sao_record_bridge_diagnostics();
 });
}
void partyRead(void *driver,const std::string &,const std::string &,std::uint64_t uid,const void *reply,bool){
 auto r=context();++r->partyReads;auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
 auto closure=reply?saomd::scoutRead<const void *>(reply,24):nullptr;
 // Preserve the native callback container. The stock thunk takes this
 // pointer in x4 and invokes the correct libc++ callback layout itself.
 auto deliver=reinterpret_cast<void (*)(const void *,OwnedVector *,OwnedVector *,bool,const std::string &)>(r->image+0x1d8504);
 auto reject=[&](NSString *phase){r->partyReadPhase=phase;++r->inventoryRejections;sao_record_bridge_diagnostics();if(closure)deliver(reply,nullptr,nullptr,false,std::string("Owned party data unavailable"));};
 if(!NSThread.isMainThread||!api||!closure){reject(@"party-callback-missing");return;}
 if(saomd::scoutRead<std::uintptr_t>(closure,0)!=r->image+0x11b89b8||
    saomd::scoutRead<const void *>(closure,8)!=api){reject(@"party-callback-owner");return;}
 if(driver!=saomd::scoutRead<void *>(api,0x10)||!uid||uid!=saomd::scoutRead<std::uint64_t>(api,0x80)){
  reject(@"party-driver-identity");return;
 }
 if(!partyProfileMatches(r,api,uid)){reject(@"party-account-binding");return;}
 auto normal=reinterpret_cast<OwnedVector *>(static_cast<unsigned char *>(api)+0xf8);
 auto extra=reinterpret_cast<OwnedVector *>(static_cast<unsigned char *>(api)+0x110);
 if(preparePartyRead(r,api,uid)){
  r->partyReadPhase=@"ready";
  restoreAssistEligibility(r,api);
  // Original4277f8 explicitly skips vector assignment for these exact native
  // registry addresses. The following inventory utility is intercepted below
  // to avoid the offline equipment consumer's destructive400988 refresh.
  ScopedPartyRead read(r,api);
  deliver(reply,normal,extra,true,std::string());
  sao_record_bridge_diagnostics();
  return;
 }
 // The starter fight can schedule this before the ordinary profile refresh.
 // Wait for the same bound account to finish populating its native vectors.
 try{
  auto completion=std::make_shared<saomd::NativeCallback>(reply,reinterpret_cast<void *>(r->image+0x11b89b8));
  ++r->partyTransitionRetries;
  retryPartyRead(r,api,uid,std::move(completion),20);
 }catch(...){reject(@"party-callback-retain");}
}
void combinedRead(void *api,CombinedReply reply,bool){
 auto r=context();++r->inventoryReads;
 auto currentAPI=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();
 bool valid=NSThread.isMainThread&&api==currentAPI&&api&&
   (r->partyInventoryReadApi==api||r->valid(saomd::scoutRead<void *>(api,0x10),saomd::scoutRead<std::uint64_t>(api,0x80)))&&r->inventory(api);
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
 if(owned&&(id==1||id==16))r->refreshStoryProgress();
 if(owned&&id==16)result=r->originalSocialTransport&&r->guildUnlocked();
 if(owned&&id==1){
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
 const bool floorParty=requested==saomd::shadowyCastlePartyId;
 if(!floorParty&&(requested<1||requested>10))return false;
 auto existing=reinterpret_cast<void *(*)(void *,uint32_t)>(r->image+0x4024a0)(api,requested);
 if(!existing||existing==draft)return false;
 const bool guildCastle=floorParty&&sao_is_guild_castle_formation(api,existing);
 if(floorParty&&(guildCastle?!sao_can_edit_guild_castle_formation():
               selectedEvent(r)!=saomd::shadowyCastleEvent))return false;
 auto roster=partyRoster(r,api);
 auto state=saomd::readNativeFormations(api,roster);
 auto draftOwner=saomd::scoutRead<uint64_t>(draft,8);
 if(draftOwner&&draftOwner!=state.owner)return false;
 // The original Floor Clearing picker owns a temporary party in GameApi's
 // extra party vector. It must never resolve to a regular formation.
 if(floorParty&&((!guildCastle&&saomd::scoutRead<uint64_t>(existing,8)!=state.owner)||
    std::any_of(state.formations.begin(),state.formations.end(),
                [requested](const auto &row){return row.id==requested;})))return false;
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
 const bool hasRequiredMembers=guildCastle?saomd::scoutRead<uint32_t>(draft,0x10)!=0:floorParty?!main.empty():
    (!(select||requested==state.selected)||saomd::scoutRead<uint32_t>(draft,0x10));
 return hasRequiredMembers&&
        std::none_of(assist.begin(),assist.end(),[&](auto id){return main.count(id);});
}
void partyEdit(void *driver,const std::string &route,const std::string &key,std::uint64_t uid,const saomd::NativeValueMap &body,PartyReply reply,bool report){
 auto r=context();bool accepted=false,floorParty=false,guildCastle=false;
 @try{try{
  if(r->valid(driver,uid)&&route=="party"&&!sao_gameplay_delivery_pending()){
   auto api=ownedPartyApi(r);
   auto closure=saomd::scoutRead<const void *>(&reply,24);
   if(api&&closure&&saomd::scoutRead<uintptr_t>(closure,0)==r->image+0x11b8b38&&
      saomd::scoutRead<const void *>(closure,8)==api){
    auto draft=saomd::scoutRead<const void *>(closure,0x10);
    if(draft&&saomd::scoutRead<uint32_t>(draft,0)==saomd::shadowyCastlePartyId){
     auto existing=reinterpret_cast<const void *(*)(void *,uint32_t)>(r->image+0x4024a0)(api,saomd::shadowyCastlePartyId);
     guildCastle=sao_is_guild_castle_formation(api,existing);
    }
    floorParty=draft&&saomd::scoutRead<uint32_t>(draft,0)==saomd::shadowyCastlePartyId&&
      selectedEvent(r)==saomd::shadowyCastleEvent;
    if(floorParty)++r->floorPartyRequests;
    accepted=validPartyEdit(r,api,draft,body,saomd::scoutRead<uint8_t>(closure,0x18)!=0);
   }
  }
 }catch(...){}}@catch(NSException *){}
 if(!accepted){++r->rejections;if(reply)reply(false,-1);return;}
 if(guildCastle){
  if(reply)reply(true,0);
  sao_publish_guild_castle_formation();
  return;
 }
 // The native write persists the three slots and feeds the original
 // GameApi callback, which applies them to this one formation.
 r->originalPartyEdit(driver,route,key,uid,body,std::move(reply),report);
 if(floorParty)++r->floorPartyEdits;
 else{++r->partyEdits;checkpointParty(r);}
}
void scout(void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,ScoutReply reply){
 auto r=context();if(!r->valid(driver,uid)){++r->rejections;saomd::LotteryPointers rows;saomd::ScoutLocks locks;reply(rows,false,locks);return;}
 ++r->reads;
 const bool recordCrystalsOnly=prefix=="lottery/active-list/203";
 const bool scoped=!recordCrystalsOnly&&r->scoutEventDeadline>NSProcessInfo.processInfo.systemUptime;
 const auto event=scoped?r->pendingScoutEvent:0;
 r->pendingScoutEvent=0;
 r->activeScoutEvent=event;
 r->activeRecordCrystalScout=recordCrystalsOnly;
 if(!sao_request_original_scout_list(r->client,&reply,r->image,@{},r->tutorialLedger,event,recordCrystalsOnly)){
  if(recordCrystalsOnly)++r->recordCrystalScoutFailures;
  r->activeScoutEvent=0;r->activeRecordCrystalScout=false;
  ++r->rejections;saomd::LotteryPointers rows;saomd::ScoutLocks locks;reply(rows,false,locks);
 }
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
void recordCrystalSelection(void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,
                            SAORecordCrystalSelectionReply reply){
 auto r=context();
 if(!r->valid(driver,uid)||!r->activeRecordCrystalScout){
  r->originalRecordCrystalSelection(driver,prefix,key,uid,std::move(reply));return;
 }
 const auto banner=sao_original_record_crystal_selection_banner(&reply,r->image);
 NSString *owner=[r->client existingPublicOwner:nil][@"player_id"];
 NSDictionary *quote=banner?SAOShownRecordCrystalQuote(owner,banner):nil;
 if(!quote||prefix!="lottery/selection-item-list/"+std::to_string(banner)||
    !sao_deliver_original_record_crystal_selection(&reply,r->image,quote)){
  ++r->recordCrystalSelectionFailures;
  if(reply)reply(nullptr,false);
 }else ++r->recordCrystalSelectionLoads;
 sao_record_bridge_diagnostics();
}
void draw(void *driver,const std::string &prefix,const std::string &key,std::uint64_t uid,const saomd::NativeValueMap &body,DrawReply reply){
 auto r=context();if(!r->valid(driver,uid)){r->originalDraw(driver,prefix,key,uid,body,std::move(reply));return;}
 auto held=std::make_shared<DrawReply>(std::move(reply));
 if(r->drawBusy||!r->scoutJournal||sao_gameplay_delivery_pending()){sao_fail_original_scout_draw(held.get(),r->image);return;}
 r->drawBusy=true;++r->drawRequests;r->drawPhase=@"verify-existing-resources";
 NSDictionary *owner=[r->client existingPublicOwner:nil];
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();auto user=saomd::scoutRead<const void *>(api,0x60);
 const auto event=r->activeScoutEvent;
 const bool recordCrystalsOnly=r->activeRecordCrystalScout;
 auto reject=^{
  r->drawBusy=false;++r->drawFailures;r->drawPhase=@"unsupported-selection";
  sao_fail_original_scout_draw(held.get(),r->image);
 };
 NSDictionary *recordOffer=nil,*recordChoice=nil;
 if(recordCrystalsOnly){
  SAOOriginalScoutDrawHeader header{};
  if(sao_original_scout_draw_header(held.get(),r->image,&header)&&header.count==1)
   recordOffer=SAOShownRecordCrystalQuote(owner[@"player_id"],header.banner);
  if(!recordOffer||[recordOffer[@"lottery_type"]unsignedIntValue]!=header.route){reject();return;}
  if(header.route==15||header.route==16){
   recordChoice=sao_record_crystal_requested_choice(recordOffer,body);
   if(!recordChoice){reject();return;}
  }
 }
 BOOL(^current)(void)=^BOOL{return r->valid(driver,uid)&&[[r->client existingPublicOwner:nil]isEqual:owner]&&
  saomd::scoutRead<const void *>(api,0x60)==user&&r->activeScoutEvent==event&&r->activeRecordCrystalScout==recordCrystalsOnly;};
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
    sao_record_bridge_diagnostics();
  };
  if(recordCrystalsOnly){
    const auto drawEvent=[recordOffer[@"event_id"]unsignedIntValue];
    const auto selected=[recordChoice[@"item_id"]unsignedIntValue];
    if(drawEvent&&[recordOffer[@"kind"]isEqual:@"weapon"]&&
       sao_request_original_weapon_crystal_draw(r->client,held.get(),r->image,recordOffer,selected,current,
        ^BOOL{return current()&&sao_scout_resources_ready();},finished))return;
    if(drawEvent&&[recordOffer[@"kind"]isEqual:@"character"]){
     if(recordChoice){
      const SAOSelectedCharacterCrystalDraw selection{drawEvent,selected,[recordChoice[@"quote_banner_id"]unsignedIntValue]};
      if(sao_request_original_selected_character_crystal_draw(r->client,r->scoutJournal,held.get(),r->image,selection,current,resources,finished))return;
     }else if(sao_request_original_scout_draw(r->client,r->scoutJournal,held.get(),r->image,drawEvent,true,current,resources,finished))return;
    }
    reject();return;
  }
  if(sao_request_original_tutorial_scout(r->client,r->tutorialLedger,held.get(),r->image,current,resources,finished))return;
  if(sao_request_original_weapon_draw(r->client,held.get(),r->image,current,^BOOL{return current()&&sao_scout_resources_ready();},finished))return;
  if(!sao_request_original_scout_draw(r->client,r->scoutJournal,held.get(),r->image,event,false,current,resources,finished))reject();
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
void floorRewardButton(void *layer,void *button,unsigned touch){
 auto r=context();
 if(!NSThread.isMainThread||!layer||selectedEvent(r)!=saomd::shadowyCastleEvent){
  r->originalFloorRewardButton(layer,button,touch);
  return;
 }
 // The offline scene omits the online reward child. Open the original solo
 // DungeonDetailWindow with the same modal lifecycle used by dungeon buttons.
 auto methods=saomd::scoutRead<const void *>(layer,0);
 if(touch!=2||saomd::scoutRead<uint8_t>(layer,0x2e8)||
    !saomd::scoutRead<bool(*)(const void *)>(methods,0x168)(layer))return;
 auto parent=saomd::scoutRead<void *(*)(const void *)>(methods,0x248)(layer);
 if(!parent)return;
 auto modal=reinterpret_cast<void *(*)()>(r->image+0xd6c64)();
 if(!modal||saomd::scoutRead<std::uintptr_t>(modal,0)!=r->image+0x10ce8c0)return;
 auto layout=reinterpret_cast<void *(*)(void *)>(r->image+0x4539fc)(modal);
 if(layout){
  const std::string label="text_title",title="Shadowy Castle in the Night";
  reinterpret_cast<void(*)(void *,const std::string &,const std::string &)>(r->image+0x2795a0)(layout,label,title);
  const std::string closeName="button_close";
  auto close=reinterpret_cast<void *(*)(void *,const std::string &)>(r->image+0x32c10)(layout,closeName);
  if(close){
   // The solo window's original X broadcasts BackButtonEvent, which is also
   // handled by the underlying Extra Quest scene. Dismiss this window directly.
   auto dismiss=reinterpret_cast<void(*)(void *)>(r->image+0x453efc);
   std::function<void(void *,int)> closeRewards=[modal,dismiss](void *,int event){
    if(event==2&&saomd::scoutRead<uint8_t>(modal,0x6f8)==1)dismiss(modal);
   };
   reinterpret_cast<void(*)(void *,const std::function<void(void *,int)> &)>(r->image+0x946380)(close,closeRewards);
   // The standalone native window is normally reused after it hides. We
   // create one per opening, so remove this node after its close animation.
   auto remove=reinterpret_cast<void(*)(void *)>(r->image+0x9f6310);
   std::function<void()> onClosed=[modal,remove]{remove(modal);};
   auto closeCompletion=static_cast<unsigned char *>(modal)+0x6b8;
   reinterpret_cast<void(*)(void *,std::function<void()> &&)>(r->image+0x4047c)(closeCompletion,std::move(onClosed));
  }
 }
 reinterpret_cast<void(*)(void *)>(r->image+0x453a54)(modal);
 auto parentMethods=saomd::scoutRead<const void *>(parent,0);
 saomd::scoutRead<void(*)(void *,void *,int)>(parentMethods,0x1f8)(parent,modal,700);
 ++r->soloFloorRewardOpens;
}
BOOL handleEventNotice(Runtime *r,std::uintptr_t site){
 if(!r)return NO;
 // Original BoB Rules and ordinary Event Details each post either the
 // announcement or fallback event message. Use their selected event in both cases.
 switch(site){
  case 0x2ea6d0: // button_medal_scout_s, _m, and _s_story_ranking
   if(NSThread.isMainThread&&r->current())prepareEventScout(r,selectedEvent(r));
   return NO; // Preserve the original event Scout scene transition.
  case 0x2c59b8: case 0x2c5a0c: // button_pvp_rule
  case 0x2ea12c: case 0x2ea180: // button_event_detail
  case 0x2ea86c: case 0x2ea8c0: // button_event_detail on alternate layouts
   if(NSThread.isMainThread&&r->current()){
    const auto event=selectedEvent(r);
    if(sao_open_guild_ranking_page(event)){++r->eventNoticeOpens;return YES;}
    const BOOL shown=event==chaosDrakeEvent?sao_present_event_notice_page(event,NO):
      sao_present_event_notice_with_ep_exchange(event,r->client,eventScoutOpener(r));
    if(shown){++r->eventNoticeOpens;return YES;}
   }
   break;
 }
 return NO;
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
BOOL SAOHandleAccountMenuEvent(std::uintptr_t site){return handleEventNotice(installed,site);}
extern "C" void *sao_install_account_menu_runtime(void *interceptor,std::uintptr_t image,SAOBackendClient *client,BOOL(^current)(void),SAOStartupLedger *ledger){
 if(installed)return installed;if(!interceptor||!image||!client||!current||!NSThread.isMainThread||!current())return nullptr;
 auto r=new Runtime;r->gum=static_cast<GumInterceptor *>(interceptor);r->image=image;r->client=client;r->current=[current copy];r->tutorialLedger=ledger;
 auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();if(!api||!r->inventory(api,true)){delete r;return nullptr;}
 r->partyProfileOwner=[[client existingPublicOwner:nil]copy];
 r->partyProfileEnrollment=[[ledger snapshotForOwner:r->partyProfileOwner[@"player_id"]][@"enrollment"]copy];
 r->partyProfileUid=saomd::scoutRead<uint64_t>(api,0x80);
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
 if(ok){
  r->townListeners[0]=gum_make_call_listener(captureNativeObject,leaveTownUpdate,r,nullptr);
  r->townListeners[1]=gum_make_call_listener(enterTownChatToggle,leaveTownChatToggle,r,nullptr);
  const std::array<std::uintptr_t,2> townSites{0x1409e4,0xfd734};
  for(unsigned i=0;i<townSites.size()&&ok;++i)
   ok=r->townListeners[i]&&gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+townSites[i]),r->townListeners[i],nullptr)==GUM_ATTACH_OK;
 }
 if(ok){
  r->profileListeners[0]=gum_make_call_listener(captureNativeObject,leaveOwnStatusSetup,r,nullptr);
  r->profileListeners[1]=gum_make_call_listener(captureEditProfileLookup,leaveOwnStatusLookup,r,nullptr);
  r->profileListeners[2]=gum_make_call_listener(captureNativeObject,leaveStatusTitle,r,nullptr);
  r->profileListeners[3]=gum_make_call_listener(captureNativeObject,leaveEquippedTitle,r,nullptr);
  const std::array<std::uintptr_t,4> profileSites{0x71384c,0x712714,0x713030,0x464e08};
  for(unsigned i=0;i<profileSites.size()&&ok;++i)
   ok=r->profileListeners[i]&&gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+profileSites[i]),r->profileListeners[i],nullptr)==GUM_ATTACH_OK;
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
  if(r->originalExchangeWrite){
   gpointer original=nullptr;
   auto site=reinterpret_cast<void *>(image+0x104c54);
   if(gum_interceptor_replace(r->gum,site,reinterpret_cast<void *>(populateEpMarket),&original,&options)==GUM_REPLACE_OK){
    r->originalPopulateEpMarket=reinterpret_cast<void(*)(void *)>(original);
    if(!original)gum_interceptor_revert(r->gum,site);
   }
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
  gpointer rewards=nullptr;
  auto rewardSite=reinterpret_cast<void *>(image+0x2c5a68);
  if(gum_interceptor_replace(r->gum,rewardSite,reinterpret_cast<void *>(bobRewards),&rewards,&options)==GUM_REPLACE_OK){
   if(rewards)r->originalBoBRewards=reinterpret_cast<Runtime::BoBRewards>(rewards);
   else gum_interceptor_revert(r->gum,rewardSite);
  }
 }
 if(ok){
  gpointer button=nullptr;
  auto buttonSite=reinterpret_cast<void *>(image+0x2ea3e8);
  if(gum_interceptor_replace(r->gum,buttonSite,reinterpret_cast<void *>(floorRewardButton),&button,&options)==GUM_REPLACE_OK){
   if(button)r->originalFloorRewardButton=reinterpret_cast<decltype(r->originalFloorRewardButton)>(button);
   else gum_interceptor_revert(r->gum,buttonSite);
  }
 }
 if(ok){
  const std::array<std::uintptr_t,2> titleSites{0x407abc,0x407d00};
  const std::array<Runtime::TitleAction,2> actions{setTitle,removeTitle};
  for(unsigned i=0;i<titleSites.size();++i){
   gpointer original=nullptr;
   auto site=reinterpret_cast<void *>(image+titleSites[i]);
   if(gum_interceptor_replace(r->gum,site,reinterpret_cast<void *>(actions[i]),&original,&options)!=GUM_REPLACE_OK)break;
   if(!original){gum_interceptor_revert(r->gum,site);break;}
   r->originalTitles[i]=reinterpret_cast<Runtime::TitleAction>(original);
  }
  if(!r->originalTitles[1]&&r->originalTitles[0]){
   gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+titleSites[0]));
   r->originalTitles[0]=nullptr;
  }
 }
 if(ok){
  auto commentSite=reinterpret_cast<void *>(image+0x40f15c);
  gpointer original=nullptr;
  if(gum_interceptor_replace(r->gum,commentSite,reinterpret_cast<void *>(sendComment),&original,&options)==GUM_REPLACE_OK){
   if(original)r->originalSendComment=reinterpret_cast<Runtime::SendComment>(original);
   else gum_interceptor_revert(r->gum,commentSite);
  }
 }
 if(!ok&&r->bannerLookupListener)gum_interceptor_detach(r->gum,r->bannerLookupListener);
 if(!ok&&r->bannerListener)gum_interceptor_detach(r->gum,r->bannerListener);
 if(!ok)for(auto listener:r->footerListeners)if(listener)gum_interceptor_detach(r->gum,listener);
 if(!ok)for(auto listener:r->townListeners)if(listener)gum_interceptor_detach(r->gum,listener);
 if(!ok)for(auto listener:r->profileListeners)if(listener)gum_interceptor_detach(r->gum,listener);
 if(!ok)for(unsigned i=0;i<sites.size();++i)if(r->hooks[i])gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+sites[i]));
 gum_interceptor_end_transaction(r->gum);
 if(!ok){
  for(auto listener:r->footerListeners)if(listener)g_object_unref(listener);
  for(auto listener:r->townListeners)if(listener)g_object_unref(listener);
  for(auto listener:r->profileListeners)if(listener)g_object_unref(listener);
  if(r->bannerListener)g_object_unref(r->bannerListener);
  if(r->bannerLookupListener)g_object_unref(r->bannerLookupListener);
  delete r;
  return nullptr;
 }
 installed=r;
 auto installOptional=[&](std::uintptr_t offset,auto replacement,auto &original){
  auto site=reinterpret_cast<void *>(image+offset);
  gpointer saved=nullptr;
  if(gum_interceptor_replace(r->gum,site,reinterpret_cast<void *>(replacement),&saved,&options)==GUM_REPLACE_OK){
   if(saved)original=reinterpret_cast<std::decay_t<decltype(original)>>(saved);
   else gum_interceptor_revert(r->gum,site);
  }
 };
 installOptional(0x20fbb0,scoutDetailsButton,r->originalScoutDetails);
 installOptional(0x20fae4,scoutCrystalButton,r->originalScoutCrystalButton);
 if(r->originalScoutCrystalButton)installOptional(0x20b480,scoutLayout,r->originalScoutLayout);
 installOptional(0x1e0ab8,recordCrystalSelection,r->originalRecordCrystalSelection);
 installOptional(0x184fb4,scoutFeatured,r->originalScoutFeatured);
 installOptional(0x4460a8,costumeResult,r->originalCostumeResult);
 installOptional(0x3fda10,resetOwnedTutorialProfile,r->originalProfileReset);
 gpointer updateMaterial=nullptr;
 auto materialSite=reinterpret_cast<void *>(image+0x3ff644);
 if(gum_interceptor_replace(r->gum,materialSite,reinterpret_cast<void *>(updatePersonalMaterial),&updateMaterial,&options)==GUM_REPLACE_OK){
  if(updateMaterial)r->originalUpdateMaterial=reinterpret_cast<Runtime::UpdateMaterial>(updateMaterial);
  else gum_interceptor_revert(r->gum,materialSite);
 }
 gpointer social=nullptr;
 const auto socialSite=reinterpret_cast<void *>(image+saomd::socialTransportSite);
 if(gum_interceptor_replace(r->gum,socialSite,reinterpret_cast<void *>(socialTransport),&social,&options)==GUM_REPLACE_OK){
  if(social)r->originalSocialTransport=reinterpret_cast<Runtime::SocialTransport>(social);
  else gum_interceptor_revert(r->gum,socialSite);
 }
 if(r->originalSocialTransport){
  gpointer open=nullptr,event=nullptr;
  auto openSite=reinterpret_cast<void *>(image+0xf0c10);
  auto eventSite=reinterpret_cast<void *>(image+0xf012c);
  gum_interceptor_begin_transaction(r->gum);
  const bool openHook=gum_interceptor_replace(r->gum,openSite,reinterpret_cast<void *>(castleInviteOpen),&open,&options)==GUM_REPLACE_OK;
  const bool eventHook=gum_interceptor_replace(r->gum,eventSite,reinterpret_cast<void *>(castleInviteGuildEvent),&event,&options)==GUM_REPLACE_OK;
  if(openHook&&eventHook&&open&&event){
   r->originalCastleInviteOpen=reinterpret_cast<decltype(r->originalCastleInviteOpen)>(open);
   r->originalCastleInviteGuildEvent=reinterpret_cast<decltype(r->originalCastleInviteGuildEvent)>(event);
  }else{
   if(openHook)gum_interceptor_revert(r->gum,openSite);
   if(eventHook)gum_interceptor_revert(r->gum,eventSite);
  }
  gum_interceptor_end_transaction(r->gum);
 }
 gpointer daily=nullptr;
 auto dailySite=reinterpret_cast<void *>(image+0x140cf4);
 if(gum_interceptor_replace(r->gum,dailySite,reinterpret_cast<void *>(townDailyBonus),&daily,&options)==GUM_REPLACE_OK){
  if(daily)r->originalTownDailyBonus=reinterpret_cast<decltype(r->originalTownDailyBonus)>(daily);
  else gum_interceptor_revert(r->gum,dailySite);
 }
 r->bindSocialDriver();
 r->gameplay=sao_install_gameplay_runtime(interceptor,image,client,current);
 r->skill=sao_install_skill_runtime(interceptor,image,client,current);
 r->quests=sao_install_quest_progress_runtime(interceptor,image,client,current);
 r->rank=sao_install_quest_rank_runtime(interceptor,image,client,current);
 dispatch_async(dispatch_get_main_queue(),^{r->refreshTownPromos();});
 return r;
}
extern "C" BOOL sao_account_menu_adopt_verified_roster(void *value){
 auto r=static_cast<Runtime *>(value);if(!r||r!=installed||!NSThread.isMainThread||!r->current())return NO;
 auto api=reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)();return api&&r->inventory(api,true);
}
extern "C" NSDictionary *sao_account_menu_runtime_status(void *value){
 auto r=static_cast<Runtime *>(value);if(!r)return @{@"active":@NO};
 NSMutableDictionary *state=[@{@"active":@YES,@"hooks":@19,@"notice_opens":@(r->noticeOpens),@"notice_failures":@(r->noticeFailures),@"footer_touch_ends":@(r->footerTouchEnds),@"footer_refreshes":@(r->footerRefreshes),@"footer_entries_restored":@(r->footerEntries),@"footer_rejections":@(r->footerRejections),@"party_reads":@(r->partyReads),@"inventory_reads":@(r->inventoryReads),@"inventory_rejections":@(r->inventoryRejections),@"party_requests":@(r->partyRequests),@"party_acknowledgements":@(r->partyAcknowledgements),@"feature_checks":@(r->releaseChecks),@"owned_feature_checks":@(r->ownedFeatureChecks),@"reads":@(r->reads),@"claim_requests":@(r->mutations),@"rejections":@(r->rejections),@"draw_hook_active":@(r->hooks[12]),@"draw_phase":r->drawPhase,@"draw_requests":@(r->drawRequests),@"draw_deliveries":@(r->drawDeliveries),@"draw_failures":@(r->drawFailures),@"shop_hook_active":@NO}mutableCopy];
 state[@"social_transport_active"]=@(r->originalSocialTransport!=nullptr);
 state[@"social_driver_bindings"]=@(r->socialDriverBindings);
 state[@"social_requests"]=@(r->socialRequests);
 state[@"castle_invite_popup_hook"]=@(r->originalCastleInviteOpen!=nullptr);
 state[@"castle_invite_opens"]=@(r->castleInviteOpens);
 state[@"castle_invite_lists"]=@(r->castleInviteLists);
 state[@"castle_invite_failures"]=@(r->castleInviteFailures);
 state[@"daily_bonus"]=@{@"hook":@(r->originalTownDailyBonus!=nullptr),@"checks":@(r->dailyBonusChecks),
  @"presentations":@(r->dailyBonusPresentations),@"failures":@(r->dailyBonusFailures)};
 state[@"social_failures"]=@(r->socialFailures);
 state[@"owned_current_user_refreshes"]=@(r->currentUserCacheReplies);
 state[@"floor_party_requests"]=@(r->floorPartyRequests);
 state[@"profile_edit_buttons_enabled"]=@(r->profileButtonsEnabled);
 state[@"profile_editor_opens"]=@(r->profileEditorOpens);
 state[@"display_titles_saved"]=@(r->displayTitlesSaved);
 state[@"display_title_labels_bound"]=@(r->displayTitleLabels);
 state[@"town_title_renderer"]=r->townTitleRenderer?:@{};
 state[@"town_interaction"]=@{@"chat_room_connected":@(r->townChatConnected),@"chat_button_enables":@(r->townChatEnables),
  @"chat_send_hook":@(r->originalSendComment!=nullptr),@"chat_messages_relayed":@(r->townChatMessages),
  @"chat_messages_rejected":@(r->townChatRejected),@"chat_mission_saved":@(r->townChatMissionSaved),
  @"chat_mission_failed":@(r->townChatMissionFailed),@"landmark_prompts":@(r->townPrompts),
  @"landmark_prompt_dismissals":@(r->townPromptDismissals),@"avatar_title_updates":@(r->townTitleUpdates),
  @"update_frames":@(r->townFrames),@"footers_found":@(r->townFooters),@"walking_samples":@(r->townWalkSamples),@"layout_id":@(r->townLayout),
  @"chat_button_taps":@(r->townChatTaps),@"quest_walks":@(r->townShortcuts[0]),@"scout_walks":@(r->townShortcuts[1]),
  @"multi_walks":@(r->townShortcuts[2]),@"shop_walks":@(r->townShortcuts[3]),@"exchange_walks":@(r->townShortcuts[4])};
 state[@"floor_party_edits"]=@(r->floorPartyEdits);
 state[@"solo_floor_reward_opens"]=@(r->soloFloorRewardOpens);
 state[@"solo_floor_reward_hook_active"]=@(r->originalFloorRewardButton!=nullptr);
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
 state[@"ep_market_opens"]=@(r->epMarketOpens);
 state[@"ep_market_native_hook_active"]=@(r->originalPopulateEpMarket!=nullptr);
 state[@"ep_market_reads"]=@(r->epMarketReads);state[@"ep_market_writes"]=@(r->epMarketWrites);
 state[@"ep_market_failures"]=@(r->epMarketFailures);
 state[@"quest_progress"]=sao_quest_progress_runtime_status(r->quests);
 state[@"quest_rank"]=sao_quest_rank_runtime_status(r->rank);
 state[@"gameplay"]=sao_gameplay_runtime_status(r->gameplay);state[@"skills"]=sao_skill_runtime_status(nullptr);
 state[@"party_read_phase"]=r->partyReadPhase;
 state[@"tutorial_party_restores"]=@(r->tutorialPartyRestores);
 state[@"party_transition_retries"]=@(r->partyTransitionRetries);
 state[@"tutorial_profile_reset_hook"]=@(r->originalProfileReset!=nullptr);
 state[@"tutorial_profiles_preserved"]=@(r->preservedTutorialProfiles);
 if(NSThread.isMainThread)state[@"scout_list"]=sao_scout_list_status();
 state[@"scout_details_hook"]=@(r->originalScoutDetails!=nullptr);
 state[@"scout_record_crystal_button_hook"]=@(r->originalScoutCrystalButton&&r->originalScoutLayout);
 state[@"scout_record_crystal_opens"]=@(r->recordCrystalScoutOpens);
 state[@"scout_record_crystal_open_failures"]=@(r->recordCrystalScoutFailures);
 state[@"scout_record_crystal_layouts"]=@(r->recordCrystalScoutLayouts);
 state[@"scout_record_crystal_missing_widget"]=@(r->recordCrystalScoutMissingWidget);
 state[@"scout_record_crystal_bindings"]=@(r->recordCrystalScoutBindings);
 state[@"scout_record_crystal_selection_loads"]=@(r->recordCrystalSelectionLoads);
 state[@"scout_record_crystal_selection_failures"]=@(r->recordCrystalSelectionFailures);
 state[@"scout_trial_buttons"]=@(r->trialButtons);
 state[@"costume_saves"]=@(r->costumeSaves);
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
