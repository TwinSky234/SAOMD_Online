static NSString *materialTicketCatalogPath(uint32_t event){
 return [NSString stringWithFormat:@"/saomd-medal-scout/material-catalog?build=%@&event_id=%u",
  NSBundle.mainBundle.infoDictionary[@"CFBundleVersion"]?:@"0",event];
}

static NSArray *materialTicketBanners(NSDictionary *catalog,uint32_t event,NSString *owner){
 if(!owner||![catalog[@"scope"]isEqual:@"registered-material-ticket-scout"]||
    ![catalog[@"event_id"]isEqual:@(event)]||![catalog[@"player_id"]isEqual:owner])return nil;
 NSArray *rows=catalog[@"banners"];
 if(![rows isKindOfClass:NSArray.class]||rows.count>16)return nil;
 NSMutableSet *seen=[NSMutableSet set];
 for(id row in rows){
  if(![row isKindOfClass:NSDictionary.class])return nil;
  id key=row[@"artwork"],name=row[@"name"],currency=row[@"currency_name"],banner=row[@"id"];
  if(!SAOMedalNumber(banner,1)||[seen containsObject:banner]||!SAOMedalNumber(row[@"item_id"],1)||
     !SAOMedalNumber(row[@"revision"],1)||!SAOMedalNumber(row[@"item_balance"],0)||
     !SAOMedalNumber(row[@"cost"],1)||[row[@"cost"]longLongValue]>1000||
     ![name isKindOfClass:NSString.class]||![name length]||[name length]>120||
     ![currency isKindOfClass:NSString.class]||![currency length]||[currency length]>120||
     ![key isKindOfClass:NSString.class]||[key length]>128||
     [key rangeOfString:@"^[A-Za-z0-9_.-]+[.]png$" options:NSRegularExpressionSearch].location==NSNotFound||
     !saomd::scoutDisplaySchedule(row).scheduled)return nil;
  NSArray *pool=row[@"pool"];
  if(![pool isKindOfClass:NSArray.class]||pool.count<1||pool.count>128)return nil;
  for(id reward in pool)if(![reward isKindOfClass:NSDictionary.class]||
     ![@[@1,@2,@4]containsObject:reward[@"reward_type"]?:NSNull.null]||!SAOMedalNumber(reward[@"reward_id"],1-[reward[@"reward_type"]isEqual:@4])||
     ([reward[@"reward_type"]isEqual:@4]&&![reward[@"reward_id"]isEqual:@0])||
     !SAOMedalNumber(reward[@"amount"],1)||!SAOMedalNumber(reward[@"weight"],1)||
     ![reward[@"name"]isKindOfClass:NSString.class]||![reward[@"name"]length]||[reward[@"name"]length]>180)return nil;
  [seen addObject:banner];
 }
 return rows;
}

@interface SAOMaterialTicketPage : UITableViewController
@property(nonatomic,strong) SAOBackendClient *client;
@property(nonatomic,copy) NSString *owner;
@property(nonatomic,copy) NSArray *banners;
@property(nonatomic,copy) NSDictionary *artPaths;
@property(nonatomic) uint32_t eventID;
@property(nonatomic) BOOL redeeming;
@property(nonatomic) NSUInteger generation;
@end

@implementation SAOMaterialTicketPage
- (void)viewDidLoad {
 [super viewDidLoad];
 [self showCatalogMessage:@"Loading Ticket Scouts…"];
 self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(recoverDraw)];
 [self recoverDraw];
}
- (void)showCatalogMessage:(NSString *)message {
 if(!message){self.tableView.backgroundView=nil;return;}
 UILabel *label=[UILabel new];
 label.text=message;label.numberOfLines=0;label.textAlignment=NSTextAlignmentCenter;label.textColor=UIColor.secondaryLabelColor;
 self.tableView.backgroundView=label;
}
- (BOOL)isCurrent {
 return [[[self.client existingPublicOwner:nil] objectForKey:@"player_id"] isEqual:self.owner];
}
- (void)refreshCatalog {
 NSUInteger generation=++self.generation;
 __weak SAOMaterialTicketPage *weak=self;
 [self.client readPath:materialTicketCatalogPath(self.eventID) completion:^(NSDictionary *reply,NSError *error){
  SAOMaterialTicketPage *page=weak;
  if(!page||page.generation!=generation||![page isCurrent])return;
  NSArray *banners=error?nil:materialTicketBanners(reply,page.eventID,page.owner);
  page.banners=banners?:@[];
  [page showCatalogMessage:banners.count?nil:banners?@"This Ticket Scout has ended.":@"Could not load Ticket Scouts. Tap Refresh to try again."];
  [page.tableView reloadData];
  if(!banners.count)return;
  NSMutableOrderedSet *keys=[NSMutableOrderedSet orderedSet];
  for(NSDictionary *banner in banners)[keys addObject:banner[@"artwork"]];
  SAOScoutArtPrepareKeys(keys.array,^BOOL{
   SAOMaterialTicketPage *live=weak;
   return live&&live.generation==generation&&[live isCurrent];
  },^(NSDictionary *paths,__unused NSError *failure){
   SAOMaterialTicketPage *live=weak;
   if(!live||live.generation!=generation||![live isCurrent])return;
   live.artPaths=paths;
   [live.tableView reloadData];
  });
 }];
}
- (void)runDraw:(NSDictionary *)selection {
 if(self.redeeming||![self isCurrent])return;
 self.redeeming=YES;
 __weak SAOMaterialTicketPage *weak=self;
 [self.client redeemMaterialTicket:selection event:self.eventID completion:^(NSDictionary *receipt,NSError *error){
  SAOMaterialTicketPage *page=weak;
  if(!page||![page isCurrent])return;
  page.redeeming=NO;
  [page refreshCatalog];
  if(!page.view.window||page.navigationController.topViewController!=page||[receipt[@"pending"]isEqual:@NO])return;
  NSDictionary *reward=receipt[@"result"];
  NSString *title=reward?@"Reward sent to Gift Box":@"Ticket Scout";
  NSString *message=error?@"Could not confirm this draw. Refresh the page to recover it.":
    reward?[NSString stringWithFormat:@"%@ × %@",reward[@"name"],reward[@"amount"]]:receipt[@"error"];
  if(![message isKindOfClass:NSString.class]||!message.length)return;
  UIAlertController *result=[UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
  [result addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
  [page presentViewController:result animated:YES completion:nil];
 }];
}
- (void)recoverDraw {[self runDraw:nil];}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {return self.banners.count;}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {return 1;}
- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
 return self.artPaths[self.banners[section][@"artwork"]]?185:0;
}
- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
 NSString *path=self.artPaths[self.banners[section][@"artwork"]];
 if(!path)return nil;
 UIImageView *poster=[[UIImageView alloc]initWithImage:[UIImage imageWithContentsOfFile:path]];
 poster.contentMode=UIViewContentModeScaleAspectFit;
 poster.accessibilityLabel=self.banners[section][@"name"];
 return poster;
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
 const auto schedule=saomd::scoutDisplaySchedule(self.banners[section]);
 NSDateFormatter *formatter=[NSDateFormatter new];formatter.dateStyle=NSDateFormatterMediumStyle;formatter.timeStyle=NSDateFormatterShortStyle;
 return [NSString stringWithFormat:@"Ends %@\nRewards are sent to the Gift Box.",[formatter stringFromDate:[NSDate dateWithTimeIntervalSince1970:schedule.closes]]];
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)index {
 UITableViewCell *cell=[tableView dequeueReusableCellWithIdentifier:@"material-ticket-offer"];
 if(!cell)cell=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"material-ticket-offer"];
 NSDictionary *banner=self.banners[index.section];
 cell.textLabel.text=banner[@"name"];cell.textLabel.numberOfLines=2;
 cell.detailTextLabel.text=[NSString stringWithFormat:@"%@ ticket cost · %@ owned",banner[@"cost"],banner[@"item_balance"]];
 cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;
 return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)index {
 [tableView deselectRowAtIndexPath:index animated:YES];
 if(self.redeeming||index.section>=self.banners.count)return;
 NSDictionary *banner=self.banners[index.section];
 if([banner[@"item_balance"]longLongValue]<[banner[@"cost"]longLongValue])return;
 NSString *question=[NSString stringWithFormat:@"Use %@ %@ to draw one reward?",banner[@"cost"],banner[@"currency_name"]];
 UIAlertController *dialog=[UIAlertController alertControllerWithTitle:banner[@"name"] message:question preferredStyle:UIAlertControllerStyleAlert];
 [dialog addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
 __weak SAOMaterialTicketPage *weak=self;
 [dialog addAction:[UIAlertAction actionWithTitle:@"Scout" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action){
  [weak runDraw:@{@"banner_id":banner[@"id"],@"revision":banner[@"revision"],@"expected_items":banner[@"item_balance"]}];
 }]];
 [self presentViewController:dialog animated:YES completion:nil];
}
@end
