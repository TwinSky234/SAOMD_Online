#import "SAOScoutArt.h"
#import <CommonCrypto/CommonDigest.h>
static BOOL keyOK(id key){return [key isKindOfClass:NSString.class]&&[key rangeOfString:@"^[A-Za-z0-9_.-]+\\.(png|jpg)$" options:NSRegularExpressionSearch].location!=NSNotFound;}
static NSString *hash(NSData *data){unsigned char h[32];CC_SHA256(data.bytes,(CC_LONG)data.length,h);NSMutableString *s=[NSMutableString string];for(unsigned i=0;i<32;++i)[s appendFormat:@"%02x",h[i]];return s;}
static BOOL validPin(id row,NSString *key) {
 if(![row isKindOfClass:NSDictionary.class])return NO;
 id n=row[@"bytes"],sha=row[@"sha256"],source=row[@"source"],path=row[@"path"];
 if(![n isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)n)==CFBooleanGetTypeID()||
    [n longLongValue]<1||[n longLongValue]>4*1024*1024||[n doubleValue]!=[n longLongValue]||
    ![sha isKindOfClass:NSString.class]||[sha rangeOfString:@"^[a-f0-9]{64}$" options:NSRegularExpressionSearch].location==NSNotFound)return NO;
 if(!source||[source isEqual:@"asset"])return !path;
 return [source isEqual:@"archive"]&&[path isKindOfClass:NSString.class]&&[path length]<=256&&
  [[path lastPathComponent]isEqual:key]&&![[(NSString *)path pathComponents]containsObject:@".."]&&
  [path rangeOfString:@"^([A-Za-z0-9_-]+/)*[A-Za-z0-9][A-Za-z0-9_.-]*[.]png$" options:NSRegularExpressionSearch].location!=NSNotFound;
}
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

@implementation SAOScoutArtStore {NSDictionary *_files;NSMutableDictionary *_verified;NSURL *_root;SAOScoutArtSend _send;BOOL _partial;}
- (instancetype)initWithManifest:(NSData *)data root:(NSURL *)root sender:(SAOScoutArtSend)sender{
 if((self=[super init])){
  if(!data||data.length>2*1024*1024||!root.isFileURL||![root.path isEqual:root.URLByResolvingSymlinksInPath.path])return nil;
  id m=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
  if(![m isKindOfClass:NSDictionary.class]||![m[@"schema"]isEqual:@1]||
     ![@[@"ios-scout-art-1",@"ios-scout-art-live-1"]containsObject:m[@"version"]]||
     ![m[@"files"]isKindOfClass:NSDictionary.class]||[m[@"files"]count]>2048)return nil;
  for(id key in m[@"files"])if(!keyOK(key)||!validPin(m[@"files"][key],key))return nil;
  _partial=[m[@"version"]isEqual:@"ios-scout-art-live-1"];
  _files=[m[@"files"]copy];_verified=[NSMutableDictionary dictionary];_root=root;
  if(sender)_send=[sender copy];
  else _send=^(NSURL *url,NSUInteger limit,void(^done)(NSInteger,NSData *,NSError *)){[[SAOScoutArtDownload new]send:url limit:limit complete:done];};
 }return self;
}
- (NSURL *)fileForKey:(NSString *)key{
 NSDictionary *pin=_files[key];
 NSURL *dir=pin[@"source"]?[_root URLByAppendingPathComponent:pin[@"sha256"] isDirectory:YES]:_root;
 return [dir URLByAppendingPathComponent:key];
}
- (NSString *)pathForKey:(NSString *)key{@synchronized(self){
 if(!keyOK(key))return nil;NSDictionary *row=_files[key];if(!row)return nil;
 NSURL *file=[self fileForKey:key];if(![file.path isEqual:file.URLByResolvingSymlinksInPath.path])return nil;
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
  NSDictionary *pin=_files[key];
  if(!cached&&pin[@"source"]){
   NSString *old=SAOScoutArtStaticPath(key);
   NSDictionary *attrs=old?[NSFileManager.defaultManager attributesOfItemAtPath:old error:nil]:nil;
   if([attrs[NSFileType]isEqual:NSFileTypeRegular]&&[attrs[NSFileSize]isEqual:pin[@"bytes"]]){
    NSData *bytes=[NSData dataWithContentsOfFile:old];
    if(bytes.length==[pin[@"bytes"]unsignedIntegerValue]&&[hash(bytes)isEqual:pin[@"sha256"]])cached=old;
   }
  }
  if(cached)paths[key]=cached;
  else{[missing addObject:key];total+=[_files[key][@"bytes"] unsignedIntegerValue];}
 }
 __block NSUInteger received=0;
 __block NSError *downloadError=nil;
 void(^report)(NSUInteger)=^(NSUInteger done){
  if(progress&&missing.count)progress(@{@"downloaded_files":@(done),@"total_download_files":@(missing.count),
    @"downloaded_bytes":@(received),@"total_download_bytes":@(total)});
 };
 __block void(^step)(NSUInteger);
 void(^finish)(NSDictionary *,NSError *)=^(NSDictionary *result,NSError *error){step=nil;completion(result,error);};
 step=^(NSUInteger index){
  if(!current()){finish(nil,unavailable());return;}
  report(index);
  if(index==missing.count){finish([paths copy],downloadError);return;}
  NSString *key=missing[index];
  NSDictionary *pin=self->_files[key];BOOL medal=[key rangeOfString:@"^11008[5-7]_medal_top[.]png$" options:NSRegularExpressionSearch].location!=NSNotFound;
  BOOL archive=[pin[@"source"]isEqual:@"archive"];
  NSString *route=medal?@"saomd-medal-scout/art":archive?@"saomd-content/archive":@"saomd-content/asset";
  NSURLComponents *url=[NSURLComponents componentsWithString:
   [@"https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/" stringByAppendingString:route]];
  NSString *path=medal?key:archive?pin[@"path"]:[@"banner-preview/" stringByAppendingString:key];
  NSMutableArray *query=[NSMutableArray arrayWithObject:[NSURLQueryItem queryItemWithName:medal?@"name":@"path" value:path]];
  if(archive)[query addObject:[NSURLQueryItem queryItemWithName:@"sha256" value:pin[@"sha256"]]];
  url.queryItems=query;
  self->_send(url.URL,[pin[@"bytes"]unsignedIntegerValue],^(NSInteger status,NSData *data,NSError *error){
   dispatch_async(dispatch_get_main_queue(),^{
    if(!current()){finish(nil,unavailable());return;}
    void(^failed)(NSError *)=^(NSError *problem){
     if(self->_partial){downloadError=problem?:unavailable();step(index+1);}
     else finish(nil,problem?:unavailable());
    };
    if(error||status!=200||![data isKindOfClass:NSData.class]||data.length!=[pin[@"bytes"]unsignedIntegerValue]||
       ![hash(data)isEqual:pin[@"sha256"]]){failed(error);return;}
    NSFileManager *fm=NSFileManager.defaultManager;NSURL *file=[self fileForKey:key];
    if(![self->_root.path isEqual:self->_root.URLByResolvingSymlinksInPath.path]||
       ![file.path isEqual:file.URLByResolvingSymlinksInPath.path]){failed(nil);return;}
    NSDictionary *existing=[fm attributesOfItemAtPath:file.path error:nil];
    if(existing&&![existing[NSFileType]isEqual:NSFileTypeRegular]){failed(nil);return;}
    NSError *writeError=nil;
    if(![fm createDirectoryAtURL:file.URLByDeletingLastPathComponent withIntermediateDirectories:YES
      attributes:@{NSFilePosixPermissions:@0700} error:&writeError]||
      ![data writeToURL:file options:NSDataWritingAtomic error:&writeError]){failed(writeError);return;}
    [file setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
    NSString *path=[self pathForKey:key];if(!path){failed(nil);return;}
    paths[key]=path;received+=data.length;step(index+1);
   });
  });
 };
 step(0);
}
@end
void SAOScoutArtPrepareKeys(NSArray *keys,BOOL(^current)(void),void(^completion)(NSDictionary *,NSError *)){
 SAOScoutArtPrepareKeysWithProgress(keys,current,nil,completion);
}
static void fetchPins(NSArray *keys,NSUInteger offset,NSMutableDictionary *pins,BOOL(^current)(void),void(^completion)(void)){
 if(offset==keys.count||!current()){completion();return;}
 NSUInteger count=MIN((NSUInteger)32,keys.count-offset);
 NSArray *batch=[keys subarrayWithRange:NSMakeRange(offset,count)];
 NSURLComponents *url=[NSURLComponents componentsWithString:
  @"https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-content/scout-pins"];
 NSMutableArray *query=[NSMutableArray array];
 for(NSString *key in batch)[query addObject:[NSURLQueryItem queryItemWithName:@"key" value:key]];
 url.queryItems=query;
 [[SAOScoutArtDownload new]send:url.URL limit:32768 complete:^(NSInteger status,NSData *data,NSError *error){
  dispatch_async(dispatch_get_main_queue(),^{
   id reply=!error&&status==200&&data?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;
   if([reply isKindOfClass:NSDictionary.class]&&[reply[@"schema"]isEqual:@1]&&
      [reply[@"version"]isEqual:@"ios-scout-art-live-1"]&&[reply[@"files"]isKindOfClass:NSDictionary.class]){
    for(NSString *key in batch){
     id row=reply[@"files"][key];
     if(validPin(row,key)&&[@[@"asset",@"archive"]containsObject:row[@"source"]])pins[key]=row;
    }
   }
   fetchPins(keys,offset+count,pins,current,completion);
  });
 }];
}

void SAOScoutArtPrepareKeysWithProgress(NSArray *keys,BOOL(^current)(void),SAOResourceProgress progress,void(^completion)(NSDictionary *,NSError *)){
 if(!completion)return;
 if(!NSThread.isMainThread||!current||![keys isKindOfClass:NSArray.class]||keys.count>132){
  completion(nil,unavailable());return;
 }
 NSMutableSet *seen=[NSMutableSet set];
 NSMutableArray *remote=[NSMutableArray array];
 for(id key in keys){
  if(!keyOK(key)||[key length]>128||[seen containsObject:key]){completion(nil,unavailable());return;}
  [seen addObject:key];
  if([key hasSuffix:@".png"]&&[key rangeOfString:@"^11008[5-7]_medal_top[.]png$" options:NSRegularExpressionSearch].location==NSNotFound)
   [remote addObject:key];
 }
 keys=[keys copy];
 static NSDictionary *bundledPins;
 static dispatch_once_t once;
 dispatch_once(&once,^{
  NSData *data=[NSData dataWithContentsOfURL:[NSBundle.mainBundle.bundleURL URLByAppendingPathComponent:@"SAOMDScoutArt.json"]];
  id bundle=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;
  if([bundle isKindOfClass:NSDictionary.class]&&[bundle[@"schema"]isEqual:@1]&&
     [bundle[@"version"]isEqual:@"ios-scout-art-1"]&&[bundle[@"files"]isKindOfClass:NSDictionary.class])
   bundledPins=bundle[@"files"];
 });
 NSMutableDictionary *pins=[NSMutableDictionary dictionary];
 fetchPins(remote,0,pins,current,^{
  if(!current()){completion(nil,unavailable());return;}
  NSMutableDictionary *files=[NSMutableDictionary dictionary],*ready=[NSMutableDictionary dictionary];
  NSMutableArray *requested=[NSMutableArray array];
  for(NSString *key in keys){
   id pin=pins[key];
   if(pin){files[key]=pin;[requested addObject:key];continue;}
   NSString *path=SAOScoutArtPath(key);
   if(path){ready[key]=path;continue;}
   pin=bundledPins[key];
   if(validPin(pin,key)){files[key]=pin;[requested addObject:key];}
  }
  if(!requested.count){completion(ready,ready.count==keys.count?nil:unavailable());return;}
  NSURL *root=SAOScoutArtCacheRoot([NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject);
  NSData *manifest=[NSJSONSerialization dataWithJSONObject:@{@"schema":@1,@"version":@"ios-scout-art-live-1",@"files":files} options:0 error:nil];
  SAOScoutArtStore *store=[[SAOScoutArtStore alloc]initWithManifest:manifest root:root sender:nil];
  if(!store){completion(ready,unavailable());return;}
  [store prepareKeys:requested current:current progress:progress completion:^(NSDictionary *downloaded,NSError *error){
   if(!current()){completion(nil,unavailable());return;}
   for(NSString *key in downloaded)ready[key]=[downloaded[key] stringByStandardizingPath];
   NSMutableDictionary *verified=[NSMutableDictionary dictionary];
   for(NSString *key in pins)if(downloaded[key])verified[key]=downloaded[key];
   SAOScoutArtRecordLivePaths(verified);
   completion([ready copy],error?:((ready.count==keys.count)?nil:unavailable()));
  }];
 });
}
