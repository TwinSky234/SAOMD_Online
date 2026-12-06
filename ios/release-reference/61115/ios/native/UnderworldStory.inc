// Included by AccountMenuRuntime.mm. This optional episode owns its own view
// and bookmark. It does not change the game's quest or player-save structures.

static NSURL *underworldEpisodeURL() {
 return [NSBundle.mainBundle URLForResource:@"echoes-at-the-ferry" withExtension:@"json" subdirectory:@"Underworld"];
}

static UILabel *underworldLabel(UIFontTextStyle style,UIColor *color) {
 auto label=[UILabel new];
 label.font=[UIFont preferredFontForTextStyle:style];
 label.adjustsFontForContentSizeCategory=YES;
 label.textColor=color;
 label.numberOfLines=0;
 return label;
}

static UIButton *underworldButton(NSString *title,UIColor *color,BOOL filled) {
 auto config=filled?UIButtonConfiguration.filledButtonConfiguration:UIButtonConfiguration.tintedButtonConfiguration;
 config.title=title;
 config.baseBackgroundColor=color;
 config.baseForegroundColor=filled?[UIColor colorWithRed:.05 green:.14 blue:.18 alpha:1]:color;
 config.contentInsets=NSDirectionalEdgeInsetsMake(9,14,9,14);
 config.cornerStyle=UIButtonConfigurationCornerStyleMedium;
 auto button=[UIButton buttonWithConfiguration:config primaryAction:nil];
 [button.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;
 button.titleLabel.adjustsFontForContentSizeCategory=YES;
 return button;
}

@interface SAOUnderworldStory : UIViewController
- (instancetype)initWithOwner:(NSString *)owner current:(BOOL (^)(void))current;
@end

@implementation SAOUnderworldStory {
 NSString *_bookmark;
 NSString *_title;
 NSArray<NSDictionary *> *_pages;
 NSDictionary<NSString *,UIImage *> *_portraits;
 BOOL (^_current)(void);
 NSUInteger _page;
 UILabel *_titleLabel;
 UILabel *_scene;
 UILabel *_speaker;
 UILabel *_line;
 UILabel *_counter;
 UIImageView *_portrait;
 UIScrollView *_scroll;
 UIButton *_back;
 UIButton *_next;
}

- (instancetype)initWithOwner:(NSString *)owner current:(BOOL (^)(void))current {
 if(owner.length!=36||![[NSUUID alloc]initWithUUIDString:owner]||!current)return nil;
 NSURL *source=underworldEpisodeURL();
 NSData *data=source?[NSData dataWithContentsOfURL:source]:nil;
 if(!data.length||data.length>65536)return nil;
 id decoded=[NSJSONSerialization JSONObjectWithData:data options:0 error:nullptr];
 if(![decoded isKindOfClass:NSDictionary.class]||![decoded[@"version"] isEqual:@1]||
    ![decoded[@"id"] isEqual:@"echoes-at-the-ferry"]||![decoded[@"title"] isKindOfClass:NSString.class]||
    ![decoded[@"pages"] isKindOfClass:NSArray.class])return nil;
 NSArray *pages=decoded[@"pages"];
 NSString *title=decoded[@"title"];
 if(!pages.count||pages.count>80||!title.length||title.length>64)return nil;
 NSMutableDictionary *portraits=[NSMutableDictionary dictionary];
 for(NSString *key in @[@"eugeo",@"eydis"]){
  NSURL *file=[NSBundle.mainBundle URLForResource:key withExtension:@"png" subdirectory:@"Underworld"];
  UIImage *portrait=file?[UIImage imageWithContentsOfFile:file.path]:nil;
  if(!portrait)return nil;
  portraits[key]=portrait;
 }
 for(id page in pages){
  if(![page isKindOfClass:NSDictionary.class])return nil;
  for(NSString *field in @[@"scene",@"speaker",@"line",@"portrait"]){
   id value=page[field];
   if(![value isKindOfClass:NSString.class]||![value length]||[value length]>400)return nil;
  }
  if(!portraits[page[@"portrait"]])return nil;
 }
 self=[super initWithNibName:nil bundle:nil];
 if(!self)return nil;
 _pages=[pages copy];
 _portraits=[portraits copy];
 _title=[title copy];
 _current=[current copy];
 _bookmark=[@"UnderworldStoryProgress.v1.echoes-at-the-ferry." stringByAppendingString:owner.lowercaseString];
 NSInteger saved=[NSUserDefaults.standardUserDefaults integerForKey:_bookmark];
 _page=saved>=0&&static_cast<NSUInteger>(saved)<=_pages.count?static_cast<NSUInteger>(saved):0;
 self.modalPresentationStyle=UIModalPresentationFullScreen;
 return self;
}

- (void)viewDidLoad {
 [super viewDidLoad];
 self.view.backgroundColor=[UIColor colorWithRed:.055 green:.075 blue:.105 alpha:1];
 self.view.accessibilityViewIsModal=YES;
 const auto mint=[UIColor colorWithRed:.65 green:.94 blue:.88 alpha:1];
 const auto muted=[UIColor colorWithRed:.72 green:.79 blue:.86 alpha:1];
 const auto white=UIColor.whiteColor;
 auto name=underworldLabel(UIFontTextStyleTitle3,white);
 name.text=@"Underworld";
 auto close=underworldButton(@"Close",mint,NO);
 [close addTarget:self action:@selector(closeEpisode) forControlEvents:UIControlEventTouchUpInside];
 auto toolbar=[[UIStackView alloc]initWithArrangedSubviews:@[name,close]];
 toolbar.alignment=UIStackViewAlignmentCenter;
 toolbar.spacing=8;

 _scene=underworldLabel(UIFontTextStyleSubheadline,mint);
 _scene.accessibilityTraits|=UIAccessibilityTraitHeader;
 _titleLabel=underworldLabel(UIFontTextStyleTitle2,white);
 _titleLabel.text=_title;
 _titleLabel.accessibilityTraits|=UIAccessibilityTraitHeader;
 _portrait=[UIImageView new];
 _portrait.backgroundColor=[UIColor colorWithRed:.09 green:.12 blue:.17 alpha:1];
 _portrait.contentMode=UIViewContentModeScaleAspectFit;
 _portrait.clipsToBounds=YES;
 _portrait.layer.cornerRadius=12;
 _portrait.isAccessibilityElement=NO;
 _speaker=underworldLabel(UIFontTextStyleHeadline,mint);
 _line=underworldLabel(UIFontTextStyleBody,white);
 _counter=underworldLabel(UIFontTextStyleFootnote,muted);

 auto card=[[UIStackView alloc]initWithArrangedSubviews:@[_speaker,_line,_counter]];
 card.axis=UILayoutConstraintAxisVertical;
 card.spacing=9;
 card.layoutMarginsRelativeArrangement=YES;
 card.directionalLayoutMargins=NSDirectionalEdgeInsetsMake(14,15,14,15);
 card.backgroundColor=[UIColor colorWithRed:.10 green:.14 blue:.19 alpha:1];
 card.layer.cornerRadius=12;
 auto body=[[UIStackView alloc]initWithArrangedSubviews:@[_titleLabel,_scene,_portrait,card]];
 body.axis=UILayoutConstraintAxisVertical;
 body.spacing=12;
 body.translatesAutoresizingMaskIntoConstraints=NO;
 _scroll=[UIScrollView new];
 _scroll.alwaysBounceVertical=NO;
 [_scroll addSubview:body];
 auto ratio=[_portrait.heightAnchor constraintEqualToAnchor:_portrait.widthAnchor multiplier:.75];
 ratio.priority=999;
 auto safe=self.view.safeAreaLayoutGuide;
 [NSLayoutConstraint activateConstraints:@[
  [body.leadingAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.leadingAnchor],
  [body.trailingAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.trailingAnchor],
  [body.topAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.topAnchor],
  [body.bottomAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.bottomAnchor],
  [body.widthAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.widthAnchor],
  ratio
 ]];
 _back=underworldButton(@"Back",mint,NO);
 _next=underworldButton(@"Next",mint,YES);
 [_back addTarget:self action:@selector(back) forControlEvents:UIControlEventTouchUpInside];
 [_next addTarget:self action:@selector(next) forControlEvents:UIControlEventTouchUpInside];
 auto buttons=[[UIStackView alloc]initWithArrangedSubviews:@[_back,_next]];
 buttons.distribution=UIStackViewDistributionFillEqually;
 buttons.spacing=10;
 auto column=[[UIStackView alloc]initWithArrangedSubviews:@[toolbar,_scroll,buttons]];
 column.axis=UILayoutConstraintAxisVertical;
 column.spacing=14;
 column.translatesAutoresizingMaskIntoConstraints=NO;
 [self.view addSubview:column];
 auto width=[column.widthAnchor constraintEqualToAnchor:safe.widthAnchor constant:-32];
 width.priority=999;
 [NSLayoutConstraint activateConstraints:@[
  width,
  [_portrait.heightAnchor constraintLessThanOrEqualToAnchor:safe.heightAnchor multiplier:.48],
  [column.widthAnchor constraintLessThanOrEqualToConstant:610],
  [column.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
  [column.topAnchor constraintEqualToAnchor:safe.topAnchor constant:8],
  [column.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-12]
 ]];
 [self showPage];
}

- (void)showPage {
 BOOL ended=_page==_pages.count;
 NSDictionary *shown=_pages[ended?_pages.count-1:_page];
 _scene.text=ended?@"Episode complete":shown[@"scene"];
 _portrait.image=_portraits[shown[@"portrait"]];
 _speaker.text=ended?_title:shown[@"speaker"];
 _line.text=ended?@"You reached the end of the crossing.":shown[@"line"];
 _counter.text=ended?nil:[NSString stringWithFormat:@"%lu / %lu",(unsigned long)_page+1,(unsigned long)_pages.count];
 _counter.hidden=ended;
 _back.enabled=_page>0;
 UIButtonConfiguration *configuration=_next.configuration;
 configuration.title=ended?@"Replay":_page+1==_pages.count?@"Finish":@"Next";
 _next.configuration=configuration;
 [self.view layoutIfNeeded];
 [_scroll setContentOffset:CGPointZero animated:NO];
}

- (void)closeEpisode {
 [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)goToPage:(NSUInteger)page {
 if(!_current()){[self closeEpisode];return;}
 if(page>_pages.count)return;
 _page=page;
 [NSUserDefaults.standardUserDefaults setInteger:page forKey:_bookmark];
 [self showPage];
 UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification,_speaker);
}

- (void)back {
 if(_page>0)[self goToPage:_page-1];
}

- (void)next {
 [self goToPage:_page==_pages.count?0:_page+1];
}
@end
