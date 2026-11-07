#import "FreeShopPage.h"
#import <UIKit/UIKit.h>
#import <SafariServices/SafariServices.h>

static NSArray<NSDictionary *> *shopBundles(void) {
 return @[
  @{@"id":@"bundle-9502901",@"name":@"Rainbow Essence Pack",@"art":@"202004_announce_pack_4"},
  @{@"id":@"bundle-9500901",@"name":@"New Year Great Pack Special",@"art":@"201901_announce_pack_2"},
  @{@"id":@"bundle-9502601",@"name":@"Almighty S. H. Crystal 50 Pack",@"art":@"202004_announce_pack_1"}
 ];
}
static NSArray<NSNumber *> *standardPacks(void) {return @[@5,@25,@50,@125,@250,@360,@700];}
static UIImage *shopArtwork(NSString *name) {
 NSString *path=[NSBundle.mainBundle pathForResource:name ofType:@"png" inDirectory:@"SAOMDShopArt"];
 return path?[UIImage imageWithContentsOfFile:path]:nil;
}
static UIColor *shopBackground(void) {return [UIColor colorWithRed:0.07 green:0.11 blue:0.15 alpha:1];}

@interface SAOShopPackCell : UITableViewCell
@property(nonatomic,strong) UIImageView *art;
@property(nonatomic,strong) UILabel *price;
@property(nonatomic) BOOL banner;
@end
@implementation SAOShopPackCell
- (instancetype)initWithImage:(UIImage *)image banner:(BOOL)banner title:(NSString *)title {
 self=[super initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
 if(!self)return nil;
 self.banner=banner;
 self.backgroundColor=UIColor.clearColor;
 self.selectionStyle=UITableViewCellSelectionStyleNone;
 self.isAccessibilityElement=YES;
 self.accessibilityTraits=UIAccessibilityTraitButton;
 self.accessibilityLabel=[NSString stringWithFormat:@"%@, free, zero Singapore dollars",title];
 self.art=[[UIImageView alloc]initWithImage:image];
 self.art.contentMode=UIViewContentModeScaleAspectFit;
 [self.contentView addSubview:self.art];
 self.price=[UILabel new];
 self.price.font=[UIFont boldSystemFontOfSize:13];
 self.price.text=@"FREE · S$0";
 self.price.textAlignment=NSTextAlignmentCenter;
 self.price.textColor=UIColor.whiteColor;
 self.price.backgroundColor=[UIColor colorWithRed:0.08 green:0.31 blue:0.46 alpha:1];
 self.price.layer.cornerRadius=5;
 self.price.layer.masksToBounds=YES;
 [self.contentView addSubview:self.price];
 if(!image){self.textLabel.text=title;self.textLabel.textColor=UIColor.whiteColor;}
 return self;
}
- (void)layoutSubviews {
 [super layoutSubviews];
 CGFloat width=MIN(CGRectGetWidth(self.contentView.bounds)-20,560);
 CGFloat left=(CGRectGetWidth(self.contentView.bounds)-width)*0.5;
 CGFloat height=CGRectGetHeight(self.contentView.bounds);
 self.art.frame=CGRectMake(left,0,width,height-(self.banner?36:0));
 CGFloat priceWidth=MIN(100,width*0.26);
 CGFloat priceHeight=self.banner?28:MAX(19,MIN(28,height*0.28));
 self.price.frame=CGRectMake(left+width-priceWidth-12,self.banner?height-31:height*0.56,priceWidth,priceHeight);
}
@end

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
 self.tableView.backgroundColor=shopBackground();
 self.tableView.separatorStyle=UITableViewCellSeparatorStyleNone;
 self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(closeShop)];
 self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(refreshOrder)];
 [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(returned:) name:UIApplicationDidBecomeActiveNotification object:nil];
 [self refreshOrder];
}
- (void)dealloc {[NSNotificationCenter.defaultCenter removeObserver:self];}
- (void)closeShop {self.closed=YES;[self.navigationController dismissViewControllerAnimated:YES completion:nil];}
- (void)returned:(NSNotification *)note {if(!self.presentedViewController)[self refreshOrder];}
- (void)safariViewControllerDidFinish:(SFSafariViewController *)controller {[controller dismissViewControllerAnimated:YES completion:^{[self refreshOrder];}];}
- (void)display:(NSString *)message {self.message=message;[self.tableView reloadData];}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)table {return self.pending?1:2;}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {
 return self.pending?2:section==0?shopBundles().count:standardPacks().count;
}
- (NSString *)tableView:(UITableView *)table titleForHeaderInSection:(NSInteger)section {
 if(self.pending)return self.message;
 return section==0?(self.message?:@"Featured Bundles"):@"Memory Diamonds";
}
- (NSString *)tableView:(UITableView *)table titleForFooterInSection:(NSInteger)section {
 return !self.pending&&section==0?@"Bundle materials are delivered to Gift Box. All orders are S$0.":nil;
}
- (void)tableView:(UITableView *)table willDisplayHeaderView:(UIView *)view forSection:(NSInteger)section {
 if([view isKindOfClass:UITableViewHeaderFooterView.class])((UITableViewHeaderFooterView *)view).textLabel.textColor=UIColor.whiteColor;
}
- (void)tableView:(UITableView *)table willDisplayFooterView:(UIView *)view forSection:(NSInteger)section {
 if([view isKindOfClass:UITableViewHeaderFooterView.class])((UITableViewHeaderFooterView *)view).textLabel.textColor=UIColor.lightGrayColor;
}
- (CGFloat)tableView:(UITableView *)table heightForRowAtIndexPath:(NSIndexPath *)index {
 if(self.pending)return 54;
 CGFloat width=MIN(CGRectGetWidth(table.bounds)-20,560);
 return index.section==0?width*320.0/680.0+36:width*0.32+4;
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)index {
 UITableViewCell *cell;
 if(self.pending){
  cell=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
  cell.textLabel.text=index.row==0?@"Continue free checkout":@"Check order and receive diamonds";
 }else if(index.section==0){
  NSDictionary *pack=shopBundles()[index.row];
  cell=[[SAOShopPackCell alloc]initWithImage:shopArtwork(pack[@"art"]) banner:YES title:pack[@"name"]];
 }else{
  NSString *art=[NSString stringWithFormat:@"image_diamond_shop_list_emergency_%ld",(long)index.row+1];
  NSString *title=[NSString stringWithFormat:@"Memory Diamonds ×%@",standardPacks()[index.row]];
  cell=[[SAOShopPackCell alloc]initWithImage:shopArtwork(art) banner:NO title:title];
 }
 cell.userInteractionEnabled=!self.busy;
 cell.contentView.alpha=self.busy?0.6:1;
 return cell;
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)index {
 [table deselectRowAtIndexPath:index animated:YES];if(self.busy||![self owned])return;
 if(self.pending){if(index.row==0)[self openCheckout];else [self refreshOrder];return;}
 NSString *product=index.section==0?shopBundles()[index.row][@"id"]:[@"md-" stringByAppendingFormat:@"%@",standardPacks()[index.row]];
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
   NSString *bonus=[receipt[@"product_id"] hasPrefix:@"bundle-"]?@"\nBundle materials were sent to Gift Box.":@"";
   UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Receive" message:[NSString stringWithFormat:@"Memory Diamonds ×%@ received!%@",receipt[@"credited"],bonus] preferredStyle:UIAlertControllerStyleAlert];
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
 SAOFreeShopPage *page=[[SAOFreeShopPage alloc]initWithStyle:UITableViewStyleGrouped];page.client=client;page.owner=owner;page.current=current;page.wallet=wallet;
 UINavigationController *navigation=[[UINavigationController alloc]initWithRootViewController:page];navigation.modalPresentationStyle=UIModalPresentationFullScreen;[root presentViewController:navigation animated:YES completion:nil];return YES;
}
