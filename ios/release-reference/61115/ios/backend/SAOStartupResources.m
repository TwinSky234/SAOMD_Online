#import "SAOStartupResources.h"
#import <CommonCrypto/CommonDigest.h>
#import "SAOStartupResourcePins.inc"
static NSError *resourceError(NSInteger code){return [NSError errorWithDomain:@"org.saomd.startup-resources" code:code userInfo:@{NSLocalizedDescriptionKey:@"Original startup resource verification is incomplete"}];}
static NSString *hash(NSData *data){unsigned char digest[CC_SHA256_DIGEST_LENGTH];CC_SHA256(data.bytes,(CC_LONG)data.length,digest);
  NSMutableString *hex=[NSMutableString string];for(unsigned i=0;i<sizeof(digest);++i)[hex appendFormat:@"%02x",digest[i]];return hex;}
// One bounded anonymous GET. NSURLSession owns this delegate until invalidated.
// Downloaded data lives in the system temporary area until size/hash validation.
@interface SAOStartupResourceDownload : NSObject <NSURLSessionDownloadDelegate>
@property NSURLSession *session;
@property NSUInteger limit;
@property NSData *bytes;
@property(copy) void (^complete)(NSInteger,NSData *,NSError *);
- (void)send:(NSURL *)url limit:(NSUInteger)limit complete:(void (^)(NSInteger,NSData *,NSError *))complete;
@end
@implementation SAOStartupResourceDownload
- (void)send:(NSURL *)url limit:(NSUInteger)limit complete:(void (^)(NSInteger,NSData *,NSError *))complete {
  _limit=limit;_complete=[complete copy];NSURLSessionConfiguration *config=NSURLSessionConfiguration.ephemeralSessionConfiguration;
  config.HTTPCookieStorage=nil;config.HTTPShouldSetCookies=NO;config.URLCredentialStorage=nil;config.URLCache=nil;
  config.timeoutIntervalForRequest=15;config.timeoutIntervalForResource=30;
  NSOperationQueue *queue=[NSOperationQueue new];queue.maxConcurrentOperationCount=1;
  _session=[NSURLSession sessionWithConfiguration:config delegate:self delegateQueue:queue];
  [[_session downloadTaskWithURL:url] resume];
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request completionHandler:(void (^)(NSURLRequest *))completion {completion(nil);}
- (void)URLSession:(NSURLSession *)session downloadTask:(NSURLSessionDownloadTask *)task didWriteData:(int64_t)bytes totalBytesWritten:(int64_t)total totalBytesExpectedToWrite:(int64_t)expected {
  if(total<0||(uint64_t)total>_limit||(expected>0&&(uint64_t)expected>_limit))[task cancel];
}
- (void)URLSession:(NSURLSession *)session downloadTask:(NSURLSessionDownloadTask *)task didFinishDownloadingToURL:(NSURL *)location {
  NSDictionary *attributes=[NSFileManager.defaultManager attributesOfItemAtPath:location.path error:nil];
  if(attributes&&[attributes fileSize]<=_limit)_bytes=[NSData dataWithContentsOfURL:location options:0 error:nil];
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
  void (^complete)(NSInteger,NSData *,NSError *)=_complete;_complete=nil;
  NSInteger status=[task.response isKindOfClass:NSHTTPURLResponse.class]?[(NSHTTPURLResponse *)task.response statusCode]:0;
  if(complete)complete(status,_bytes,error);_bytes=nil;[session finishTasksAndInvalidate];_session=nil;
}
@end

@interface SAOStartupResources ()
- (instancetype)initWithBundleDirectory:(NSURL *)bundle cacheDirectory:(NSURL *)cache sender:(SAOResourceSend)sender pins:(NSArray *)pins;
@end
@implementation SAOStartupResources {
  NSURL *_bundle,*_cache;NSArray *_pins,*_missing;dispatch_queue_t _queue;SAOResourceSend _send;
  NSString *_owner,*_generation;NSUInteger _ticket;SAOStartupLedger *_ledger;BOOL (^_current)(void);SAOResourceProgress _progress;
  void (^_completion)(NSDictionary *,NSError *);NSMutableDictionary *_paths;NSUInteger _index,_bytes,_total;BOOL _busy;
}
- (instancetype)initWithBundleDirectory:(NSURL *)bundle cacheDirectory:(NSURL *)cache sender:(SAOResourceSend)sender {
  return [self initWithBundleDirectory:bundle cacheDirectory:cache sender:sender pins:startupResourcePins()];
}
- (instancetype)initWithBundleDirectory:(NSURL *)bundle cacheDirectory:(NSURL *)cache sender:(SAOResourceSend)sender pins:(NSArray *)pins {
  if((self=[super init])){
    if(!bundle.isFileURL||!cache.isFileURL||![pins isKindOfClass:NSArray.class]||!pins.count||pins.count>64)return nil;
    _bundle=bundle.URLByStandardizingPath;_cache=cache.URLByStandardizingPath;
    if([_cache.path isEqual:_bundle.path]||[_cache.path hasPrefix:[_bundle.path stringByAppendingString:@"/"]])return nil;
    NSMutableSet *names=[NSMutableSet set];
    for(NSDictionary *pin in pins){if(![pin isKindOfClass:NSDictionary.class]||pin.count!=3)return nil;
      NSString *path=pin[@"path"],*sha=pin[@"sha256"];NSNumber *bytes=pin[@"bytes"];
      if(![path isKindOfClass:NSString.class]||[path rangeOfString:@"^((fonts|ui)/[A-Za-z0-9_./-]+|images/lottery/image_lottery_tutorial_4005_s\\.png)$" options:NSRegularExpressionSearch].location==NSNotFound||
        [path.pathComponents containsObject:@".."]||[path.pathComponents containsObject:@"."]||![path isEqual:path.stringByStandardizingPath]||[names containsObject:path]||
        ![sha isKindOfClass:NSString.class]||[sha rangeOfString:@"^[a-f0-9]{64}$" options:NSRegularExpressionSearch].location==NSNotFound||
        ![bytes isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)bytes)==CFBooleanGetTypeID()||bytes.doubleValue!=bytes.longLongValue||bytes.longLongValue<1||bytes.longLongValue>8388608)return nil;
      [names addObject:path];
    }
    NSData *frozen=[NSJSONSerialization dataWithJSONObject:pins options:0 error:nil];_pins=[NSJSONSerialization JSONObjectWithData:frozen options:0 error:nil];
    _queue=dispatch_queue_create("org.saomd.startup-resources",DISPATCH_QUEUE_SERIAL);
    if(sender)_send=[sender copy];else _send=^(NSURL *url,NSUInteger limit,void (^done)(NSInteger,NSData *,NSError *)){
      SAOStartupResourceDownload *download=[SAOStartupResourceDownload new];[download send:url limit:limit complete:done];
    };
  }return self;
}
- (BOOL)fresh {return [[_ledger snapshotForOwner:_owner][@"phase"] isEqual:@"ACCOUNT_BOUND"];}
- (BOOL)ownerCurrent {
  // Native owner/scene guards are main-thread-only. Resource verification and
  // HTTP replies run on _queue; invoking those guards here used to reject a
  // valid fresh player before the first missing file could be downloaded.
  BOOL (^guard)(void)=_current;if(!guard)return NO;
  if(NSThread.isMainThread)return guard();
  __block BOOL valid=NO;dispatch_sync(dispatch_get_main_queue(),^{valid=guard();});return valid;
}
- (void)finish:(NSDictionary *)result error:(NSError *)error {
  void (^complete)(NSDictionary *,NSError *)=_completion;_completion=nil;_progress=nil;_current=nil;_ledger=nil;_owner=nil;_busy=NO;
  dispatch_async(dispatch_get_main_queue(),^{if(complete)complete(result,error);});
}
- (void)report {
  NSDictionary *state=@{@"downloaded_files":@(_index),@"total_download_files":@(_missing.count),@"downloaded_bytes":@(_bytes),@"total_download_bytes":@(_total)};
  SAOResourceProgress progress=_progress;dispatch_async(dispatch_get_main_queue(),^{if(progress)progress(state);});
}
- (BOOL)verify:(NSURL *)url pin:(NSDictionary *)pin {
  NSDictionary *a=[NSFileManager.defaultManager attributesOfItemAtPath:url.path error:nil];
  if(![a[NSFileType] isEqual:NSFileTypeRegular]||[a fileSize]!=[pin[@"bytes"] unsignedIntegerValue])return NO;
  NSData *data=[NSData dataWithContentsOfURL:url options:0 error:nil];return data&&[hash(data) isEqual:pin[@"sha256"]];
}
- (NSDictionary *)originalPaths {
  NSMutableDictionary *result=[_paths mutableCopy];NSFileManager *files=NSFileManager.defaultManager;
  for(NSDictionary *pin in _pins){
    NSString *name=pin[@"path"];NSURL *source=[NSURL fileURLWithPath:_paths[name]];
    if([source.path isEqual:[[_bundle URLByAppendingPathComponent:name] URLByStandardizingPath].path])continue;
    if(![self verify:source pin:pin])return nil;
    // Plist/CSB dependencies can resolve a texture relative to the returned
    // absolute filename. A SHA-only filename would lose that directory/name.
    // Keep the content-addressed object, and expose a verified named UI tree.
    NSURL *target=[[_cache URLByAppendingPathComponent:@"original-ui-v1"] URLByAppendingPathComponent:name];
    NSString *root=_cache.URLByResolvingSymlinksInPath.path;
    if(![target.URLByResolvingSymlinksInPath.path hasPrefix:[root stringByAppendingString:@"/"]])return nil;
    NSDictionary *existing=[files attributesOfItemAtPath:target.path error:nil];
    if(existing&&![existing[NSFileType] isEqual:NSFileTypeRegular])return nil;
    if(![self verify:target pin:pin]){
      if(![files createDirectoryAtURL:target.URLByDeletingLastPathComponent withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:nil])return nil;
      NSData *bytes=[NSData dataWithContentsOfURL:source options:0 error:nil];
      if(!bytes||![bytes writeToURL:target options:NSDataWritingAtomic error:nil]||![self verify:target pin:pin])return nil;
      [files setAttributes:@{NSFilePosixPermissions:@0600} ofItemAtPath:target.path error:nil];[target setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
    }
    result[name]=target.path;
  }
  return [result copy];
}
- (void)next {
  if(![self fresh]||![self ownerCurrent]){[self finish:nil error:resourceError(4)];return;}
  if(_index==_missing.count){
    NSDictionary *paths=[self originalPaths];
    if(!paths||![self fresh]||![self ownerCurrent]){[self finish:nil error:resourceError(6)];return;}
    [self finish:@{@"scope":@"exact-original-startup-ui-subset",@"complete_native_release":@NO,@"resources_ready":@YES,
      @"resolved_paths":paths,@"downloaded_files":@(_index),@"downloaded_bytes":@(_bytes)} error:nil];return;}
  NSDictionary *pin=_missing[_index];NSString *sha=pin[@"sha256"];
  NSString *generation=_generation;NSUInteger ticket=++_ticket;
  NSURL *url=[NSURL URLWithString:[@"https://dwttylsjxqgpukszxayf.supabase.co/storage/v1/object/public/saomd-original-startup/build510-startup-v1/" stringByAppendingString:sha]];
  _send(url,[pin[@"bytes"] unsignedIntegerValue],^(NSInteger status,NSData *data,NSError *error){dispatch_async(self->_queue,^{
    if(!self->_busy||![self->_generation isEqual:generation]||self->_ticket!=ticket)return;
    if(![self fresh]||![self ownerCurrent]){[self finish:nil error:resourceError(4)];return;}
    if(error||status!=200||![data isKindOfClass:NSData.class]||data.length!=[pin[@"bytes"] unsignedIntegerValue]||![hash(data) isEqual:sha]){[self finish:nil error:error?:resourceError(5)];return;}
    NSError *writeError=nil;NSFileManager *files=NSFileManager.defaultManager;
    if(![files createDirectoryAtURL:self->_cache withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:&writeError]||
      ![[files attributesOfItemAtPath:self->_cache.path error:nil][NSFileType] isEqual:NSFileTypeDirectory]){[self finish:nil error:writeError?:resourceError(6)];return;}
    NSURL *target=[self->_cache URLByAppendingPathComponent:sha];NSDictionary *existing=[files attributesOfItemAtPath:target.path error:nil];
    if(existing&&![existing[NSFileType] isEqual:NSFileTypeRegular]){[self finish:nil error:resourceError(6)];return;}
    if(![data writeToURL:target options:NSDataWritingAtomic error:&writeError]||![self verify:target pin:pin]){[self finish:nil error:writeError?:resourceError(6)];return;}
    [files setAttributes:@{NSFilePosixPermissions:@0600} ofItemAtPath:target.path error:nil];[target setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
    self->_paths[pin[@"path"]]=target.path;self->_bytes+=data.length;++self->_index;[self report];[self next];
  });});
}
- (void)prepareForFreshOwner:(NSString *)owner ledger:(SAOStartupLedger *)ledger ownerIsCurrent:(BOOL (^)(void))current progress:(SAOResourceProgress)progress completion:(void (^)(NSDictionary *,NSError *))completion {
  if(!completion)return;
  dispatch_async(_queue,^{
    if(self->_busy||!owner||!ledger||!current||!progress){dispatch_async(dispatch_get_main_queue(),^{completion(nil,resourceError(1));});return;}
    self->_busy=YES;self->_generation=NSUUID.UUID.UUIDString;self->_owner=[owner copy];self->_ledger=ledger;self->_current=[current copy];self->_progress=[progress copy];self->_completion=[completion copy];
    if(![self fresh]||![self ownerCurrent]){[self finish:nil error:resourceError(2)];return;}
    self->_paths=[NSMutableDictionary dictionary];NSMutableArray *missing=[NSMutableArray array];self->_index=0;self->_bytes=0;self->_total=0;
    for(NSDictionary *pin in self->_pins){NSURL *bundled=[self->_bundle URLByAppendingPathComponent:pin[@"path"]];
      if([NSFileManager.defaultManager fileExistsAtPath:bundled.path]){
        if(![self verify:bundled pin:pin]){[self finish:nil error:resourceError(3)];return;}self->_paths[pin[@"path"]]=bundled.path;
      }else{NSURL *cached=[self->_cache URLByAppendingPathComponent:pin[@"sha256"]];
        if([self verify:cached pin:pin])self->_paths[pin[@"path"]]=cached.path;
        else{[missing addObject:pin];self->_total+=[pin[@"bytes"] unsignedIntegerValue];}}
    }
    self->_missing=[missing copy];[self report];[self next];
  });
}
@end
