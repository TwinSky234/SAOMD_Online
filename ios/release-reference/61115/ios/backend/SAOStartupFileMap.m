#import "SAOStartupFileMap.h"
#import <CommonCrypto/CommonDigest.h>
#import "SAOStartupResourcePins.inc"
@interface SAOStartupFileMap ()
- (instancetype)initWithResult:(NSDictionary *)result bundleDirectory:(NSURL *)bundle cacheDirectory:(NSURL *)cache
    owner:(NSString *)owner ledger:(SAOStartupLedger *)ledger ownerIsCurrent:(BOOL(^)(void))current pins:(NSArray *)pins;
@end
@implementation SAOStartupFileMap {
 NSDictionary *_paths,*_pins;NSString *_owner,*_enrollment;SAOStartupLedger *_ledger;BOOL(^_current)(void);
}
- (instancetype)initWithResult:(NSDictionary *)result bundleDirectory:(NSURL *)bundle cacheDirectory:(NSURL *)cache
    owner:(NSString *)owner ledger:(SAOStartupLedger *)ledger ownerIsCurrent:(BOOL(^)(void))current {
 return [self initWithResult:result bundleDirectory:bundle cacheDirectory:cache owner:owner ledger:ledger ownerIsCurrent:current pins:startupResourcePins()];
}
- (instancetype)initWithResult:(NSDictionary *)result bundleDirectory:(NSURL *)bundle cacheDirectory:(NSURL *)cache
    owner:(NSString *)owner ledger:(SAOStartupLedger *)ledger ownerIsCurrent:(BOOL(^)(void))current pins:(NSArray *)pins {
 if((self=[super init])){
  NSDictionary *state=[ledger snapshotForOwner:owner];
  if(![state[@"phase"] isEqual:@"ACCOUNT_BOUND"]||!current||!current()||!bundle.isFileURL||!cache.isFileURL||
    ![result isKindOfClass:NSDictionary.class]||![result[@"scope"] isEqual:@"exact-original-startup-ui-subset"]||
    ![result[@"resources_ready"] isEqual:@YES]||![result[@"complete_native_release"] isEqual:@NO]||
    ![result[@"resolved_paths"] isKindOfClass:NSDictionary.class]||![pins isKindOfClass:NSArray.class]||!pins.count||pins.count>64)return nil;
  NSMutableDictionary *paths=[NSMutableDictionary dictionary],*byName=[NSMutableDictionary dictionary];
  for(NSDictionary *pin in pins){
   NSString *name=pin[@"path"],*sha=pin[@"sha256"],*path=result[@"resolved_paths"][name];
   if(![name isKindOfClass:NSString.class]||![sha isKindOfClass:NSString.class]||![path isKindOfClass:NSString.class]||byName[name]||
     ![name isEqual:name.stringByStandardizingPath]||[name.pathComponents containsObject:@".."]||[name hasPrefix:@"/"])return nil;
   NSString *bundled=[[bundle URLByAppendingPathComponent:name] URLByStandardizingPath].path;
   NSString *cached=[[[cache URLByAppendingPathComponent:@"original-ui-v1"] URLByAppendingPathComponent:name] URLByStandardizingPath].path;
   // The producer already verified these files. Pin the exact allowed location
   // as well, and verify again at lookup; callers cannot map a game save here.
   if(![path isEqual:bundled]&&![path isEqual:cached])return nil;
   paths[name]=[path copy];byName[name]=[pin copy];
  }
  if(paths.count!=[result[@"resolved_paths"] count])return nil;
  _paths=[paths copy];_pins=[byName copy];_owner=[owner copy];_enrollment=[state[@"enrollment"] copy];_ledger=ledger;_current=[current copy];
 }return self;
}
- (NSString *)pathForOriginalName:(NSString *)name {
 if(![name isKindOfClass:NSString.class]||!_current())return nil;
 NSDictionary *state=[_ledger snapshotForOwner:_owner];
 if(![state[@"enrollment"] isEqual:_enrollment]||![@[@"ACCOUNT_BOUND",@"COMPLETE"] containsObject:state[@"phase"]])return nil;
 // Exact logical spelling only. No basename fallback, normalization of traversal
 // or remapping absolute filenames. The original English search root may prefix en/.
 NSString *key=[name hasPrefix:@"en/"]?[name substringFromIndex:3]:name;
 NSDictionary *pin=_pins[key];NSString *path=_paths[key];if(!pin||!path)return nil;
 NSDictionary *attrs=[NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];
 if(![attrs[NSFileType] isEqual:NSFileTypeRegular]||[attrs fileSize]!=[pin[@"bytes"] unsignedLongLongValue])return nil;
 NSData *data=[NSData dataWithContentsOfFile:path options:0 error:nil];if(!data)return nil;
 unsigned char digest[CC_SHA256_DIGEST_LENGTH];CC_SHA256(data.bytes,(CC_LONG)data.length,digest);NSMutableString *sha=[NSMutableString string];
 for(unsigned i=0;i<sizeof(digest);++i)[sha appendFormat:@"%02x",digest[i]];
 return [sha isEqual:pin[@"sha256"]]&&_current()?[path copy]:nil;
}
@end
