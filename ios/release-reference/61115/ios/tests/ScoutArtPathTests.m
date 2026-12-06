#import "../backend/SAOScoutArt.h"
#include <assert.h>
#include <stdio.h>
int main(void){@autoreleasepool{
 NSFileManager *fm=NSFileManager.defaultManager;
 NSURL *base=[[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES]URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
 NSURL *support=[base URLByAppendingPathComponent:@"real/Library/Application Support" isDirectory:YES];
 NSURL *cache=[support URLByAppendingPathComponent:@"SAOMDResources/ios-scout-art-1" isDirectory:YES];
 assert([fm createDirectoryAtURL:cache withIntermediateDirectories:YES attributes:nil error:nil]);
 NSURL *alias=[base URLByAppendingPathComponent:@"alias" isDirectory:YES];
 assert([fm createSymbolicLinkAtPath:alias.path withDestinationPath:[base URLByAppendingPathComponent:@"real"].path error:nil]);
 NSURL *aliasedSupport=[alias URLByAppendingPathComponent:@"Library/Application Support" isDirectory:YES];
 assert([SAOScoutArtCacheRoot(aliasedSupport).path isEqual:cache.URLByResolvingSymlinksInPath.path]);
 assert([SAOScoutArtCacheRoot(support).path isEqual:cache.URLByResolvingSymlinksInPath.path]);
 assert(!SAOScoutArtCacheRoot([NSURL URLWithString:@"https://invalid.example/support"]));
 assert(SAOScoutArtSetAliases(@{@"images/lottery/image_lottery_tutorial_555001_s.png":@"dream_stage_default.jpg"}));
 for(NSString *name in @[@"../save.png",@"images/lottery/../save.png",@"ui/name_input.png",@"images/lottery/banner.png?x",@"/images/lottery/banner.png"])
  assert(!SAOScoutArtSetAliases(@{name:@"dream_stage_default.jpg"}));
 assert(!SAOScoutArtSetAliases(@{@"images/lottery/banner.png":@"../outside.png"}));
 assert(!SAOScoutArtOriginalPath(@"../save.png"));
 assert(SAOScoutArtSetAliases(@{}));
 NSURL *outside=[base URLByAppendingPathComponent:@"outside" isDirectory:YES];
 assert([fm createDirectoryAtURL:outside withIntermediateDirectories:YES attributes:nil error:nil]);
 assert([fm removeItemAtURL:cache error:nil]);
 assert([fm createSymbolicLinkAtPath:cache.path withDestinationPath:outside.path error:nil]);
 assert(!SAOScoutArtCacheRoot(support));
 assert(!SAOScoutArtCacheRoot(aliasedSupport));
 assert([fm removeItemAtURL:base error:nil]);
 puts("PASS: Scout cache accepts system parent aliases and rejects redirected cache roots.");
}return 0;}
