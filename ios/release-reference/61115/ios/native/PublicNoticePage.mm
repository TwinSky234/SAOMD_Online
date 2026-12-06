#import "PublicNoticePage.h"
#import "PublicNoticePolicy.h"
#import "ExternalAssetRuntime.h"
#import "../backend/SAOBackendClient.h"
#include "MedalScoutData.hpp"
#include "ScoutDisplaySchedule.hpp"
#include "GameplayRuntime.h"
#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>

#include "MaterialTicketScoutPage.inc"

@interface SAORankingEpExchangePage : UITableViewController
@property(nonatomic,strong) SAOBackendClient *client;
@property(nonatomic) uint32_t eventID;
@property(nonatomic,copy) NSDictionary *catalog;
@property(nonatomic) BOOL redeeming;
@property(nonatomic) BOOL loadFailed;
@end

@implementation SAORankingEpExchangePage
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
 return [self.catalog[@"offers"] count];
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
 if(!self.catalog)return self.loadFailed?@"Could not load exchange offers.":@"Loading offers…";
 if(![self.catalog[@"offers"]count])return @"No offers are available.";
 NSNumber *available=self.catalog[@"available_ep"]?:@0,*earned=self.catalog[@"earned_ep"]?:@0,*granted=self.catalog[@"granted_ep"];
 if(granted.longLongValue>0)return [NSString stringWithFormat:@"%@ EP available · %@ earned · %@ test credit",available,earned,granted];
 return [NSString stringWithFormat:@"%@ EP available · %@ earned",available,earned];
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
 UITableViewCell *cell=[tableView dequeueReusableCellWithIdentifier:@"ep-offer"];
 if(!cell)cell=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"ep-offer"];
 NSDictionary *offer=self.catalog[@"offers"][path.row];
 BOOL redeemed=[offer[@"redeemed"]isEqual:@YES];
 cell.textLabel.text=[NSString stringWithFormat:@"%@ × %@",offer[@"label"],offer[@"amount"]];
 cell.detailTextLabel.text=redeemed?@"Sent to Gift Box":[NSString stringWithFormat:@"%@ EP",offer[@"cost_ep"]];
 BOOL available=!redeemed&&[self.catalog[@"available_ep"]longLongValue]>=[offer[@"cost_ep"]longLongValue];
 cell.selectionStyle=available?UITableViewCellSelectionStyleDefault:UITableViewCellSelectionStyleNone;
 cell.accessoryType=available?UITableViewCellAccessoryDisclosureIndicator:UITableViewCellAccessoryNone;
 return cell;
}
- (void)reloadOffers {
 __weak SAORankingEpExchangePage *weak=self;
 [self.client readRankingEpExchange:self.eventID completion:^(NSDictionary *catalog,NSError *error){
  SAORankingEpExchangePage *page=weak;
  if(!page)return;
  page.loadFailed=error||!catalog;
  if(!page.loadFailed)page.catalog=catalog;
  [page.tableView reloadData];
 }];
}
- (void)closeMarket {
 [self.navigationController dismissViewControllerAnimated:YES completion:nil];
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
 [tableView deselectRowAtIndexPath:path animated:YES];
 NSDictionary *offer=self.catalog[@"offers"][path.row],*window=self.catalog[@"window"];
 if(self.redeeming||[offer[@"redeemed"]isEqual:@YES]||[self.catalog[@"available_ep"]longLongValue]<[offer[@"cost_ep"]longLongValue]||
    ![window isKindOfClass:NSDictionary.class]||!window[@"pack_id"]||!window[@"revision"])return;
 NSDictionary *selection=@{@"event_id":@(self.eventID),@"offer_id":offer[@"offer_id"],
                            @"pack_id":window[@"pack_id"],@"revision":window[@"revision"]};
 NSString *message=[NSString stringWithFormat:@"Spend %@ EP to send %@ × %@ to Gift Box.",offer[@"cost_ep"],offer[@"label"],offer[@"amount"]];
 UIAlertController *confirmation=[UIAlertController alertControllerWithTitle:@"Exchange reward?" message:message preferredStyle:UIAlertControllerStyleAlert];
 [confirmation addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
 __weak SAORankingEpExchangePage *weak=self;
 [confirmation addAction:[UIAlertAction actionWithTitle:@"Exchange" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
  SAORankingEpExchangePage *page=weak;
  if(!page||page.redeeming)return;
  page.redeeming=YES;
  [page.client redeemRankingEpExchange:selection completion:^(NSDictionary *claim,NSError *error){
   SAORankingEpExchangePage *current=weak;
   if(!current)return;
   current.redeeming=NO;
   [current reloadOffers];
   if(!current.view.window||current.navigationController.topViewController!=current)return;
   UIAlertController *message=[UIAlertController alertControllerWithTitle:error?@"Exchange unavailable":@"Reward sent"
      message:error?@"Refresh the offer and try again.":@"Your reward is in Gift Box." preferredStyle:UIAlertControllerStyleAlert];
   [message addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
   [current presentViewController:message animated:YES completion:nil];
  }];
 }]];
 [self presentViewController:confirmation animated:YES completion:nil];
}
@end

static NSString *weaponCrystalPath(uint32_t event){
 return [NSString stringWithFormat:@"/saomd-gameplay/event-weapon-crystals?event_id=%u",event];
}
extern "C" NSDictionary *sao_weapon_crystal_catalog(NSDictionary *reply,uint32_t event,NSString *owner){
 if(!owner||![reply isKindOfClass:NSDictionary.class]||![reply[@"player_id"]isEqual:owner]||![reply[@"event_id"]isEqual:@(event)]||
    ![reply[@"scope"]isEqual:@"registered-event-weapon-crystals"]||
    ![reply[@"version"]isEqual:@1]||![reply[@"build"]isEqual:@555])return nil;
 NSArray *offers=reply[@"offers"];
 if(![offers isKindOfClass:NSArray.class]||offers.count>32)return nil;
 if(!offers.count)return reply;
 NSDictionary *window=reply[@"window"];
 if(![window isKindOfClass:NSDictionary.class]||!SAOMedalNumber(window[@"revision"],1)||
    ![window[@"pack_id"]isKindOfClass:NSString.class]||![window[@"pack_id"]length])return nil;
 NSMutableSet *offerIDs=[NSMutableSet set];
 for(NSDictionary *offer in offers){
  if(![offer isKindOfClass:NSDictionary.class]||![offer[@"offer_id"]isKindOfClass:NSString.class]||
     ![offer[@"offer_id"]length]||[offer[@"offer_id"]length]>96||[offerIDs containsObject:offer[@"offer_id"]]||
     ![offer[@"title"]isKindOfClass:NSString.class]||![offer[@"title"]length]||
     !SAOMedalNumber(offer[@"item_id"],1)||!SAOMedalNumber(offer[@"balance"],0)||
     !SAOMedalNumber(offer[@"cost"],1)||[offer[@"cost"]longLongValue]>1000||
     ![@[@"selectable",@"weighted-random"]containsObject:offer[@"mode"]?:NSNull.null])return nil;
  [offerIDs addObject:offer[@"offer_id"]];
  NSArray *choices=offer[@"choices"];
  if(![choices isKindOfClass:NSArray.class]||!choices.count||choices.count>128)return nil;
  for(NSDictionary *choice in choices)if(![choice isKindOfClass:NSDictionary.class]||
      !SAOMedalNumber(choice[@"master_equipment_id"],1)||![choice[@"label"]isKindOfClass:NSString.class]||
      ![choice[@"label"]length])return nil;
 }
 return reply;
}

@interface SAOEventWeaponCrystalPage : UITableViewController
@property(nonatomic,strong) SAOBackendClient *client;
@property(nonatomic) uint32_t eventID;
@property(nonatomic,copy) NSDictionary *catalog;
@property(nonatomic,copy) NSDictionary *selectionOffer;
@property(nonatomic) BOOL drawing;
@end
@implementation SAOEventWeaponCrystalPage
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
 NSArray *rows=self.selectionOffer?self.selectionOffer[@"choices"]:self.catalog[@"offers"];
 return rows.count;
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)index {
 UITableViewCell *cell=[tableView dequeueReusableCellWithIdentifier:@"weapon-crystal-option"];
 if(!cell)cell=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"weapon-crystal-option"];
 if(self.selectionOffer){
  cell.textLabel.text=self.selectionOffer[@"choices"][index.row][@"label"];
  cell.detailTextLabel.text=nil;
 }else{
  NSDictionary *offer=self.catalog[@"offers"][index.row];
  cell.textLabel.text=offer[@"title"];
  cell.detailTextLabel.text=[NSString stringWithFormat:@"%@ crystals · %@ owned",offer[@"cost"],offer[@"balance"]];
 }
 cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;
 return cell;
}
- (void)reloadCatalog {
 __weak SAOEventWeaponCrystalPage *weak=self;
 NSString *owner=self.catalog[@"player_id"];
 [self.client readPath:weaponCrystalPath(self.eventID) completion:^(NSDictionary *reply,NSError *error){
  SAOEventWeaponCrystalPage *page=weak;
  NSDictionary *catalog=page&&!error?sao_weapon_crystal_catalog(reply,page.eventID,owner):nil;
  if(!catalog)return;
  page.catalog=catalog;
  [page.tableView reloadData];
 }];
}
- (void)confirmDraw:(NSDictionary *)offer choice:(NSDictionary *)choice {
 NSDictionary *window=self.catalog[@"window"];
 NSNumber *equipment=choice?choice[@"master_equipment_id"]:@0;
 NSDictionary *request=@{@"event_id":@(self.eventID),@"pack_id":window[@"pack_id"],
  @"revision":window[@"revision"],@"offer_id":offer[@"offer_id"],@"master_equipment_id":equipment};
 NSString *label=choice[@"label"]?:offer[@"title"];
 NSString *message=[NSString stringWithFormat:@"Spend %@ crystals for %@?",offer[@"cost"],label];
 UIAlertController *dialog=[UIAlertController alertControllerWithTitle:@"Weapon Record Crystal" message:message
  preferredStyle:UIAlertControllerStyleAlert];
 [dialog addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
 __weak SAOEventWeaponCrystalPage *weak=self;
 [dialog addAction:[UIAlertAction actionWithTitle:@"Scout" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action){
  SAOEventWeaponCrystalPage *page=weak;
  if(!page||page.drawing)return;
  page.drawing=YES;
  sao_perform_weapon_crystal(request,offer[@"choices"],page.catalog[@"player_id"],^(NSDictionary *receipt,NSError *error){
   SAOEventWeaponCrystalPage *live=weak;
   if(!live)return;
   live.drawing=NO;
   auto awarded=receipt[@"awards"][@"weapon_crystal"][@"master_equipment_id"];
   NSString *reward=nil;
   for(NSDictionary *candidate in offer[@"choices"])if([candidate[@"master_equipment_id"]isEqual:awarded])reward=candidate[@"label"];
   BOOL success=!error&&reward!=nil;
   if(live.selectionOffer&&success){
    [live.navigationController popViewControllerAnimated:NO];
    live=(SAOEventWeaponCrystalPage *)live.navigationController.topViewController;
   }
   if(![live isKindOfClass:SAOEventWeaponCrystalPage.class])return;
   [live reloadCatalog];
   if(!live.view.window||live.navigationController.topViewController!=live)return;
   UIAlertController *result=[UIAlertController alertControllerWithTitle:success?@"Weapon received":@"Scout unavailable"
    message:success?reward:@"Check your crystals and equipment space, then reopen this Scout." preferredStyle:UIAlertControllerStyleAlert];
   [result addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
   [live presentViewController:result animated:YES completion:nil];
  });
 }]];
 [self presentViewController:dialog animated:YES completion:nil];
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)index {
 [tableView deselectRowAtIndexPath:index animated:YES];
 if(self.drawing)return;
 if(self.selectionOffer){
  NSArray *choices=self.selectionOffer[@"choices"];
  if((NSUInteger)index.row<choices.count)[self confirmDraw:self.selectionOffer choice:choices[index.row]];
  return;
 }
 NSArray *offers=self.catalog[@"offers"];
 if((NSUInteger)index.row>=offers.count)return;
 NSDictionary *offer=offers[index.row];
 if([offer[@"balance"]longLongValue]<[offer[@"cost"]longLongValue])return;
 if([offer[@"mode"]isEqual:@"selectable"]){
  SAOEventWeaponCrystalPage *choices=[[SAOEventWeaponCrystalPage alloc]initWithStyle:UITableViewStyleInsetGrouped];
  choices.client=self.client;choices.eventID=self.eventID;choices.catalog=self.catalog;
  choices.selectionOffer=offer;choices.title=@"Choose a Weapon";
  [self.navigationController pushViewController:choices animated:YES];
 }else [self confirmDraw:offer choice:nil];
}
- (void)closeScout { [self.navigationController dismissViewControllerAnimated:YES completion:nil]; }
@end

@interface SAOPublicNoticePage : UIViewController <WKNavigationDelegate,NSURLSessionTaskDelegate>
@property(nonatomic,strong) WKWebView *web;
@property(nonatomic,strong) NSURL *pageURL;
@property(nonatomic,strong) NSURLSession *session;
@property(nonatomic) NSUInteger generation;
@property(nonatomic) BOOL applyingDocument;
@property(nonatomic,copy) NSString *localDocument;
@property(nonatomic,strong) SAOBackendClient *epClient;
@property(nonatomic) uint32_t epEvent;
@property(nonatomic,copy) NSDictionary *epCatalog;
@property(nonatomic,copy) void(^eventScoutOpen)(uint32_t);
@property(nonatomic) uint32_t eventScoutID;
@property(nonatomic) NSUInteger eventScoutRead;
@property(nonatomic) BOOL eventScoutsAvailable;
@property(nonatomic,copy) NSDictionary *eventWeaponCrystals;
@property(nonatomic) BOOL materialTicketsAvailable;
@end
@implementation SAOPublicNoticePage
- (void)viewDidLoad {
 [super viewDidLoad];self.view.backgroundColor=UIColor.systemBackgroundColor;
 WKWebViewConfiguration *config=[WKWebViewConfiguration new];config.websiteDataStore=WKWebsiteDataStore.nonPersistentDataStore;config.defaultWebpagePreferences.allowsContentJavaScript=NO;
 self.web=[[WKWebView alloc]initWithFrame:self.view.bounds configuration:config];self.web.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;self.web.navigationDelegate=self;[self.view addSubview:self.web];
 self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(closePage)];
 if(self.localDocument){[self.web loadHTMLString:self.localDocument baseURL:nil];return;}
 if(self.epClient&&self.epEvent){
  __weak SAOPublicNoticePage *weak=self;
  [self.epClient readRankingEpExchange:self.epEvent completion:^(NSDictionary *catalog,NSError *error){
   SAOPublicNoticePage *page=weak;
   if(!page||error||![catalog[@"offers"]isKindOfClass:NSArray.class]||![catalog[@"offers"]count])return;
   NSDictionary *market=[catalog[@"window"]isKindOfClass:NSDictionary.class]?catalog[@"window"]:nil;
   if([market[@"market_kind"]isEqual:@"event"])return;
   page.epCatalog=catalog;
   UIBarButtonItem *exchange=[[UIBarButtonItem alloc]initWithTitle:@"EP Exchange" style:UIBarButtonItemStylePlain target:page action:@selector(openEpExchange)];
   [page refreshNavigationWithExchange:exchange];
  }];
 }
 NSURLSessionConfiguration *http=NSURLSessionConfiguration.ephemeralSessionConfiguration;http.HTTPCookieStorage=nil;http.URLCredentialStorage=nil;http.HTTPShouldSetCookies=NO;http.timeoutIntervalForRequest=20;
 self.session=[NSURLSession sessionWithConfiguration:http delegate:self delegateQueue:nil];[self reloadPage];
}
- (void)refreshNavigationWithExchange:(UIBarButtonItem *)exchange {
 NSMutableArray *buttons=[NSMutableArray arrayWithObject:[[UIBarButtonItem alloc]
  initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(reloadPage)]];
 if(!exchange&&self.epCatalog)exchange=[[UIBarButtonItem alloc]initWithTitle:@"EP Exchange" style:UIBarButtonItemStylePlain target:self action:@selector(openEpExchange)];
 if(exchange)[buttons addObject:exchange];
 if(self.eventScoutsAvailable)[buttons addObject:[[UIBarButtonItem alloc]initWithTitle:@"Event Scouts"
  style:UIBarButtonItemStylePlain target:self action:@selector(openEventScouts)]];
 if([self.eventWeaponCrystals[@"offers"]count])[buttons addObject:[[UIBarButtonItem alloc]initWithTitle:@"Weapon Crystals"
  style:UIBarButtonItemStylePlain target:self action:@selector(openEventWeaponCrystals)]];
 if(self.materialTicketsAvailable)[buttons addObject:[[UIBarButtonItem alloc]initWithTitle:@"Ticket Rewards"
  style:UIBarButtonItemStylePlain target:self action:@selector(openMaterialTickets)]];
 self.navigationItem.rightBarButtonItems=buttons;
}
- (void)updateEventScoutsForURL:(NSURL *)url {
 self.eventScoutsAvailable=NO;
 self.eventWeaponCrystals=nil;
 self.materialTicketsAvailable=NO;
 self.eventScoutID=0;
 NSUInteger request=++self.eventScoutRead;
 [self refreshNavigationWithExchange:nil];
 if(!self.eventScoutOpen||!self.epClient||![url.path hasSuffix:@"/event-detail"])return;
 for(NSURLQueryItem *query in [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO].queryItems){
  if(![query.name isEqual:@"id"]||![query.value isKindOfClass:NSString.class]||
     [query.value rangeOfString:@"^[1-9][0-9]{0,9}$" options:NSRegularExpressionSearch].location==NSNotFound||
     query.value.longLongValue>INT32_MAX)continue;
  self.eventScoutID=(uint32_t)query.value.longLongValue;
  break;
 }
 uint32_t event=self.eventScoutID;
 if(!event)return;
 NSString *owner=[self.epClient existingPublicOwner:nil][@"player_id"];
 if(!owner)return;
 __weak SAOPublicNoticePage *weak=self;
 for(unsigned category=0;category<2;++category){
  bool items=category!=0;
  [self.epClient readPath:SAOEventScoutCatalogPath(event,items) completion:^(NSDictionary *catalog,NSError *error){
   SAOPublicNoticePage *page=weak;
   if(!page||error||page.eventScoutRead!=request||page.eventScoutID!=event||
      ![catalog[@"player_id"]isEqual:owner]||![catalog[@"event_id"]isEqual:@(event)]||
      ![catalog[@"scope"]isEqual:items?@"registered-item-scout":@"registered-medal-scout"]||
      ![catalog[@"banners"]isKindOfClass:NSArray.class]||[catalog[@"banners"]count]>128)return;
   for(NSDictionary *entry in catalog[@"banners"])if(SAOMedalScoutSelection(entry,owner,event,items)){
    page.eventScoutsAvailable=YES;
    [page refreshNavigationWithExchange:nil];
    break;
   }
  }];
 }
 [self.epClient readPath:weaponCrystalPath(event) completion:^(NSDictionary *reply,NSError *error){
  SAOPublicNoticePage *page=weak;
  if(!page||error||page.eventScoutRead!=request||page.eventScoutID!=event)return;
  page.eventWeaponCrystals=sao_weapon_crystal_catalog(reply,event,owner);
  [page refreshNavigationWithExchange:nil];
 }];
 [self.epClient readPath:materialTicketCatalogPath(event) completion:^(NSDictionary *reply,NSError *error){
  SAOPublicNoticePage *page=weak;
  if(!page||error||page.eventScoutRead!=request||page.eventScoutID!=event)return;
  page.materialTicketsAvailable=[materialTicketBanners(reply,event,owner) count]>0;
  [page refreshNavigationWithExchange:nil];
 }];
}
- (void)openMaterialTickets {
 if(!self.materialTicketsAvailable||!self.eventScoutID)return;
 NSString *owner=[self.epClient existingPublicOwner:nil][@"player_id"];
 if(!owner)return;
 SAOMaterialTicketPage *page=[[SAOMaterialTicketPage alloc]initWithStyle:UITableViewStyleInsetGrouped];
 page.client=self.epClient;page.owner=owner;page.eventID=self.eventScoutID;page.title=@"Ticket Rewards";
 [self.navigationController pushViewController:page animated:YES];
}
- (void)openEventWeaponCrystals {
 if(![self.eventWeaponCrystals[@"offers"]count])return;
 SAOEventWeaponCrystalPage *page=[[SAOEventWeaponCrystalPage alloc]initWithStyle:UITableViewStyleInsetGrouped];
 page.client=self.epClient;page.eventID=self.eventScoutID;page.catalog=self.eventWeaponCrystals;
 page.title=@"Weapon Record Crystals";
 [self.navigationController pushViewController:page animated:YES];
 [page reloadCatalog];
}
- (void)openEventScouts {
 if(!self.eventScoutsAvailable||!self.eventScoutID||!self.eventScoutOpen)return;
 uint32_t event=self.eventScoutID;
 void(^open)(uint32_t)=[self.eventScoutOpen copy];
 ++self.eventScoutRead;
 ++self.generation;
 [self.session invalidateAndCancel];self.session=nil;
 [self.navigationController dismissViewControllerAnimated:YES completion:^{open(event);}];
}
- (void)openEpExchange {
 if(!self.epCatalog)return;
 SAORankingEpExchangePage *page=[[SAORankingEpExchangePage alloc]initWithStyle:UITableViewStyleInsetGrouped];
 page.title=@"EP Exchange";page.client=self.epClient;page.eventID=self.epEvent;page.catalog=self.epCatalog;
 [self.navigationController pushViewController:page animated:YES];
 [page reloadOffers];
}
- (void)closePage {++self.generation;++self.eventScoutRead;[self.session invalidateAndCancel];self.session=nil;[self.navigationController dismissViewControllerAnimated:YES completion:nil];}
- (void)reloadPage {[self fetchPage:self.pageURL];}
- (void)fetchPage:(NSURL *)url {
 if(!SAOPublicNoticeURLAllowed(url)||!self.session)return;NSUInteger generation=++self.generation;
 [self updateEventScoutsForURL:url];
 NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:url];request.HTTPShouldHandleCookies=NO;
 __weak SAOPublicNoticePage *weak=self;
 [[self.session dataTaskWithRequest:request completionHandler:^(NSData *data,NSURLResponse *response,NSError *error){
  NSString *html=(!error&&[(NSHTTPURLResponse *)response statusCode]==200&&data.length<=2097152)?[[NSString alloc]initWithData:data encoding:NSUTF8StringEncoding]:nil;
  if(![html.lowercaseString containsString:@"<html"])html=nil;
  NSString *banner=[[(NSHTTPURLResponse *)response valueForHTTPHeaderField:@"X-SAOMD-Event-Banner"] copy];
  dispatch_async(dispatch_get_main_queue(),^{SAOPublicNoticePage *page=weak;if(!page||page.generation!=generation)return;
   NSString *document=html;
   if(banner&&[document containsString:@"<!--saomd-event-banner-->"]){
    NSString *path=sao_original_event_banner_path(banner);
    NSDictionary *attributes=path?[NSFileManager.defaultManager attributesOfItemAtPath:path error:nil]:nil;
    if([attributes fileSize]>0&&[attributes fileSize]<=1048576){
     NSData *image=[NSData dataWithContentsOfFile:path options:0 error:nil];
     if(image.length&&image.length<=1048576){
      NSString *tag=[NSString stringWithFormat:@"<img class='notice' alt='' src='data:image/png;base64,%@'>",[image base64EncodedStringWithOptions:0]];
      document=[document stringByReplacingOccurrencesOfString:@"<!--saomd-event-banner-->" withString:tag];
     }
    }
   }
   page.pageURL=url;page.applyingDocument=YES;
   [page.web loadHTMLString:document?:@"<html><body><p>This page could not be loaded. Tap Refresh to try again.</p></body></html>" baseURL:url];
  });
 }]resume];
}
- (void)webView:(WKWebView *)web decidePolicyForNavigationAction:(WKNavigationAction *)action decisionHandler:(void (^)(WKNavigationActionPolicy))decision {
 NSURL *url=action.request.URL;
 if(action.navigationType==WKNavigationTypeOther&&([url.scheme isEqual:@"about"]||(self.applyingDocument&&SAOPublicNoticeURLAllowed(url)))){self.applyingDocument=NO;decision(WKNavigationActionPolicyAllow);return;}
 decision(WKNavigationActionPolicyCancel);if(SAOPublicNoticeURLAllowed(url))[self fetchPage:url];
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request completionHandler:(void (^)(NSURLRequest *))completion {completion(nil);}
@end
static UIViewController *foregroundPresenter(){
 UIWindow *window=nil;
 for(UIScene *scene in UIApplication.sharedApplication.connectedScenes)if(scene.activationState==UISceneActivationStateForegroundActive&&[scene isKindOfClass:UIWindowScene.class])for(UIWindow *candidate in ((UIWindowScene *)scene).windows)if(candidate.isKeyWindow)window=candidate;
 UIViewController *top=window.rootViewController;while(top.presentedViewController)top=top.presentedViewController;
 return top;
}
static BOOL presentNotice(NSURL *url,NSString *title,NSString *document=nil,SAOBackendClient *client=nil,
                          uint32_t event=0,void(^openEventScouts)(uint32_t)=nil){
 if(!NSThread.isMainThread||(!document&&!SAOPublicNoticeURLAllowed(url)))return NO;
 UIViewController *top=foregroundPresenter();
 if(!top)return NO;
 if([top isKindOfClass:UINavigationController.class]&&[((UINavigationController *)top).topViewController isKindOfClass:SAOPublicNoticePage.class])return YES;
 SAOPublicNoticePage *page=[SAOPublicNoticePage new];page.pageURL=url;page.title=title;page.localDocument=document;
 page.epClient=client;page.epEvent=event;page.eventScoutOpen=openEventScouts;
 UINavigationController *navigation=[[UINavigationController alloc]initWithRootViewController:page];navigation.modalPresentationStyle=UIModalPresentationFullScreen;[top presentViewController:navigation animated:YES completion:nil];return YES;
}
extern "C" BOOL sao_present_public_notice_page(SAOBackendClient *client,void(^openEventScouts)(uint32_t)){
 return presentNotice(SAOPublicNoticeURL(),@"Notices",nil,client,0,openEventScouts);
}
extern "C" BOOL sao_present_event_notice_page(uint32_t eventID,BOOL rewards){
 return presentNotice(SAOEventNoticeURL(eventID,rewards),rewards?@"BoB Rewards":@"Event Details");
}
extern "C" BOOL sao_present_event_notice_with_ep_exchange(uint32_t eventID,SAOBackendClient *client,void(^openEventScouts)(uint32_t)){
 return presentNotice(SAOEventNoticeURL(eventID,NO),@"Event Details",nil,client,eventID,openEventScouts);
}
extern "C" BOOL sao_present_event_ep_market(uint32_t eventID,SAOBackendClient *client){
 if(!NSThread.isMainThread||!eventID||!client)return NO;
 UIViewController *top=foregroundPresenter();
 if(!top)return NO;
 if([top isKindOfClass:UINavigationController.class]&&
    [((UINavigationController *)top).topViewController isKindOfClass:SAORankingEpExchangePage.class])return YES;
 SAORankingEpExchangePage *page=[[SAORankingEpExchangePage alloc]initWithStyle:UITableViewStyleInsetGrouped];
 page.title=@"EP Market";
 page.client=client;
 page.eventID=eventID;
 page.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemDone
   target:page action:@selector(closeMarket)];
 page.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh
   target:page action:@selector(reloadOffers)];
 UINavigationController *navigation=[[UINavigationController alloc]initWithRootViewController:page];
 navigation.modalPresentationStyle=UIModalPresentationFullScreen;
 [top presentViewController:navigation animated:YES completion:nil];
 [page reloadOffers];
 return YES;
}
extern "C" BOOL sao_present_scout_details_page(NSString *document){
 return document.length&&presentNotice(nil,@"Scout Details",document);
}
extern "C" BOOL sao_present_guild_ranking_document(NSString *document){
 return document.length&&presentNotice(nil,@"Guild Ranking",document);
}
