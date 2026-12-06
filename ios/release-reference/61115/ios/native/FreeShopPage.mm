#import "FreeShopPage.h"
#import "GameplayRuntime.h"
#import <UIKit/UIKit.h>
#import <SafariServices/SafariServices.h>

namespace {
UIViewController *checkoutPresenter() {
 for(UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
  if(scene.activationState!=UISceneActivationStateForegroundActive||![scene isKindOfClass:UIWindowScene.class])continue;
  for(UIWindow *window in ((UIWindowScene *)scene).windows) {
   if(window.isKeyWindow&&!window.rootViewController.presentedViewController)return window.rootViewController;
  }
 }
 return nil;
}
}

@interface SAOFreeCheckout : NSObject<SFSafariViewControllerDelegate>
@property(nonatomic,strong) SAOBackendClient *client;
@property(nonatomic,copy) NSDictionary *owner;
@property(nonatomic,copy) BOOL(^current)(void);
@property(nonatomic,copy) BOOL(^wallet)(NSInteger);
@property(nonatomic) BOOL busy;
- (void)recoverForProduct:(NSString *)product;
@end

@implementation SAOFreeCheckout
- (BOOL)owned {
 return self.current&&self.current()&&[[self.client existingPublicOwner:nil]isEqual:self.owner];
}
- (void)message:(NSString *)text title:(NSString *)title {
 UIViewController *root=[self owned]?checkoutPresenter():nil;
 if(!root)return;
 UIAlertController *alert=[UIAlertController alertControllerWithTitle:title message:text preferredStyle:UIAlertControllerStyleAlert];
 [alert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleDefault handler:nil]];
 [root presentViewController:alert animated:YES completion:nil];
}
- (void)openCheckout:(NSDictionary *)reply {
 UIViewController *root=[self owned]?checkoutPresenter():nil;
 if(!root)return;
 NSString *link=[reply[@"ios_checkout_url"] isKindOfClass:NSString.class]?reply[@"ios_checkout_url"]:@"";
 NSURL *url=[NSURL URLWithString:link];
 if(![url.scheme isEqual:@"https"]||![url.host isEqual:@"checkout.stripe.com"]||url.user||url.password||
    (url.port&&url.port.integerValue!=443)||![url.path hasPrefix:@"/c/pay/"]){
  [self message:@"Reopen the Diamond Shop to recover your order." title:@"Diamond Shop"];return;
 }
 SFSafariViewController *safari=[[SFSafariViewController alloc]initWithURL:url];
 safari.delegate=self;
 [root presentViewController:safari animated:YES completion:nil];
}
- (void)safariViewControllerDidFinish:(SFSafariViewController *)controller {
 [controller dismissViewControllerAnimated:YES completion:^{[self recoverForProduct:nil];}];
}
- (void)receive:(NSDictionary *)receipt {
 // Use the authoritative balance. A concurrent award or Scout can change it
 // after the checkout was credited, so never add a pack amount locally.
 [self.client readPath:@"/saomd-api/v1/owned-profile" completion:^(NSDictionary *profile,NSError *error){
  if(![self owned]){self.busy=NO;return;}
  NSDictionary *player=profile[@"player"];
  NSNumber *balance=[player isKindOfClass:NSDictionary.class]?player[@"diamonds"]:nil;
  BOOL valid=!error&&[profile[@"scope"]isEqual:@"registered-owned-profile"]&&[profile[@"complete"]isEqual:@YES]&&
   [balance isKindOfClass:NSNumber.class]&&[player[@"id"]isEqual:self.owner[@"player_id"]]&&
   CFGetTypeID((__bridge CFTypeRef)balance)!=CFBooleanGetTypeID()&&balance.doubleValue==balance.longLongValue&&balance.longLongValue>=0&&balance.longLongValue<=INT32_MAX;
  // Keep the receipt recoverable until the native wallet and owned-profile
  // checkpoint both contain the server-confirmed balance.
  if(!valid||!self.wallet(balance.integerValue)||!sao_commit_gameplay_profile(profile)){
   self.busy=NO;[self message:@"Order saved. Reopen the Diamond Shop to update your balance." title:@"Diamond Shop"];return;
  }
  [self.client acknowledgeFreeDiamondCheckout:receipt[@"ios_session_id"] completion:^(NSDictionary *ack,NSError *failure){
   self.busy=NO;
   if(failure){[self message:@"Diamonds received. Reopen the Diamond Shop to finish the receipt." title:@"Diamond Shop"];return;}
   NSString *bonus=[receipt[@"product_id"] hasPrefix:@"bundle-"]?@"\nBundle materials were sent to Gift Box.":@"";
   [self message:[NSString stringWithFormat:@"Memory Diamonds ×%@ received!%@",receipt[@"credited"],bonus] title:@"Receive"];
  }];
 }];
}
- (void)startOrder:(NSString *)product {
 [self.client startFreeDiamondCheckout:product completion:^(NSDictionary *reply,NSError *error){
  self.busy=NO;
  if(![self owned])return;
  if(error){[self message:@"Could not prepare checkout. Reopen the Diamond Shop to recover your order." title:@"Diamond Shop"];return;}
  if([reply[@"status"]isEqual:@"exhausted"]){
   [self message:@"You’ve reached the purchase limit for this pack." title:@"Diamond Shop"];return;
  }
  [self openCheckout:reply];
 }];
}
- (void)recoverForProduct:(NSString *)product {
 if(self.busy||![self owned]||!checkoutPresenter())return;
 self.busy=YES;
 [self.client recoverFreeDiamondCheckoutWithCompletion:^(NSDictionary *reply,NSError *error){
  if(![self owned]){self.busy=NO;return;}
  if(error){self.busy=NO;[self message:@"Could not check the order. Reopen the Diamond Shop to retry." title:@"Diamond Shop"];return;}
  if([reply[@"pending"]isEqual:@NO]){
   if(product)[self startOrder:product];else self.busy=NO;
   return;
  }
  if([reply[@"scope"]isEqual:@"registered-live-zero-diamond-claim"]){[self receive:reply];return;}
  BOOL exhausted=[reply[@"status"]isEqual:@"exhausted"];
  if(exhausted&&!reply[@"ios_session_id"]){
   self.busy=NO;[self message:@"You’ve reached the purchase limit for this pack." title:@"Diamond Shop"];return;
  }
  if(exhausted||[reply[@"status"]isEqual:@"expired"]){
   [self.client acknowledgeFreeDiamondCheckout:reply[@"ios_session_id"] completion:^(NSDictionary *ack,NSError *failure){
    if(!failure&&!exhausted&&product&&[self owned]){[self startOrder:product];return;}
    self.busy=NO;
    if(failure)[self message:@"Reopen the Diamond Shop to finish closing the order." title:@"Diamond Shop"];
    else if(exhausted)[self message:@"You’ve reached the purchase limit for this pack." title:@"Diamond Shop"];
   }];
   return;
  }
  self.busy=NO;
  UIViewController *root=checkoutPresenter();
  if(!root)return;
  UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Diamond Shop" message:@"Your previous free order is still open." preferredStyle:UIAlertControllerStyleAlert];
  [alert addAction:[UIAlertAction actionWithTitle:@"Continue checkout" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action){
   dispatch_async(dispatch_get_main_queue(),^{[self openCheckout:reply];});
  }]];
  [alert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:nil]];
  [root presentViewController:alert animated:YES completion:nil];
 }];
}
@end

extern "C" void sao_run_free_checkout(SAOBackendClient *client,NSString *product,BOOL(^current)(void),BOOL(^wallet)(NSInteger)) {
 if(!NSThread.isMainThread||!client||!current||!wallet||!current())return;
 NSDictionary *owner=[client existingPublicOwner:nil];if(!owner)return;
 static SAOFreeCheckout *checkout;
 if(checkout.busy||!checkoutPresenter())return;
 checkout=[SAOFreeCheckout new];
 checkout.client=client;checkout.owner=owner;checkout.current=current;checkout.wallet=wallet;
 [checkout recoverForProduct:product];
}
