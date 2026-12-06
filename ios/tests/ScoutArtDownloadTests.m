#import "../backend/SAOScoutArt.h"
#include <assert.h>
#include <stdio.h>
static NSDictionary *prepare(SAOScoutArtStore *store,NSArray *keys,BOOL(^current)(void),BOOL success){
 __block BOOL done=NO;__block NSDictionary *paths;
 [store prepareKeys:keys current:current completion:^(NSDictionary *p,NSError *error){assert(!done);done=YES;assert((error==nil)==success);paths=p;}];
 NSDate *end=[NSDate dateWithTimeIntervalSinceNow:2];
 while(!done&&end.timeIntervalSinceNow>0)[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.005]];
 assert(done);return paths;
}
static NSArray *progressFor(SAOScoutArtStore *store,NSArray *keys,BOOL(^current)(void)){
 NSMutableArray *events=[NSMutableArray array];__block BOOL done=NO;
 [store prepareKeys:keys current:current progress:^(NSDictionary *event){[events addObject:event];}
  completion:^(NSDictionary *p,NSError *error){assert(p.count==keys.count&&!error);done=YES;}];
 NSDate *end=[NSDate dateWithTimeIntervalSinceNow:2];
 while(!done&&end.timeIntervalSinceNow>0)[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.005]];
 assert(done);return events;
}
int main(){@autoreleasepool{
 NSData *bytes=[@"abc"dataUsingEncoding:NSUTF8StringEncoding];
 NSDictionary *manifest=@{@"schema":@1,@"version":@"ios-scout-art-1",@"files":@{@"test.png":@{@"bytes":@3,@"sha256":@"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"}}};
 NSData *json=[NSJSONSerialization dataWithJSONObject:manifest options:0 error:nil];
 NSFileManager *fm=NSFileManager.defaultManager;NSURL *base=[NSURL fileURLWithPath:[NSTemporaryDirectory()stringByAppendingPathComponent:NSUUID.UUID.UUIDString]isDirectory:YES].URLByResolvingSymlinksInPath;
 NSURL *root=[base URLByAppendingPathComponent:@"cache"isDirectory:YES];
 __block unsigned sends=0;__block BOOL owner=YES;__block int mode=0;
 SAOScoutArtStore *store=[[SAOScoutArtStore alloc]initWithManifest:json root:root sender:^(NSURL *url,NSUInteger limit,void(^done)(NSInteger,NSData *,NSError *)){
  ++sends;assert(limit==3);assert([url.host isEqual:@"dwttylsjxqgpukszxayf.supabase.co"]);
  assert([[NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO].queryItems.firstObject.value isEqual:@"banner-preview/test.png"]);
  if(mode==2)owner=NO;done(200,mode==1?[@"bad"dataUsingEncoding:NSUTF8StringEncoding]:bytes,nil);
 }];assert(store);
 BOOL(^current)(void)=^BOOL{return owner;};
 assert(![store pathForKey:@"test.png"]);prepare(store,@[@"../save.png"],current,NO);assert(sends==0);
 prepare(store,@[@"unknown.png"],current,NO);assert(sends==0);
 mode=1;prepare(store,@[@"test.png"],current,NO);assert(![fm fileExistsAtPath:root.path]);
 mode=2;owner=YES;prepare(store,@[@"test.png"],current,NO);assert(![fm fileExistsAtPath:root.path]);
 mode=0;owner=YES;NSDictionary *paths=prepare(store,@[@"test.png"],current,YES);assert(paths.count==1);assert(sends==3);
 assert([[NSData dataWithContentsOfURL:[root URLByAppendingPathComponent:@"test.png"]]isEqual:bytes]);
 prepare(store,@[@"test.png"],current,YES);assert(sends==3);
 assert(progressFor(store,@[@"test.png"],current).count==0&&sends==3);
 NSURL *file=[root URLByAppendingPathComponent:@"test.png"],*outside=[base URLByAppendingPathComponent:@"outside.png"];
 assert([bytes writeToURL:outside atomically:YES]);assert([fm removeItemAtURL:file error:nil]);
 assert([fm createSymbolicLinkAtPath:file.path withDestinationPath:outside.path error:nil]);
 assert(![store pathForKey:@"test.png"]);prepare(store,@[@"test.png"],current,NO);
 assert([[NSData dataWithContentsOfURL:outside]isEqual:bytes]);
 NSMutableDictionary *manyFiles=[NSMutableDictionary dictionary];NSMutableArray *manyKeys=[NSMutableArray array];
 manyFiles[@"110085_medal_top.png"]=manifest[@"files"][@"test.png"];
 for(unsigned i=0;i<17;++i){NSString *key=[NSString stringWithFormat:@"%u.png",i];manyFiles[key]=manifest[@"files"][@"test.png"];[manyKeys addObject:key];}
 NSData *manyManifest=[NSJSONSerialization dataWithJSONObject:@{@"schema":@1,@"version":@"ios-scout-art-1",@"files":manyFiles}options:0 error:nil];
 __block unsigned manySends=0;
 SAOScoutArtStore *many=[[SAOScoutArtStore alloc]initWithManifest:manyManifest root:[base URLByAppendingPathComponent:@"many"] sender:^(NSURL *url,NSUInteger limit,void(^done)(NSInteger,NSData *,NSError *)){
  if([url.path hasSuffix:@"/art"]){
   assert([url.path hasSuffix:@"/saomd-medal-scout/art"]);
   NSURLQueryItem *item=[NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO].queryItems.firstObject;
   assert([item.name isEqual:@"name"]&&[item.value isEqual:@"110085_medal_top.png"]);
  }
  ++manySends;assert(limit==3);done(200,bytes,nil);
 }];assert(many);assert(prepare(many,manyKeys,current,YES).count==17&&manySends==17);
 assert(prepare(many,manyKeys,current,YES).count==17&&manySends==17);
 NSMutableArray *oversized=[NSMutableArray array];for(unsigned i=0;i<133;++i)[oversized addObject:@"0.png"];
 prepare(many,oversized,current,NO);assert(manySends==17);
 NSArray *progress=progressFor(many,@[@"0.png",@"110085_medal_top.png"],current);
 assert(manySends==18&&progress.count==2);
 assert(([progress[0]isEqual:@{@"downloaded_files":@0,@"total_download_files":@1,@"downloaded_bytes":@0,@"total_download_bytes":@3}]));
 assert(([progress[1]isEqual:@{@"downloaded_files":@1,@"total_download_files":@1,@"downloaded_bytes":@3,@"total_download_bytes":@3}]));
 // A fresh store models a process restart with no in-memory verification.
 SAOScoutArtStore *reopened=[[SAOScoutArtStore alloc]initWithManifest:manyManifest
  root:[base URLByAppendingPathComponent:@"many"] sender:^(NSURL *url,NSUInteger limit,void(^done)(NSInteger,NSData *,NSError *)){
   assert(NO && "Cached Medal Scout poster must survive a restart");
  }];
 assert(reopened&&progressFor(reopened,@[@"110085_medal_top.png"],current).count==0);
 assert([[NSData dataWithContentsOfFile:[reopened pathForKey:@"110085_medal_top.png"]]isEqual:bytes]);
 // A poster absent from the app's static manifest arrives through its archive pin.
 NSString *firstSHA=manifest[@"files"][@"test.png"][@"sha256"];
 NSString *secondSHA=@"3608bca1e44ea6c4d268eb6db02260269892c0b42b86bbf1e77a6fa16c3c9282";
 NSURL *liveRoot=[base URLByAppendingPathComponent:@"live" isDirectory:YES];
 __block unsigned liveSends=0;
 SAOScoutArtStore *(^liveStore)(NSString *)=^SAOScoutArtStore *(NSString *pin){
  NSDictionary *pins=@{
   @"new_poster.png":@{@"bytes":@3,@"sha256":pin,@"source":@"archive",@"path":@"003/new_poster.png"},
   @"missing.png":@{@"bytes":@3,@"sha256":firstSHA,@"source":@"asset"}
  };
  NSData *data=[NSJSONSerialization dataWithJSONObject:@{@"schema":@1,@"version":@"ios-scout-art-live-1",@"files":pins}
   options:0 error:nil];
  return [[SAOScoutArtStore alloc]initWithManifest:data root:liveRoot sender:^(NSURL *url,NSUInteger limit,void(^done)(NSInteger,NSData *,NSError *)){
   ++liveSends;assert(limit==3);
   if([url.path hasSuffix:@"/asset"]){done(404,nil,nil);return;}
   assert([url.path hasSuffix:@"/archive"]);
   NSArray *items=[NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO].queryItems;
   assert([items[0]value]&&[[items[0]value]isEqual:@"003/new_poster.png"]&&[[items[1]value]isEqual:pin]);
   done(200,[pin isEqual:firstSHA]?bytes:[@"xyz"dataUsingEncoding:NSUTF8StringEncoding],nil);
  }];
 };
 NSDictionary *live=prepare(liveStore(firstSHA),@[@"missing.png",@"new_poster.png"],current,NO);
 assert(live.count==1&&liveSends==2);
 NSString *prior=live[@"new_poster.png"];
 assert([prepare(liveStore(firstSHA),@[@"new_poster.png"],current,YES)[@"new_poster.png"]isEqual:prior]&&liveSends==2);
 NSString *changed=prepare(liveStore(secondSHA),@[@"new_poster.png"],current,YES)[@"new_poster.png"];
 assert(changed&&![changed isEqual:prior]&&liveSends==3);
 assert([[NSData dataWithContentsOfFile:prior]isEqual:bytes]);
 assert([fm removeItemAtURL:base error:nil]);
 puts("PASS: selective artwork download verifies pins, reuses cache, rejects stale owners/traversal/symlinks and writes no save data.");
}return 0;}
