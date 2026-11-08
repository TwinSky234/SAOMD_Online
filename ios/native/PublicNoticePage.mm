#import "PublicNoticePage.h"
#import "PublicNoticePolicy.h"
#import "ExternalAssetRuntime.h"
#import "../backend/SAOBackendClient.h"
#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>
@interface SAOPublicNoticePage : UIViewController <WKNavigationDelegate,NSURLSessionTaskDelegate>
@property(nonatomic,strong) WKWebView *web;
@property(nonatomic,strong) NSURL *pageURL;
@property(nonatomic,strong) NSURLSession *session;
@property(nonatomic) NSUInteger generation;
@property(nonatomic) BOOL applyingDocument;
@property(nonatomic) uint32_t eventID;
@property(nonatomic,strong) SAOBackendClient *rankingClient;
@property(nonatomic) BOOL showingRanking;
@property(nonatomic,strong) UIBarButtonItem *rewardButton;
@property(nonatomic,strong) UIBarButtonItem *rankingButton;
@property(nonatomic,strong) UIBarButtonItem *refreshButton;
@end
static NSString *rankHTML(id value){
 NSString *text=[value isKindOfClass:NSString.class]?value:[value isKindOfClass:NSNumber.class]?[value stringValue]:@"";
 text=[text stringByReplacingOccurrencesOfString:@"&" withString:@"&amp;"];
 text=[text stringByReplacingOccurrencesOfString:@"<" withString:@"&lt;"];
 return [text stringByReplacingOccurrencesOfString:@">" withString:@"&gt;"];
}
@implementation SAOPublicNoticePage
- (void)viewDidLoad {
 [super viewDidLoad];self.view.backgroundColor=UIColor.systemBackgroundColor;
 WKWebViewConfiguration *config=[WKWebViewConfiguration new];config.websiteDataStore=WKWebsiteDataStore.nonPersistentDataStore;config.defaultWebpagePreferences.allowsContentJavaScript=NO;
 self.web=[[WKWebView alloc]initWithFrame:self.view.bounds configuration:config];self.web.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;self.web.navigationDelegate=self;[self.view addSubview:self.web];
 self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(closePage)];
 self.refreshButton=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(reloadPage)];
 self.navigationItem.rightBarButtonItem=self.refreshButton;
 NSURLSessionConfiguration *http=NSURLSessionConfiguration.ephemeralSessionConfiguration;http.HTTPCookieStorage=nil;http.URLCredentialStorage=nil;http.HTTPShouldSetCookies=NO;http.timeoutIntervalForRequest=20;
 self.session=[NSURLSession sessionWithConfiguration:http delegate:self delegateQueue:nil];
 if(self.eventID&&self.rankingClient){
  self.rankingButton=[[UIBarButtonItem alloc]initWithTitle:self.showingRanking?@"Details":@"Ranking" style:UIBarButtonItemStylePlain target:self action:@selector(toggleRanking)];
  self.rewardButton=[[UIBarButtonItem alloc]initWithTitle:@"Rewards" style:UIBarButtonItemStylePlain target:self action:@selector(queueRankingRewards)];
 }
 [self reloadPage];
 if(self.eventID&&self.rankingClient&&!self.showingRanking){
  __weak SAOPublicNoticePage *weak=self;
  [self.rankingClient readRankingEvent:self.eventID completion:^(NSDictionary *reply,NSError *error){
   SAOPublicNoticePage *page=weak;if(!page.session||error)return;
   page.navigationItem.rightBarButtonItems=@[page.refreshButton,page.rankingButton];
  }];
 }
}
- (void)closePage {++self.generation;[self.session invalidateAndCancel];self.session=nil;[self.navigationController dismissViewControllerAnimated:YES completion:nil];}
- (void)reloadPage {
 if(self.showingRanking){[self loadRanking];return;}
 [self fetchPage:self.pageURL];
}
- (void)toggleRanking {
 self.showingRanking=!self.showingRanking;self.rankingButton.title=self.showingRanking?@"Details":@"Ranking";
 self.navigationItem.rightBarButtonItems=@[self.refreshButton,self.rankingButton];[self reloadPage];
}
- (void)queueRankingRewards {
 self.rewardButton.enabled=NO;__weak SAOPublicNoticePage *weak=self;
 [self.rankingClient queueRankingRewards:self.eventID completion:^(NSDictionary *reply,NSError *error){
  SAOPublicNoticePage *page=weak;if(!page.session)return;page.rewardButton.enabled=YES;
  NSString *message=error?@"Rewards are unavailable. Try again shortly.":[reply[@"queued"]integerValue]>0?
   @"Your earned rewards are in Gift Box.":@"There are no new rewards to send to Gift Box.";
  UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Ranking Rewards" message:message preferredStyle:UIAlertControllerStyleAlert];
  [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
  [page presentViewController:alert animated:YES completion:nil];
 }];
}
- (void)loadRanking {
 NSUInteger generation=++self.generation;__weak SAOPublicNoticePage *weak=self;
 self.navigationItem.rightBarButtonItems=@[self.refreshButton,self.rankingButton];
 self.applyingDocument=YES;
 [self.web loadHTMLString:@"<html><meta name='viewport' content='width=device-width,initial-scale=1'><body><p>Loading ranking…</p></body></html>" baseURL:nil];
 [self.rankingClient readRankingEvent:self.eventID completion:^(NSDictionary *reply,NSError *error){
  SAOPublicNoticePage *page=weak;if(!page.session||page.generation!=generation)return;
  NSMutableString *html=[@"<html><meta name='viewport' content='width=device-width,initial-scale=1'><style>body{font:16px -apple-system;background:#eceae5;color:#192833;padding:12px}h2{color:#224756}table{width:100%;border-collapse:collapse}td,th{text-align:left;padding:8px;border-bottom:1px solid #bbb}.mine{background:#c3e9e8}li{margin:.5em 0}</style><body>" mutableCopy];
  if(error){[html appendString:@"<p>Ranking is unavailable. Tap Refresh to try again.</p>"];}
  else{
   [html appendFormat:@"<h2>%@</h2>",rankHTML(reply[@"name"])];
   NSDictionary *season=[reply[@"season"]isKindOfClass:NSDictionary.class]?reply[@"season"]:nil;
   BOOL pilot=[reply[@"ep_source"]isEqual:@"pilot-50-per-clear"];
   if(season&&page.rewardButton)page.navigationItem.rightBarButtonItems=@[page.refreshButton,page.rankingButton,page.rewardButton];
   if(!season)[html appendString:@"<p>No ranking season is scheduled.</p>"];
   else if(pilot)[html appendString:@"<p>Clear Samurai Soul (Int.) for 50 EP. The faster clear ranks higher. The first clear earns both milestones.</p>"];
   else [html appendString:[season[@"open"]boolValue]?@"<p>Ranking is open</p><p>Private scoring uses the archived time bonus and the battle’s damage totals. EP shown here comes from drops.</p>":@"<p>Final standings</p>"];
   if(season&&[reply[@"rows"]count]==0)[html appendString:@"<p>No qualifying clears have been saved yet.</p>"];
   [html appendFormat:@"<table><tr><th>Place</th><th>Player</th><th>Score</th><th>%@</th></tr>",pilot?@"EP":@"Drop EP"];
   for(NSDictionary *row in reply[@"rows"]){
    [html appendFormat:@"<tr class='%@'><td>%@</td><td>%@</td><td>%@</td><td>%@</td></tr>",
     [row[@"mine"]boolValue]?@"mine":@"",rankHTML(row[@"place"]),rankHTML(row[@"name"]),rankHTML(row[@"score"]),rankHTML(row[@"event_points"])];
   }
   [html appendString:@"</table><h2>Event Rewards</h2><ul>"];
   for(NSDictionary *milestone in reply[@"milestones"]){
    NSString *kind=[milestone[@"kind"]isEqual:@"ep"]?@"EP":[milestone[@"kind"]isEqual:@"score"]?@"Score":@"Place";
    [html appendFormat:@"<li>%@ %@",kind,rankHTML(milestone[@"target"])];
    if([kind isEqual:@"Place"]&&![milestone[@"maximum"]isEqual:milestone[@"target"]])[html appendFormat:@"–%@",rankHTML(milestone[@"maximum"])];
    for(NSDictionary *reward in milestone[@"rewards"])[html appendFormat:@"<br>%@ ×%@",rankHTML(reward[@"name"]),rankHTML(reward[@"amount"])];
    [html appendString:@"</li>"];
   }
   [html appendString:@"</ul>"];
  }
  [html appendString:@"</body></html>"];page.applyingDocument=YES;[page.web loadHTMLString:html baseURL:nil];
 }];
}
- (void)fetchPage:(NSURL *)url {
 if(!SAOPublicNoticeURLAllowed(url)||!self.session)return;NSUInteger generation=++self.generation;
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
static BOOL presentNotice(NSURL *url,NSString *title,uint32_t event,SAOBackendClient *client,BOOL ranking=NO){
 if(!NSThread.isMainThread||!SAOPublicNoticeURLAllowed(url))return NO;UIWindow *window=nil;
 for(UIScene *scene in UIApplication.sharedApplication.connectedScenes)if(scene.activationState==UISceneActivationStateForegroundActive&&[scene isKindOfClass:UIWindowScene.class])for(UIWindow *candidate in ((UIWindowScene *)scene).windows)if(candidate.isKeyWindow)window=candidate;
 UIViewController *top=window.rootViewController;while(top.presentedViewController)top=top.presentedViewController;
 if(!top)return NO;
 if([top isKindOfClass:UINavigationController.class]&&[((UINavigationController *)top).topViewController isKindOfClass:SAOPublicNoticePage.class])return YES;
 SAOPublicNoticePage *page=[SAOPublicNoticePage new];page.pageURL=url;page.title=title;page.eventID=event;page.rankingClient=client;page.showingRanking=ranking;
 UINavigationController *navigation=[[UINavigationController alloc]initWithRootViewController:page];navigation.modalPresentationStyle=UIModalPresentationFullScreen;[top presentViewController:navigation animated:YES completion:nil];return YES;
}
extern "C" BOOL sao_present_public_notice_page(void){return presentNotice(SAOPublicNoticeURL(),@"Notices",0,nil);}
extern "C" BOOL sao_present_event_notice_page(uint32_t eventID,BOOL rewards){
 return presentNotice(SAOEventNoticeURL(eventID,rewards),rewards?@"BoB Rewards":@"Event Details",0,nil);
}
extern "C" BOOL sao_present_ranked_event_notice(uint32_t eventID, SAOBackendClient *client){
 return presentNotice(SAOEventNoticeURL(eventID,NO),@"Event Details",eventID,client);
}
extern "C" BOOL sao_present_event_ranking(uint32_t eventID, SAOBackendClient *client){
 return presentNotice(SAOEventNoticeURL(eventID,NO),@"Event Ranking",eventID,client,YES);
}
