#import "SAOScoutArt.h"
#import <CommonCrypto/CommonDigest.h>
static NSDictionary *originalAliases,*townAliases;
static BOOL validOriginalAlias(NSString *name){
 return [name isKindOfClass:NSString.class]&&name.length<=512&&
  [name hasPrefix:@"images/lottery/"]&&[name hasSuffix:@".png"]&&
  [name rangeOfString:@"^images/lottery/[A-Za-z0-9_./-]+\\.png$" options:NSRegularExpressionSearch].location!=NSNotFound&&
  [name isEqual:name.stringByStandardizingPath]&&![name.pathComponents containsObject:@".."];
}
BOOL SAOScoutArtSetAliases(NSDictionary<NSString *,NSString *> *aliases){
 if(![aliases isKindOfClass:NSDictionary.class]||aliases.count>128)return NO;
 for(id name in aliases){id key=aliases[name];if(!validOriginalAlias(name)||![key isKindOfClass:NSString.class]||
  [key rangeOfString:@"^[A-Za-z0-9_.-]+\\.(png|jpg)$" options:NSRegularExpressionSearch].location==NSNotFound)return NO;}
 @synchronized(NSBundle.class){originalAliases=[aliases copy];}return YES;
}
NSString *SAOScoutArtOriginalPath(NSString *logicalName){
 if([logicalName hasPrefix:@"en/"])logicalName=[logicalName substringFromIndex:3];
 if(!validOriginalAlias(logicalName))return nil;
 NSString *key;@synchronized(NSBundle.class){key=originalAliases[logicalName]?:townAliases[logicalName];}
 return key?SAOScoutArtPath(key):nil;
}
BOOL SAOScoutArtSetTownAliases(NSDictionary<NSString *,NSString *> *aliases){
 if(![aliases isKindOfClass:NSDictionary.class]||aliases.count>128)return NO;
 for(id name in aliases){id key=aliases[name];if(!validOriginalAlias(name)||![key isKindOfClass:NSString.class]||
  [key rangeOfString:@"^[A-Za-z0-9_.-]+\\.(png|jpg)$" options:NSRegularExpressionSearch].location==NSNotFound)return NO;}
 @synchronized(NSBundle.class){townAliases=[aliases copy];}return YES;
}
NSURL *SAOScoutArtCacheRoot(NSURL *support){
 if(!support.isFileURL)return nil;
 NSURL *canonical=support.URLByResolvingSymlinksInPath;
 NSURL *expected=[[canonical URLByAppendingPathComponent:@"SAOMDResources/ios-scout-art-1" isDirectory:YES]URLByStandardizingPath];
 NSURL *resolved=expected.URLByResolvingSymlinksInPath;
 // /var may legitimately resolve to /private/var. A redirected cache below
 // Application Support is still rejected, as are redirected individual files.
 return [expected.path isEqual:resolved.path]?resolved:nil;
}
static NSString *cachedScoutArtPath(NSString *key){
 if(![key isKindOfClass:NSString.class]||[key rangeOfString:@"^[A-Za-z0-9_.-]+\\.(png|jpg)$" options:NSRegularExpressionSearch].location==NSNotFound)return nil;
 if([key isEqual:@"10011_weapon_top_s.png"])
  return [NSBundle.mainBundle pathForResource:@"10011_weapon_top_s" ofType:@"png"];
 static NSDictionary *manifest;static NSMutableDictionary *verified;static NSURL *root;static dispatch_once_t once;
 dispatch_once(&once,^{
  NSData *data=[NSData dataWithContentsOfURL:[NSBundle.mainBundle.bundleURL URLByAppendingPathComponent:@"SAOMDScoutArt.json"]];
  id m=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;
  if(![m isKindOfClass:NSDictionary.class]||![m[@"schema"]isEqual:@1]||![m[@"version"]isEqual:@"ios-scout-art-1"]||![m[@"files"]isKindOfClass:NSDictionary.class]||[m[@"files"]count]>2048)return;
  manifest=m[@"files"];verified=[NSMutableDictionary dictionary];
  root=SAOScoutArtCacheRoot([NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject);
 });
 @synchronized(verified){
  NSDictionary *row=manifest[key];if(![row isKindOfClass:NSDictionary.class])return nil;
  NSURL *url=[root URLByAppendingPathComponent:key];if(![url.path isEqual:url.URLByResolvingSymlinksInPath.path])return nil;
  NSDictionary *a=[NSFileManager.defaultManager attributesOfItemAtPath:url.path error:nil];
  if(![a[NSFileType]isEqual:NSFileTypeRegular]||![a[NSFileSize]isEqual:row[@"bytes"]]||[a fileSize]>4*1024*1024)return nil;
  NSArray *stamp=@[a[NSFileSize],a[NSFileModificationDate]];
  if(![verified[key]isEqual:stamp]){
   NSData *data=[NSData dataWithContentsOfURL:url];if(data.length!=[row[@"bytes"]unsignedLongLongValue])return nil;
   unsigned char digest[32];CC_SHA256(data.bytes,(CC_LONG)data.length,digest);NSMutableString *hash=[NSMutableString string];for(unsigned i=0;i<32;++i)[hash appendFormat:@"%02x",digest[i]];
   if(![hash isEqual:row[@"sha256"]])return nil;verified[key]=stamp;
  }
  return url.path;
 }
}
NSString *SAOScoutArtPath(NSString *key){
 NSString *cached=cachedScoutArtPath(key);
 if(cached||![key isKindOfClass:NSString.class]||
   [key rangeOfString:@"^11008[5-7]_medal_top[.]png$" options:NSRegularExpressionSearch].location==NSNotFound)return cached;
 return [NSBundle.mainBundle pathForResource:key.stringByDeletingPathExtension ofType:@"png" inDirectory:@"SAOMDMedal"];
}
