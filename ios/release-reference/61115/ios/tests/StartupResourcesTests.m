#import "../backend/SAOStartupResources.h"
#import <CommonCrypto/CommonDigest.h>
#include <stdio.h>
#include <stdlib.h>
@interface SAOStartupResources (SyntheticPins)
- (instancetype)initWithBundleDirectory:(NSURL *)bundle cacheDirectory:(NSURL *)cache sender:(SAOResourceSend)sender pins:(NSArray *)pins;
@end
static unsigned checks;static void require(BOOL b){if(!b)abort();++checks;}
static NSString *hash(NSData *d){unsigned char h[32];CC_SHA256(d.bytes,(CC_LONG)d.length,h);NSMutableString *s=[NSMutableString string];for(unsigned i=0;i<32;++i)[s appendFormat:@"%02x",h[i]];return s;}
static void waitFor(BOOL (^ready)(void)){NSDate *end=[NSDate dateWithTimeIntervalSinceNow:5];while(!ready()&&end.timeIntervalSinceNow>0)[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];require(ready());}
int main(){@autoreleasepool{
  NSFileManager *files=NSFileManager.defaultManager;
  NSURL *root=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:[@"saomd-resource-test-" stringByAppendingString:NSUUID.UUID.UUIDString]]];
  NSURL *bundle=[root URLByAppendingPathComponent:@"bundle"],*cache=[root URLByAppendingPathComponent:@"cache"];
  [files createDirectoryAtURL:[bundle URLByAppendingPathComponent:@"fonts"] withIntermediateDirectories:YES attributes:nil error:nil];
  NSData *font=[@"synthetic font" dataUsingEncoding:NSUTF8StringEncoding],*layout=[@"synthetic layout" dataUsingEncoding:NSUTF8StringEncoding];
  NSURL *fontFile=[bundle URLByAppendingPathComponent:@"fonts/test.ttf"];[font writeToURL:fontFile atomically:YES];
  NSArray *pins=@[@{@"path":@"fonts/test.ttf",@"sha256":hash(font),@"bytes":@(font.length)},@{@"path":@"ui/name/test.csb",@"sha256":hash(layout),@"bytes":@(layout.length)}];
  NSError *error=nil;SAOStartupLedger *ledger=[[SAOStartupLedger alloc]initWithURL:[root URLByAppendingPathComponent:@"ledger.json"] error:&error];
  NSString *owner=@"11111111-1111-4111-8111-111111111111",*fingerprint=[@"a" stringByPaddingToLength:64 withString:@"a" startingAtIndex:0];
  require([ledger observeBeforeStartup:YES credentialExists:NO gameDataExists:NO formationExists:NO error:&error]);
  require([ledger credentialWritten:fingerprint error:&error]&&[ledger bindOwner:owner fingerprint:fingerprint created:YES error:&error]);
  __block NSUInteger sends=0;__block BOOL current=YES;__block BOOL wrongBytes=NO;__block NSUInteger ownerChecks=0;
  BOOL (^ownerCurrent)(void)=^BOOL{require(NSThread.isMainThread);++ownerChecks;return current;};
  SAOResourceSend sender=^(NSURL *url,NSUInteger limit,void (^done)(NSInteger,NSData *,NSError *)){
    ++sends;require([url.scheme isEqual:@"https"]&&[url.host isEqual:@"dwttylsjxqgpukszxayf.supabase.co"]);
    require([url.path hasSuffix:hash(layout)]&&limit==layout.length);
    done(200,wrongBytes?[@"incorrect" dataUsingEncoding:NSUTF8StringEncoding]:layout,nil);
    done(200,[@"duplicate callback must be ignored" dataUsingEncoding:NSUTF8StringEncoding],nil);
  };
  SAOStartupResources *store=[[SAOStartupResources alloc]initWithBundleDirectory:bundle cacheDirectory:cache sender:sender pins:pins];
  require(store&&sends==0&&![files fileExistsAtPath:cache.path]);
  __block BOOL finished=NO;__block NSDictionary *reply=nil;__block NSError *failure=nil;NSMutableArray *progress=[NSMutableArray array];
  void (^complete)(NSDictionary *,NSError *)=^(NSDictionary *r,NSError *e){require(NSThread.isMainThread);reply=r;failure=e;finished=YES;};
  SAOResourceProgress report=^(NSDictionary *r){require(NSThread.isMainThread);[progress addObject:r];};
  [store prepareForFreshOwner:owner ledger:ledger ownerIsCurrent:ownerCurrent progress:report completion:complete];waitFor(^BOOL{return finished;});
  require(ownerChecks>=3);
  require(!failure&&[reply[@"resources_ready"] isEqual:@YES]&&[reply[@"complete_native_release"] isEqual:@NO]&&sends==1);
  require([reply[@"downloaded_files"] isEqual:@1]&&[reply[@"downloaded_bytes"] unsignedIntegerValue]==layout.length&&[reply[@"resolved_paths"] count]==2);
  NSString *named=[[[cache URLByAppendingPathComponent:@"original-ui-v1"]URLByAppendingPathComponent:@"ui/name/test.csb"]path];
  require([reply[@"resolved_paths"][@"ui/name/test.csb"]isEqual:named]&&[[NSData dataWithContentsOfFile:named]isEqual:layout]);
  require(progress.count==2&&[progress[0][@"downloaded_files"] isEqual:@0]&&[progress[1][@"downloaded_files"] isEqual:@1]);
  require([[NSData dataWithContentsOfURL:fontFile] isEqual:font]);
  // Reopening uses verified cache, makes no request and reports zero downloads.
  finished=NO;[store prepareForFreshOwner:owner ledger:ledger ownerIsCurrent:^BOOL{return current;} progress:report completion:complete];waitFor(^BOOL{return finished;});
  require(!failure&&sends==1&&[reply[@"downloaded_files"] isEqual:@0]);
  [@"bad named copy" writeToFile:named atomically:YES encoding:NSUTF8StringEncoding error:nil];finished=NO;
  [store prepareForFreshOwner:owner ledger:ledger ownerIsCurrent:^BOOL{return current;} progress:report completion:complete];waitFor(^BOOL{return finished;});
  require(!failure&&sends==1&&[[NSData dataWithContentsOfFile:named]isEqual:layout]);
  NSURL *object=[cache URLByAppendingPathComponent:hash(layout)];
  [@"corrupt" writeToURL:object atomically:YES encoding:NSUTF8StringEncoding error:nil];wrongBytes=YES;finished=NO;
  [store prepareForFreshOwner:owner ledger:ledger ownerIsCurrent:^BOOL{return current;} progress:report completion:complete];waitFor(^BOOL{return finished;});
  require(failure&&!reply&&sends==2);require(![[NSData dataWithContentsOfURL:object] isEqual:layout]);
  wrongBytes=NO;finished=NO;[store prepareForFreshOwner:owner ledger:ledger ownerIsCurrent:^BOOL{return current;} progress:report completion:complete];waitFor(^BOOL{return finished;});
  require(!failure&&sends==3&&[[NSData dataWithContentsOfURL:object] isEqual:layout]);
  // Existing bundled files are never overwritten if their identity differs.
  [@"different native font" writeToURL:fontFile atomically:YES encoding:NSUTF8StringEncoding error:nil];finished=NO;
  [store prepareForFreshOwner:owner ledger:ledger ownerIsCurrent:^BOOL{return current;} progress:report completion:complete];waitFor(^BOOL{return finished;});
  require(failure&&!reply&&sends==3);[font writeToURL:fontFile atomically:YES];
  current=NO;finished=NO;[store prepareForFreshOwner:owner ledger:ledger ownerIsCurrent:^BOOL{return current;} progress:report completion:complete];waitFor(^BOOL{return finished;});require(failure&&sends==3);
  current=YES;require([ledger completeOriginalTutorialForOwner:owner error:&error]);finished=NO;
  [store prepareForFreshOwner:owner ledger:ledger ownerIsCurrent:^BOOL{return current;} progress:report completion:complete];waitFor(^BOOL{return finished;});require(failure&&sends==3);
  for(NSString *path in @[@"../save",@"ui/../../save",@"/ui/test",@"ui/a%20b",@"ui/a?x"]){
    NSArray *bad=@[@{@"path":path,@"sha256":hash(layout),@"bytes":@(layout.length)}];
    require(![[SAOStartupResources alloc]initWithBundleDirectory:bundle cacheDirectory:cache sender:sender pins:bad]);
  }
  require([root.path hasPrefix:NSTemporaryDirectory()]&&[root.lastPathComponent hasPrefix:@"saomd-resource-test-"]);
  [files removeItemAtURL:root error:nil];printf("PASS: %u fresh-only startup asset, verified-cache, real-progress and retry assertions; synthetic bytes only.\n",checks);
}return 0;}
