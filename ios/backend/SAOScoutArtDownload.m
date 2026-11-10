#import "SAOScoutArt.h"
#import <CommonCrypto/CommonDigest.h>
static BOOL keyOK(id key){return [key isKindOfClass:NSString.class]&&[key rangeOfString:@"^[A-Za-z0-9_.-]+\\.(png|jpg)$" options:NSRegularExpressionSearch].location!=NSNotFound;}
static NSString *hash(NSData *data){unsigned char h[32];CC_SHA256(data.bytes,(CC_LONG)data.length,h);NSMutableString *s=[NSMutableString string];for(unsigned i=0;i<32;++i)[s appendFormat:@"%02x",h[i]];return s;}
static NSError *unavailable(void){return [NSError errorWithDomain:@"org.saomd.scout-art" code:1 userInfo:@{NSLocalizedDescriptionKey:@"Scout artwork is unavailable"}];}
// Public static images only. No redirects, cookies, credentials or shared cache.
@interface SAOScoutArtDownload : NSObject<NSURLSessionDownloadDelegate>
@property NSURLSession *session;
@property NSUInteger limit;
@property NSData *data;
@property(copy) void (^complete)(NSInteger,NSData *,NSError *);
- (void)send:(NSURL *)url limit:(NSUInteger)limit complete:(void (^)(NSInteger,NSData *,NSError *))complete;
@end
@implementation SAOScoutArtDownload
- (void)send:(NSURL *)url limit:(NSUInteger)limit complete:(void (^)(NSInteger,NSData *,NSError *))complete{
 _limit=limit;_complete=[complete copy];NSURLSessionConfiguration *c=NSURLSessionConfiguration.ephemeralSessionConfiguration;
 c.HTTPCookieStorage=nil;c.HTTPShouldSetCookies=NO;c.URLCredentialStorage=nil;c.URLCache=nil;c.timeoutIntervalForRequest=15;c.timeoutIntervalForResource=30;
 NSOperationQueue *q=[NSOperationQueue new];q.maxConcurrentOperationCount=1;_session=[NSURLSession sessionWithConfiguration:c delegate:self delegateQueue:q];[[_session downloadTaskWithURL:url]resume];
}
- (void)URLSession:(NSURLSession *)s task:(NSURLSessionTask *)t willPerformHTTPRedirection:(NSHTTPURLResponse *)r newRequest:(NSURLRequest *)request completionHandler:(void (^)(NSURLRequest *))complete{complete(nil);}
- (void)URLSession:(NSURLSession *)s downloadTask:(NSURLSessionDownloadTask *)t didWriteData:(int64_t)n totalBytesWritten:(int64_t)total totalBytesExpectedToWrite:(int64_t)expected{
 if(total<0||(uint64_t)total>_limit||(expected>0&&(uint64_t)expected>_limit))[t cancel];
}
- (void)URLSession:(NSURLSession *)s downloadTask:(NSURLSessionDownloadTask *)t didFinishDownloadingToURL:(NSURL *)url{
 NSDictionary *a=[NSFileManager.defaultManager attributesOfItemAtPath:url.path error:nil];if(a&&[a fileSize]<=_limit)_data=[NSData dataWithContentsOfURL:url];
}
- (void)URLSession:(NSURLSession *)s task:(NSURLSessionTask *)t didCompleteWithError:(NSError *)error{
 void(^done)(NSInteger,NSData *,NSError *)=_complete;_complete=nil;NSInteger status=[t.response isKindOfClass:NSHTTPURLResponse.class]?[(NSHTTPURLResponse *)t.response statusCode]:0;
 if(done)done(status,_data,error);_data=nil;[s finishTasksAndInvalidate];_session=nil;
}
@end

@implementation SAOScoutArtStore {NSDictionary *_files;NSMutableDictionary *_verified;NSURL *_root;SAOScoutArtSend _send;}
- (instancetype)initWithManifest:(NSData *)data root:(NSURL *)root sender:(SAOScoutArtSend)sender{
 if((self=[super init])){
  if(!data||data.length>2*1024*1024||!root.isFileURL||![root.path isEqual:root.URLByResolvingSymlinksInPath.path])return nil;
  id m=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
  if(![m isKindOfClass:NSDictionary.class]||![m[@"schema"]isEqual:@1]||![m[@"version"]isEqual:@"ios-scout-art-1"]||![m[@"files"]isKindOfClass:NSDictionary.class]||[m[@"files"]count]>2048)return nil;
  for(id key in m[@"files"]){id row=m[@"files"][key];if(!keyOK(key)||![row isKindOfClass:NSDictionary.class])return nil;id n=row[@"bytes"],sha=row[@"sha256"];
   if(![n isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)n)==CFBooleanGetTypeID()||[n longLongValue]<1||[n longLongValue]>4*1024*1024||[n doubleValue]!=[n longLongValue]||
      ![sha isKindOfClass:NSString.class]||[sha rangeOfString:@"^[a-f0-9]{64}$" options:NSRegularExpressionSearch].location==NSNotFound)return nil;
  }
  _files=[m[@"files"]copy];_verified=[NSMutableDictionary dictionary];_root=root;
  if(sender)_send=[sender copy];
  else _send=^(NSURL *url,NSUInteger limit,void(^done)(NSInteger,NSData *,NSError *)){[[SAOScoutArtDownload new]send:url limit:limit complete:done];};
 }return self;
}
- (NSString *)pathForKey:(NSString *)key{@synchronized(self){
 if(!keyOK(key))return nil;NSDictionary *row=_files[key];if(!row)return nil;
 NSURL *file=[_root URLByAppendingPathComponent:key];if(![file.path isEqual:file.URLByResolvingSymlinksInPath.path])return nil;
 NSDictionary *a=[NSFileManager.defaultManager attributesOfItemAtPath:file.path error:nil];if(![a[NSFileType]isEqual:NSFileTypeRegular]||![a[NSFileSize]isEqual:row[@"bytes"]])return nil;
 NSArray *stamp=@[a[NSFileSize],a[NSFileModificationDate]];
 if(![_verified[key]isEqual:stamp]){NSData *data=[NSData dataWithContentsOfURL:file];if(data.length!=[row[@"bytes"]unsignedLongLongValue]||![hash(data)isEqual:row[@"sha256"]])return nil;_verified[key]=stamp;}
 return file.path;
}}
- (void)prepareKeys:(NSArray *)keys current:(BOOL(^)(void))current completion:(void (^)(NSDictionary *,NSError *))completion{
 [self prepareKeys:keys current:current progress:nil completion:completion];
}
- (void)prepareKeys:(NSArray *)keys current:(BOOL(^)(void))current progress:(SAOResourceProgress)progress completion:(void (^)(NSDictionary *,NSError *))completion{
 if(!completion)return;
 // Allow the active Scout catalog, one weapon rotation, and three medal posters.
 if(!NSThread.isMainThread||!current||![keys isKindOfClass:NSArray.class]||keys.count>132){completion(nil,unavailable());return;}
 keys=[keys copy];NSMutableSet *seen=[NSMutableSet set];for(id key in keys){if(!keyOK(key)||!_files[key]||[seen containsObject:key]){completion(nil,unavailable());return;}[seen addObject:key];}
 NSMutableDictionary *paths=[NSMutableDictionary dictionary];NSMutableArray *missing=[NSMutableArray array];
 NSUInteger total=0;
 for(NSString *key in keys){
  NSString *cached=[self pathForKey:key];
  if(cached)paths[key]=cached;
  else{[missing addObject:key];total+=[_files[key][@"bytes"] unsignedIntegerValue];}
 }
 __block NSUInteger received=0;
 void(^report)(NSUInteger)=^(NSUInteger done){
  if(progress&&missing.count)progress(@{@"downloaded_files":@(done),@"total_download_files":@(missing.count),
    @"downloaded_bytes":@(received),@"total_download_bytes":@(total)});
 };
 __block void(^step)(NSUInteger);
 void(^finish)(NSDictionary *,NSError *)=^(NSDictionary *result,NSError *error){step=nil;completion(result,error);};
 step=^(NSUInteger index){
  if(!current()){finish(nil,unavailable());return;}
  report(index);
  if(index==missing.count){finish([paths copy],nil);return;}
  NSString *key=missing[index];
  NSDictionary *pin=self->_files[key];BOOL medal=[key rangeOfString:@"^11008[5-7]_medal_top[.]png$" options:NSRegularExpressionSearch].location!=NSNotFound;
  NSURLComponents *url=[NSURLComponents componentsWithString:medal?
   @"https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-medal-scout/art":
   @"https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-content/asset"];
  url.queryItems=@[[NSURLQueryItem queryItemWithName:medal?@"name":@"path" value:medal?key:[@"banner-preview/"stringByAppendingString:key]]];
  self->_send(url.URL,[pin[@"bytes"]unsignedIntegerValue],^(NSInteger status,NSData *data,NSError *error){
   dispatch_async(dispatch_get_main_queue(),^{
    if(!current()||error||status!=200||![data isKindOfClass:NSData.class]||data.length!=[pin[@"bytes"]unsignedIntegerValue]||![hash(data)isEqual:pin[@"sha256"]]){finish(nil,error?:unavailable());return;}
    NSFileManager *fm=NSFileManager.defaultManager;NSURL *file=[self->_root URLByAppendingPathComponent:key];
    if(![self->_root.path isEqual:self->_root.URLByResolvingSymlinksInPath.path]||![file.path isEqual:file.URLByResolvingSymlinksInPath.path]){finish(nil,unavailable());return;}
    NSDictionary *existing=[fm attributesOfItemAtPath:file.path error:nil];if(existing&&![existing[NSFileType]isEqual:NSFileTypeRegular]){finish(nil,unavailable());return;}
    NSError *writeError=nil;if(![fm createDirectoryAtURL:self->_root withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:&writeError]||![data writeToURL:file options:NSDataWritingAtomic error:&writeError]){finish(nil,writeError?:unavailable());return;}
    [file setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];NSString *path=[self pathForKey:key];if(!path){finish(nil,unavailable());return;}paths[key]=path;received+=data.length;step(index+1);
   });
  });
 };
 step(0);
}
@end
void SAOScoutArtPrepareKeys(NSArray *keys,BOOL(^current)(void),void(^completion)(NSDictionary *,NSError *)){
 SAOScoutArtPrepareKeysWithProgress(keys,current,nil,completion);
}
void SAOScoutArtPrepareKeysWithProgress(NSArray *keys,BOOL(^current)(void),SAOResourceProgress progress,void(^completion)(NSDictionary *,NSError *)){
 static SAOScoutArtStore *value;static dispatch_once_t once;dispatch_once(&once,^{
  NSData *data=[NSData dataWithContentsOfURL:[NSBundle.mainBundle.bundleURL URLByAppendingPathComponent:@"SAOMDScoutArt.json"]];
  NSURL *root=SAOScoutArtCacheRoot([NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject);
  value=[[SAOScoutArtStore alloc]initWithManifest:data root:root sender:nil];
 });
 if(value)[value prepareKeys:keys current:current progress:progress completion:completion];else if(completion)completion(nil,unavailable());
}
