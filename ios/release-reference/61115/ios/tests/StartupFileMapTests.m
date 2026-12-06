#import "../backend/SAOStartupFileMap.h"
#include <stdio.h>
@interface SAOStartupFileMap(TestPins)
- (instancetype)initWithResult:(NSDictionary *)result bundleDirectory:(NSURL *)bundle cacheDirectory:(NSURL *)cache
    owner:(NSString *)owner ledger:(SAOStartupLedger *)ledger ownerIsCurrent:(BOOL(^)(void))current pins:(NSArray *)pins;
@end
static unsigned checks;static void require(BOOL n){if(!n)abort();++checks;}
int main(){@autoreleasepool{
 NSURL *root=[[NSURL fileURLWithPath:NSTemporaryDirectory()]URLByAppendingPathComponent:[@"saomd-file-map-" stringByAppendingString:NSUUID.UUID.UUIDString]];
 NSURL *bundle=[root URLByAppendingPathComponent:@"bundle"],*cache=[root URLByAppendingPathComponent:@"cache"];
 [NSFileManager.defaultManager createDirectoryAtURL:cache withIntermediateDirectories:YES attributes:nil error:nil];
 NSString *sha=@"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",*name=@"ui/name_entry/name.plist",*owner=@"11111111-1111-4111-8111-111111111111";
 NSURL *file=[[cache URLByAppendingPathComponent:@"original-ui-v1"]URLByAppendingPathComponent:name];
 [NSFileManager.defaultManager createDirectoryAtURL:file.URLByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil];
 require([[@"abc" dataUsingEncoding:NSUTF8StringEncoding]writeToURL:file atomically:YES]);
 NSURL *ledgerFile=[root URLByAppendingPathComponent:@"metadata/ledger.json"];
 SAOStartupLedger *ledger=[[SAOStartupLedger alloc]initWithURL:ledgerFile error:nil];
 require([ledger observeBeforeStartup:YES credentialExists:NO gameDataExists:NO formationExists:NO error:nil]);
 require([ledger credentialWritten:sha error:nil]);require([ledger bindOwner:owner fingerprint:sha created:YES error:nil]);
 NSArray *pins=@[@{@"path":name,@"sha256":sha,@"bytes":@3}];
 NSDictionary *result=@{@"scope":@"exact-original-startup-ui-subset",@"resources_ready":@YES,@"complete_native_release":@NO,@"resolved_paths":@{name:file.path}};
 __block BOOL current=YES;
 SAOStartupFileMap *map=[[SAOStartupFileMap alloc]initWithResult:result bundleDirectory:bundle cacheDirectory:cache owner:owner ledger:ledger ownerIsCurrent:^BOOL{return current;} pins:pins];require(map!=nil);
 NSData *before=[NSData dataWithContentsOfURL:ledgerFile];
 require([[map pathForOriginalName:name]isEqual:file.path]);require([[map pathForOriginalName:[@"en/" stringByAppendingString:name]]isEqual:file.path]);
 for(NSString *bad in @[@"../ui/name_entry/name.plist",@"ui//name_entry/name.plist",@"name.plist",@"en/en/ui/name_entry/name.plist",file.path,@"data/user.bin",@"project.manifest"])
  require([map pathForOriginalName:bad]==nil);
 current=NO;require([map pathForOriginalName:name]==nil);current=YES;
 require([[@"xyz" dataUsingEncoding:NSUTF8StringEncoding]writeToURL:file atomically:YES]);require([map pathForOriginalName:name]==nil);
 require([[@"abc" dataUsingEncoding:NSUTF8StringEncoding]writeToURL:file atomically:YES]);require([map pathForOriginalName:name]!=nil);
 NSMutableDictionary *wrong=[result mutableCopy];wrong[@"resolved_paths"]=@{name:[root URLByAppendingPathComponent:@"save.bin"].path};
 require(![[SAOStartupFileMap alloc]initWithResult:wrong bundleDirectory:bundle cacheDirectory:cache owner:owner ledger:ledger ownerIsCurrent:^BOOL{return YES;} pins:pins]);
 wrong=[result mutableCopy];wrong[@"resolved_paths"]=@{name:file.path,@"data/user.bin":file.path};
 require(![[SAOStartupFileMap alloc]initWithResult:wrong bundleDirectory:bundle cacheDirectory:cache owner:owner ledger:ledger ownerIsCurrent:^BOOL{return YES;} pins:pins]);
 require(![[SAOStartupFileMap alloc]initWithResult:result bundleDirectory:bundle cacheDirectory:cache owner:@"22222222-2222-4222-8222-222222222222" ledger:ledger ownerIsCurrent:^BOOL{return YES;} pins:pins]);
 require([[NSData dataWithContentsOfURL:ledgerFile]isEqual:before]); // No startup-complete or native save write.
 [NSFileManager.defaultManager removeItemAtURL:file error:nil];require([map pathForOriginalName:name]==nil);
 require([root.path hasPrefix:NSTemporaryDirectory()]&&[root.lastPathComponent hasPrefix:@"saomd-file-map-"]);[NSFileManager.defaultManager removeItemAtURL:root error:nil];
 printf("PASS: %u pinned original startup filename resolution and owner/hash isolation assertions.\n",checks);
}return 0;}
