#import "ExchangeShopPage.h"
#import "GameplayRuntime.h"
#import <UIKit/UIKit.h>

@interface SAOExchangeShopPage : UITableViewController
@property(nonatomic,strong) SAOBackendClient *client;
@property(nonatomic,copy) BOOL (^current)(void);
@property(nonatomic,copy) NSArray<NSDictionary *> *offers;
@property(nonatomic,copy) NSString *message;
@property(nonatomic) BOOL busy;
@property(nonatomic) BOOL closed;
@end

@implementation SAOExchangeShopPage
- (void)viewDidLoad {
 [super viewDidLoad];
 self.title=@"Exchange Shop";
 self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(closeShop)];
 self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(refresh)];
 [self refresh];
}
- (void)closeShop {
 self.closed=YES;
 [self.navigationController dismissViewControllerAnimated:YES completion:nil];
}
- (void)display:(NSString *)message {
 self.message=message;
 [self.tableView reloadData];
}
- (void)refresh {
 if(self.busy||self.closed||!self.current())return;
 self.busy=YES;
 [self display:@"Loading item exchanges…"];
 [self.client exchangeOffersWithCompletion:^(NSDictionary *reply,NSError *error){
  self.busy=NO;
  if(self.closed||!self.current())return;
  id offers=reply[@"offers"];
  if(error||![offers isKindOfClass:NSArray.class]||[offers count]>7){
   self.offers=nil;
   [self display:@"Could not load item exchanges. Tap Refresh to retry."];
   return;
  }
  self.offers=offers;
  [self display:nil];
 }];
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {
 return self.offers.count;
}
- (NSString *)tableView:(UITableView *)table titleForHeaderInSection:(NSInteger)section {
 if(self.message)return self.message;
 NSNumber *balance=sao_gameplay_exchange_balance();
 return balance?[NSString stringWithFormat:@"Stardust (Medium) owned: %@",balance]:@"Inventory unavailable. Return to Town and try again.";
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)index {
 UITableViewCell *cell=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
 NSDictionary *offer=self.offers[index.row],*cost=offer[@"cost"],*reward=offer[@"reward"];
 cell.textLabel.text=[NSString stringWithFormat:@"%@ ×%@",reward[@"name"],reward[@"amount"]];
 cell.detailTextLabel.text=[NSString stringWithFormat:@"%@ ×%@",cost[@"name"],cost[@"amount"]];
 cell.textLabel.enabled=!self.busy;
 cell.userInteractionEnabled=!self.busy;
 return cell;
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)index {
 [table deselectRowAtIndexPath:index animated:YES];
 if(self.busy||self.closed||!self.current())return;
 NSDictionary *offer=self.offers[index.row],*cost=offer[@"cost"],*reward=offer[@"reward"];
 if(sao_gameplay_delivery_pending()){[self display:@"A reward delivery is pending. Wait briefly, then tap Refresh."];return;}
 if(sao_gameplay_exchange_balance().intValue<[cost[@"amount"]intValue]){
  [self display:@"You need more Stardust (Medium) for this exchange."];
  return;
 }
 NSString *question=[NSString stringWithFormat:@"Trade %@ ×%@ for %@ ×%@?",cost[@"name"],cost[@"amount"],reward[@"name"],reward[@"amount"]];
 UIAlertController *confirm=[UIAlertController alertControllerWithTitle:@"Exchange" message:question preferredStyle:UIAlertControllerStyleAlert];
 [confirm addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
 [confirm addAction:[UIAlertAction actionWithTitle:@"Exchange" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
  if(self.closed||!self.current())return;
  self.busy=YES;
  [self display:@"Saving exchange…"];
  sao_perform_gameplay_exchange(offer[@"id"],^(NSDictionary *receipt,NSError *error){
   self.busy=NO;
   if(self.closed||!self.current())return;
   if(error){
    [self display:sao_gameplay_delivery_pending()?@"Exchange delivery is pending. Tap Refresh to check your inventory.":@"Exchange could not be completed. Check your inventory and try again."];
    return;
   }
   NSDictionary *received=receipt[@"awards"][@"offer"][@"reward"];
   [self display:[NSString stringWithFormat:@"Received %@ ×%@",received[@"name"],received[@"amount"]]];
  });
 }]];
 [self presentViewController:confirm animated:YES completion:nil];
}
@end

BOOL SAOPresentExchangeShop(SAOBackendClient *client, BOOL (^current)(void)){
 if(!NSThread.isMainThread||!client||!current||!current())return NO;
 for(UIScene *scene in UIApplication.sharedApplication.connectedScenes){
  if(scene.activationState!=UISceneActivationStateForegroundActive||![scene isKindOfClass:UIWindowScene.class])continue;
  for(UIWindow *window in ((UIWindowScene *)scene).windows){
   UIViewController *root=window.rootViewController;
   if(!window.isKeyWindow||!root||root.presentedViewController)continue;
   SAOExchangeShopPage *page=[[SAOExchangeShopPage alloc]initWithStyle:UITableViewStyleInsetGrouped];
   page.client=client;
   page.current=current;
   UINavigationController *nav=[[UINavigationController alloc]initWithRootViewController:page];
   nav.modalPresentationStyle=UIModalPresentationFullScreen;
   [root presentViewController:nav animated:YES completion:nil];
   return YES;
  }
 }
 return NO;
}
