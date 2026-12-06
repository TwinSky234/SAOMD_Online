#import "SAOExternalAssets.h"
#import <CommonCrypto/CommonDigest.h>
static NSString *hex(const unsigned char *bytes){NSMutableString *s=[NSMutableString string];for(unsigned i=0;i<32;++i)[s appendFormat:@"%02x",bytes[i]];return s;}
static NSString *digest(NSData *data){unsigned char h[32];CC_SHA256(data.bytes,(CC_LONG)data.length,h);return hex(h);}
static BOOL safe(NSString *p){return [p isKindOfClass:NSString.class]&&p.length&&p.length<=1024&&![p hasPrefix:@"/"]&&[p isEqual:p.stringByStandardizingPath]&&
 ![p.pathComponents containsObject:@".."]&&[p rangeOfString:@"\\"].location==NSNotFound&&[p rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location==NSNotFound;}
@implementation SAOExternalAssets {NSDictionary *_files;NSSet *_dirs;NSMutableDictionary *_verified;NSURL *_root,*_bundle;NSLock *_lock;unsigned _hits,_misses,_bad;}
- (instancetype)initWithManifest:(NSData *)data expectedSHA:(NSString *)sha bundleRoot:(NSURL *)bundle supportRoot:(NSURL *)support{
 return [self initWithManifest:data expectedSHA:sha bundleRoot:bundle supportRoot:support installedStartupRows:nil];
}
- (instancetype)initWithManifest:(NSData *)data expectedSHA:(NSString *)sha bundleRoot:(NSURL *)bundle
                     supportRoot:(NSURL *)support installedStartupRows:(NSIndexSet *)startupRows{
 if((self=[super init])){
  if(!data||data.length>16*1024*1024||![digest(data)isEqual:sha]||!bundle.isFileURL||!support.isFileURL)return nil;
  NSDictionary *m=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
  if(![m isKindOfClass:NSDictionary.class]||![m[@"schema"]isEqual:@1]||![m[@"scope"]isEqual:@"original-ios-v8-static-resources"]||![m[@"version"]isEqual:@"ios-v8-en-1"]||![m[@"files"]isKindOfClass:NSArray.class]||![m[@"files"]count]||[m[@"files"]count]>60000)return nil;
  _root=[[support URLByAppendingPathComponent:@"SAOMDResources/ios-v8-en-1" isDirectory:YES]URLByResolvingSymlinksInPath];_bundle=bundle.URLByResolvingSymlinksInPath;
  NSString *expected=[[[support URLByResolvingSymlinksInPath]URLByAppendingPathComponent:@"SAOMDResources/ios-v8-en-1"]URLByStandardizingPath].path;
  if(![_root.path isEqual:expected])return nil;
  NSData *ready=[NSData dataWithContentsOfURL:[_root URLByAppendingPathComponent:@"complete.json"]];
  NSDictionary *receipt=ready?[NSJSONSerialization JSONObjectWithData:ready options:0 error:nil]:nil;
  if(startupRows){
   if(!startupRows.count||startupRows.lastIndex>=[m[@"files"]count])return nil;
  }else if(![receipt isKindOfClass:NSDictionary.class]||![receipt[@"manifest_sha256"]isEqual:sha]||
     ![receipt[@"files"]isEqual:@([m[@"files"]count])]||![receipt[@"bytes"]isEqual:m[@"total_bytes"]])return nil;
  NSMutableDictionary *files=[NSMutableDictionary dictionary];NSMutableSet *dirs=[NSMutableSet set];unsigned long long total=0;NSUInteger row=0;
  for(NSDictionary *r in m[@"files"]){NSString *name=r[@"path"],*h=r[@"sha256"];id n=r[@"bytes"];
   if(!safe(name)||![name hasPrefix:@"en/"]||files[name]||![h isKindOfClass:NSString.class]||[h rangeOfString:@"^[a-f0-9]{64}$" options:NSRegularExpressionSearch].location==NSNotFound||
    ![n isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)n)==CFBooleanGetTypeID()||[n longLongValue]<0||[n doubleValue]!=[n longLongValue]||[n unsignedLongLongValue]>512*1024*1024)return nil;
   total+=[n unsignedLongLongValue];NSUInteger index=row++;
   if(startupRows&&![startupRows containsIndex:index])continue;
   files[name]=r;NSString *parent=name.stringByDeletingLastPathComponent;
   while(parent.length&&![parent isEqual:@"."]){[dirs addObject:parent];parent=parent.stringByDeletingLastPathComponent;}
  }
  if(total!=[m[@"total_bytes"]unsignedLongLongValue])return nil;
  _files=[files copy];_dirs=[dirs copy];_verified=[NSMutableDictionary dictionary];_lock=[NSLock new];
 }return self;
}
- (NSString *)pathForName:(NSString *)name{
 if(![name isKindOfClass:NSString.class])return nil;NSString *logical=name;
 NSString *prefix=[_bundle.path stringByAppendingString:@"/"];
 if([logical hasPrefix:prefix])logical=[logical substringFromIndex:prefix.length];
 else if([logical hasPrefix:[_root.path stringByAppendingString:@"/"]])logical=[logical substringFromIndex:_root.path.length+1];
 else if([logical hasPrefix:@"/"])return nil;
 if([logical hasSuffix:@"/"])logical=[logical substringToIndex:logical.length-1];
 if(!safe(logical))return nil;
 if(![logical isEqual:@"en"]&&![logical hasPrefix:@"en/"])logical=[@"en/"stringByAppendingString:logical];
 NSDictionary *pin=_files[logical];BOOL directory=[_dirs containsObject:logical];if(!pin&&!directory)return nil;
 NSURL *file=[_root URLByAppendingPathComponent:logical];if(![file.URLByResolvingSymlinksInPath.path isEqual:file.URLByStandardizingPath.path])return nil;
 [_lock lock];@try{
  NSDictionary *attrs=[NSFileManager.defaultManager attributesOfItemAtPath:file.path error:nil];
  if(directory){if(![attrs[NSFileType]isEqual:NSFileTypeDirectory]){++_misses;return nil;}++_hits;return file.path;}
  if(![attrs[NSFileType]isEqual:NSFileTypeRegular]||[attrs fileSize]!=[pin[@"bytes"]unsignedLongLongValue]){++_misses;return nil;}
  NSArray *stamp=@[attrs[NSFileSize],attrs[NSFileModificationDate]];
  if(![_verified[logical]isEqual:stamp]){
   NSInputStream *in=[NSInputStream inputStreamWithURL:file];[in open];CC_SHA256_CTX ctx;CC_SHA256_Init(&ctx);uint8_t buffer[65536];NSInteger n;unsigned long long size=0;
   while((n=[in read:buffer maxLength:sizeof(buffer)])>0){CC_SHA256_Update(&ctx,buffer,(CC_LONG)n);size+=n;}[in close];unsigned char h[32];CC_SHA256_Final(h,&ctx);
   if(n<0||size!=[pin[@"bytes"]unsignedLongLongValue]||![hex(h)isEqual:pin[@"sha256"]]){++_bad;return nil;}_verified[logical]=stamp;
  }
  ++_hits;return file.path;
 }@finally{[_lock unlock];}
}
- (NSDictionary *)status{[_lock lock];NSDictionary *r=@{@"ready":@YES,@"files":@(_files.count),@"verified_on_use":@(_verified.count),@"hits":@(_hits),@"missing":@(_misses),@"bad_hash":@(_bad),@"account_files_accessed":@NO};[_lock unlock];return r;}
- (BOOL)verifyAllFiles{for(NSString *name in _files)@autoreleasepool{if(![self pathForName:name])return NO;}return YES;}
- (BOOL)verifyScoutFiles{
 NSArray *required=@[@"en/ui/lottery/",@"en/ss/others/character_lottery_s/",@"en/ss/others/equipment_lottery_s/",@"en/ss/others/common/lottery_result_particle_s/"];
 NSMutableSet *seen=[NSMutableSet set];
 for(NSString *name in _files)@autoreleasepool{
  BOOL selected=[name hasPrefix:@"en/fonts/"]||[name isEqual:@"en/sound/sao5_10_gacha_01.ogg"];
  for(NSString *prefix in required)if([name hasPrefix:prefix]){selected=YES;[seen addObject:prefix];break;}
  if(selected&&![self pathForName:name])return NO;
 }
 return seen.count==required.count;
}
@end
