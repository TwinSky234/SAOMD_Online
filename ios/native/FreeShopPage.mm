#import "FreeShopPage.h"
#import <UIKit/UIKit.h>
#import <SafariServices/SafariServices.h>
// Stripe receives no game credential. Only the server-returned hosted URL is
// opened in Safari; neither a redirect nor closing Safari grants diamonds.
@interface SAOFreeShopPage:UITableViewController<SFSafariViewControllerDelegate>
@property(nonatomic,strong) SAOBackendClient *client;
@property(nonatomic,copy) BOOL(^current)(void);
@property(nonatomic,copy) BOOL(^wallet)(NSInteger);
@property(nonatomic,copy) NSDictionary *owner;
@property(nonatomic,copy) NSDictionary *pending;
@property(nonatomic,copy) NSString *message;
@property(nonatomic) BOOL busy;
@property(nonatomic) BOOL closed;
@end
@implementation SAOFreeShopPage
- (BOOL)owned {return !self.closed&&self.current()&&[[self.client existingPublicOwner:nil]isEqual:self.owner];}
- (void)viewDidLoad {
 [super viewDidLoad];self.title=@"Memory Diamond Shop";
 self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(closeShop)];
 self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(refreshOrder)];
 [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(returned:) name:UIApplicationDidBecomeActiveNotification object:nil];
 [self refreshOrder];
}
- (void)dealloc {[NSNotificationCenter.defaultCenter removeObserver:self];}
- (void)closeShop {if(self.busy)return;self.closed=YES;[self.navigationController dismissViewControllerAnimated:YES completion:nil];}
- (void)returned:(NSNotification *)note {if(!self.presentedViewController)[self refreshOrder];}
- (void)safariViewControllerDidFinish:(SFSafariViewController *)controller {[controller dismissViewControllerAnimated:YES completion:^{[self refreshOrder];}];}
- (void)display:(NSString *)message {self.message=message;[self.tableView reloadData];}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {return self.pending?2:7;}
- (NSString *)tableView:(UITableView *)table titleForHeaderInSection:(NSInteger)section {return self.message?:@"Loading Shop…";}
- (NSString *)tableView:(UITableView *)table titleForFooterInSection:(NSInteger)section {return @"Every pack is free (S$0). No card is required. Finish checkout, then return here to receive your diamonds.";}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)index {
 UITableViewCell *cell=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
 if(self.pending){cell.textLabel.text=index.row==0?@"Continue free checkout":@"Check order and receive diamonds";}
 else {NSArray *amounts=@[@5,@25,@50,@125,@250,@360,@700];cell.textLabel.text=[NSString stringWithFormat:@"Memory Diamonds ×%@",amounts[index.row]];cell.detailTextLabel.text=@"Free · S$0";}
 cell.userInteractionEnabled=!self.busy;cell.textLabel.enabled=!self.busy;return cell;
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)index {
 [table deselectRowAtIndexPath:index animated:YES];if(self.busy||![self owned])return;
 if(self.pending){if(index.row==0)[self openCheckout];else [self refreshOrder];return;}
 NSArray *amounts=@[@5,@25,@50,@125,@250,@360,@700];NSString *product=[@"md-" stringByAppendingFormat:@"%@",amounts[index.row]];
 self.busy=YES;[self display:@"Preparing your free order…"];
 [self.client startFreeDiamondCheckout:product completion:^(NSDictionary *reply,NSError *error){
  self.busy=NO;if(![self owned])return;
  if(error){[self display:@"Could not prepare checkout. Refresh to recover the saved order."];return;}
  self.pending=reply;[self display:@"Your free order is ready."];[self openCheckout];
 }];
}
- (void)openCheckout {
 if(![self owned]||self.presentedViewController)return;
 NSURL *url=[NSURL URLWithString:self.pending[@"ios_checkout_url"]?:@""];
 if(![url.scheme isEqual:@"https"]||![url.host isEqual:@"checkout.stripe.com"]||url.user||url.password||(url.port&&url.port.integerValue!=443)||![url.path hasPrefix:@"/c/pay/"]){[self display:@"Refresh to recover this order."];return;}
 SFSafariViewController *safari=[[SFSafariViewController alloc]initWithURL:url];safari.delegate=self;[self presentViewController:safari animated:YES completion:nil];
}
- (void)refreshOrder {
 if(self.busy||![self owned]||self.presentedViewController)return;
 self.busy=YES;[self display:@"Checking your saved order…"];
 [self.client recoverFreeDiamondCheckoutWithCompletion:^(NSDictionary *reply,NSError *error){
  if(![self owned]){self.busy=NO;return;}
  if(error){self.busy=NO;[self display:@"Could not check the order. Tap Refresh to retry."];return;}
  if([reply[@"pending"]isEqual:@NO]){self.busy=NO;self.pending=nil;[self display:@"Choose a free diamond pack."];return;}
  self.pending=reply;
  if([reply[@"scope"]isEqual:@"registered-live-zero-diamond-claim"]){[self receive:reply];return;}
  if([reply[@"status"]isEqual:@"expired"]){
   [self.client acknowledgeFreeDiamondCheckout:reply[@"ios_session_id"] completion:^(NSDictionary *ack,NSError *failure){self.busy=NO;if(![self owned])return;if(!failure)self.pending=nil;[self display:failure?@"Refresh to retry expired-order cleanup.":@"Checkout expired. You can choose a pack again."];}];return;
  }
  self.busy=NO;[self display:@"Your order is waiting. Continue checkout or check again."];
 }];
}
- (void)receive:(NSDictionary *)receipt {
 // Read the current server wallet; another successful operation may have
 // changed it since the order was credited. Do not add a local pack amount.
 [self.client readPath:@"/saomd-api/v1/me" completion:^(NSDictionary *profile,NSError *error){
  NSNumber *balance=profile[@"diamonds"];
  BOOL valid=!error&&[self owned]&&[profile[@"id"]isEqual:self.owner[@"player_id"]]&&[balance isKindOfClass:NSNumber.class]&&
   CFGetTypeID((__bridge CFTypeRef)balance)!=CFBooleanGetTypeID()&&balance.doubleValue==balance.longLongValue&&balance.longLongValue>=0&&balance.longLongValue<=INT32_MAX;
  if(!valid||!self.wallet(balance.integerValue)){self.busy=NO;[self display:@"Order saved. Refresh to update your balance."];return;}
  [self.client acknowledgeFreeDiamondCheckout:receipt[@"ios_session_id"] completion:^(NSDictionary *ack,NSError *failure){
   self.busy=NO;if(![self owned])return;if(failure){[self display:@"Diamonds received. Refresh to finish the receipt."];return;}
   self.pending=nil;[self display:@"Choose a free diamond pack."];
   UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Receive" message:[NSString stringWithFormat:@"Memory Diamonds ×%@\n\nreceived!",receipt[@"credited"]] preferredStyle:UIAlertControllerStyleAlert];
   [alert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleDefault handler:nil]];[self presentViewController:alert animated:YES completion:nil];
  }];
 }];
}
@end
extern "C" BOOL sao_present_free_shop(SAOBackendClient *client,BOOL(^current)(void),BOOL(^wallet)(NSInteger)){
 if(!NSThread.isMainThread||!client||!current||!wallet||!current())return NO;
 NSDictionary *owner=[client existingPublicOwner:nil];if(!owner)return NO;
 UIWindow *window=nil;for(UIScene *scene in UIApplication.sharedApplication.connectedScenes)if(scene.activationState==UISceneActivationStateForegroundActive&&[scene isKindOfClass:UIWindowScene.class])for(UIWindow *candidate in ((UIWindowScene *)scene).windows)if(candidate.isKeyWindow)window=candidate;
 UIViewController *root=window.rootViewController;if(!root||root.presentedViewController)return NO;
 SAOFreeShopPage *page=[[SAOFreeShopPage alloc]initWithStyle:UITableViewStyleInsetGrouped];page.client=client;page.owner=owner;page.current=current;page.wallet=wallet;
 UINavigationController *navigation=[[UINavigationController alloc]initWithRootViewController:page];navigation.modalPresentationStyle=UIModalPresentationFullScreen;[root presentViewController:navigation animated:YES completion:nil];return YES;
}
