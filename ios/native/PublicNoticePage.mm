#import "PublicNoticePage.h"
#import "PublicNoticePolicy.h"
#import "ExternalAssetRuntime.h"
#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>
@interface SAOPublicNoticePage : UIViewController <WKNavigationDelegate,NSURLSessionTaskDelegate>
@property(nonatomic,strong) WKWebView *web;
@property(nonatomic,strong) NSURL *pageURL;
@property(nonatomic,strong) NSURLSession *session;
@property(nonatomic) NSUInteger generation;
@property(nonatomic) BOOL applyingDocument;
@end
@implementation SAOPublicNoticePage
- (void)viewDidLoad {
 [super viewDidLoad];self.view.backgroundColor=UIColor.systemBackgroundColor;
 WKWebViewConfiguration *config=[WKWebViewConfiguration new];config.websiteDataStore=WKWebsiteDataStore.nonPersistentDataStore;config.defaultWebpagePreferences.allowsContentJavaScript=NO;
 self.web=[[WKWebView alloc]initWithFrame:self.view.bounds configuration:config];self.web.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;self.web.navigationDelegate=self;[self.view addSubview:self.web];
 self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(closePage)];
 self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(reloadPage)];
 NSURLSessionConfiguration *http=NSURLSessionConfiguration.ephemeralSessionConfiguration;http.HTTPCookieStorage=nil;http.URLCredentialStorage=nil;http.HTTPShouldSetCookies=NO;http.timeoutIntervalForRequest=20;
 self.session=[NSURLSession sessionWithConfiguration:http delegate:self delegateQueue:nil];[self reloadPage];
}
- (void)closePage {++self.generation;[self.session invalidateAndCancel];self.session=nil;[self.navigationController dismissViewControllerAnimated:YES completion:nil];}
- (void)reloadPage {[self fetchPage:self.pageURL];}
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
static BOOL presentNotice(NSURL *url,NSString *title){
 if(!NSThread.isMainThread||!SAOPublicNoticeURLAllowed(url))return NO;UIWindow *window=nil;
 for(UIScene *scene in UIApplication.sharedApplication.connectedScenes)if(scene.activationState==UISceneActivationStateForegroundActive&&[scene isKindOfClass:UIWindowScene.class])for(UIWindow *candidate in ((UIWindowScene *)scene).windows)if(candidate.isKeyWindow)window=candidate;
 UIViewController *top=window.rootViewController;while(top.presentedViewController)top=top.presentedViewController;
 if(!top)return NO;
 if([top isKindOfClass:UINavigationController.class]&&[((UINavigationController *)top).topViewController isKindOfClass:SAOPublicNoticePage.class])return YES;
 SAOPublicNoticePage *page=[SAOPublicNoticePage new];page.pageURL=url;page.title=title;
 UINavigationController *navigation=[[UINavigationController alloc]initWithRootViewController:page];navigation.modalPresentationStyle=UIModalPresentationFullScreen;[top presentViewController:navigation animated:YES completion:nil];return YES;
}
extern "C" BOOL sao_present_public_notice_page(void){return presentNotice(SAOPublicNoticeURL(),@"Notices");}
extern "C" BOOL sao_present_event_notice_page(uint32_t eventID,BOOL rewards){
 return presentNotice(SAOEventNoticeURL(eventID,rewards),rewards?@"BoB Rewards":@"Event Details");
}
