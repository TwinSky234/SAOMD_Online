#import "SAOResourceRelease.h"
#import <CommonCrypto/CommonDigest.h>
#include <arpa/inet.h>

static const NSUInteger objectLimit = 64 * 1024 * 1024;
static void report(void (^progress)(NSDictionary *),NSUInteger done,NSUInteger count,unsigned long long bytes,unsigned long long total);
static BOOL startupPath(NSString *path);
static BOOL sectionStartupPath(NSString *path);
static NSFileManager *files(void) { return NSFileManager.defaultManager; }

static BOOL allowedOrigin(NSURL *url) {
    if (!url.host.length || url.user || url.password || url.query || url.fragment) return NO;
    if ([url.scheme isEqual:@"https"]) return YES;
    if (![url.scheme isEqual:@"http"] || ![NSBundle.mainBundle.infoDictionary[@"SAOMDResourceLANTest"] boolValue]) return NO;
    struct in_addr address;
    if (inet_pton(AF_INET, url.host.UTF8String, &address) != 1) return NO;
    uint32_t host = ntohl(address.s_addr);
    return (host >> 24) == 10 || (host >> 20) == 0xac1 || (host >> 16) == 0xc0a8;
}

static NSString *digest(NSData *data) {
    if (!data) return nil;
    unsigned char hash[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, hash);
    NSMutableString *hex = [NSMutableString string];
    for (unsigned i = 0; i < sizeof(hash); ++i) [hex appendFormat:@"%02x", hash[i]];
    return hex;
}

static BOOL hashName(id value) {
    return [value isKindOfClass:NSString.class] && [value length] == 64 &&
        [value rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdef"] invertedSet]].location == NSNotFound;
}

static BOOL number(id value, unsigned long long max) {
    return [value isKindOfClass:NSNumber.class] &&
        CFGetTypeID((__bridge CFTypeRef)value) != CFBooleanGetTypeID() &&
        [value doubleValue] >= 0 && [value unsignedLongLongValue] <= max &&
        [value doubleValue] == [value unsignedLongLongValue];
}

static BOOL assetPath(id value) {
    if (![value isKindOfClass:NSString.class]) return NO;
    NSString *path = value;
    return path.length > 3 && path.length <= 1024 && [path hasPrefix:@"en/"] &&
        [path isEqual:path.stringByStandardizingPath] && ![path.pathComponents containsObject:@".."] &&
        [path rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location == NSNotFound &&
        [path rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"\\:"]].location == NSNotFound;
}

static BOOL regular(NSURL *url, NSNumber *size) {
    if (![url.URLByResolvingSymlinksInPath.path isEqual:url.URLByStandardizingPath.path]) return NO;
    NSDictionary *attrs = [files() attributesOfItemAtPath:url.path error:nil];
    return [attrs[NSFileType] isEqual:NSFileTypeRegular] && [attrs[NSFileSize] isEqual:size];
}

static BOOL makeDirectory(NSURL *url) {
    return [url.URLByResolvingSymlinksInPath.path isEqual:url.URLByStandardizingPath.path] &&
        [files() createDirectoryAtURL:url withIntermediateDirectories:YES attributes:nil error:nil];
}

static BOOL writeData(NSData *data, NSURL *url) {
    return data && makeDirectory(url.URLByDeletingLastPathComponent) &&
        [url.URLByResolvingSymlinksInPath.path isEqual:url.URLByStandardizingPath.path] &&
        [data writeToURL:url options:NSDataWritingAtomic error:nil];
}

static NSDictionary *document(NSData *data) {
    if (!data.length) return nil;
    id value = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    return [value isKindOfClass:NSDictionary.class] ? value : nil;
}

static NSData *encode(NSDictionary *value) {
    return [NSJSONSerialization dataWithJSONObject:value options:0 error:nil];
}

#include "SAOStarterAssetPlan.inc"

@interface SAOResourceOrigin : NSObject <NSURLSessionTaskDelegate>
@end
@implementation SAOResourceOrigin
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task
    willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request
    completionHandler:(void (^)(NSURLRequest *))reply {
    reply(nil);
}
@end

@implementation SAOResourceRelease {
    NSDictionary *_inventory;
    NSString *_manifestSHA, *_baseSHA;
    NSURL *_origin, *_resources, *_base, *_patch;
    NSURLSession *_session;
    NSDictionary<NSString *, NSString *> *_paths;
    NSIndexSet *_verifiedStarterRows;
    BOOL _preparing;
    NSDictionary *_sectionIndex, *_pinsByPath;
    NSData *_sectionPatch;
}

- (instancetype)initWithInventory:(NSData *)inventory manifestSHA:(NSString *)manifestSHA
                          baseSHA:(NSString *)baseSHA origin:(NSURL *)origin supportRoot:(NSURL *)support {
    if (!(self = [super init])) return nil;
    if (!support.isFileURL || !hashName(baseSHA) || ![digest(inventory) isEqual:manifestSHA] || !allowedOrigin(origin)) return nil;
    _inventory = document(inventory);
    _manifestSHA = [manifestSHA copy];
    _verifiedStarterRows = verifiedStarterPlan(_inventory, _manifestSHA, NSBundle.mainBundle);
    _baseSHA = [baseSHA copy];
    _origin = origin;
    _resources = [support.URLByResolvingSymlinksInPath URLByAppendingPathComponent:@"SAOMDResources" isDirectory:YES];
    _base = [_resources URLByAppendingPathComponent:@"ios-v8-en-1" isDirectory:YES];
    _patch = [_base URLByAppendingPathComponent:@"server-patch" isDirectory:YES];
    _sectionPatch=[NSData dataWithContentsOfURL:[_patch URLByAppendingPathComponent:@"current.json"]];
    if (![self repairPending] && [self baseReady]) _paths = [self installedPatchPaths];
    NSURLSessionConfiguration *config = NSURLSessionConfiguration.ephemeralSessionConfiguration;
    config.URLCache = nil;
    config.requestCachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
    config.HTTPCookieStorage = nil;
    config.URLCredentialStorage = nil;
    config.timeoutIntervalForRequest = 20;
    config.timeoutIntervalForResource = 300;
    _session = [NSURLSession sessionWithConfiguration:config delegate:[SAOResourceOrigin new] delegateQueue:nil];
    return self;
}

- (BOOL)baseReady {
    if([self sectionDownloadsEnabled]){
        NSDictionary *core=document([NSData dataWithContentsOfURL:[_base URLByAppendingPathComponent:@"core-complete.json"]]);
        if([core[@"manifest_sha256"]isEqual:_manifestSHA]&&[core[@"schema"]isEqual:@1])return YES;
    }
    NSURL *receipt = [_base URLByAppendingPathComponent:@"complete.json"];
    if (![receipt.URLByResolvingSymlinksInPath.path isEqual:receipt.URLByStandardizingPath.path]) return NO;
    NSDictionary *value = document([NSData dataWithContentsOfURL:receipt]);
    return [value[@"manifest_sha256"] isEqual:_manifestSHA] &&
        [value[@"files"] isEqual:@([_inventory[@"files"] count])] &&
        [value[@"bytes"] isEqual:_inventory[@"total_bytes"]];
}

- (BOOL)sectionDownloadsEnabled { return [NSBundle.mainBundle.infoDictionary[@"SAOMDSectionDownloads"]boolValue]; }

- (BOOL)hasPatchForPath:(NSString *)path {
    for(NSDictionary *row in [self patchRows:_sectionPatch])if([row[@"path"]isEqual:path])return YES;
    return NO;
}

- (NSArray<NSString *> *)scoutResourcePaths {
    NSMutableArray *paths=[NSMutableArray array];
    for(NSDictionary *row in _inventory[@"files"]){NSString *path=row[@"path"];
        if([path hasPrefix:@"en/ui/lottery/"]||[path hasPrefix:@"en/ss/others/character_lottery_s/"]||
           [path hasPrefix:@"en/ss/others/equipment_lottery_s/"]||[path hasPrefix:@"en/ss/others/common/lottery_result_particle_s/"]||
           [path isEqual:@"en/sound/sao5_10_gacha_01.ogg"])[paths addObject:path];
    }
    return paths;
}

- (NSDictionary *)sectionIndex {
    if(_sectionIndex)return _sectionIndex;
    NSURL *cached=[_base URLByAppendingPathComponent:@"base-index.json"];
    NSData *data=[NSData dataWithContentsOfURL:cached];
    if(![digest(data)isEqual:_baseSHA])data=[self fetch:@"base.json" limit:1024*1024];
    if(![digest(data)isEqual:_baseSHA])return nil;
    NSDictionary *index=document(data);
    if(![self validIndex:index]||![index[@"packs"]isKindOfClass:NSArray.class])return nil;
    NSArray *rows=_inventory[@"files"];NSUInteger next=0;
    NSMutableDictionary *pins=[NSMutableDictionary dictionary];
    for(NSDictionary *pack in index[@"packs"]){
        if(![pack isKindOfClass:NSDictionary.class]||!number(pack[@"first"],rows.count)||
           !number(pack[@"count"],rows.count-next)||![pack[@"first"]isEqual:@(next)]||
           ![pack[@"count"]unsignedIntegerValue]||!number(pack[@"bytes"],objectLimit)||!hashName(pack[@"sha256"]))return nil;
        unsigned long long offset=0;NSUInteger end=next+[pack[@"count"]unsignedIntegerValue];
        for(;next<end;++next){
            NSDictionary *row=rows[next];NSString *path=row[@"path"];
            if(!assetPath(path)||pins[path]||!hashName(row[@"sha256"])||!number(row[@"bytes"],objectLimit))return nil;
            pins[path]=@{@"row":row,@"pack":pack[@"sha256"],@"pack_bytes":pack[@"bytes"],@"offset":@(offset),@"index":@(next)};
            offset+=[row[@"bytes"]unsignedLongLongValue];
        }
        if(offset!=[pack[@"bytes"]unsignedLongLongValue])return nil;
    }
    if(next!=rows.count||!writeData(data,cached))return nil;
    _pinsByPath=[pins copy];_sectionIndex=index;return index;
}

- (NSArray<NSString *> *)sectionPathsForRequests:(NSArray<NSString *> *)requests {
    // This immutable inventory is local; no network or save access on the UI thread.
    NSMutableSet *wanted=[NSMutableSet set],*folders=[NSMutableSet set],*known=[NSMutableSet set];
    for(NSDictionary *row in _inventory[@"files"])[known addObject:row[@"path"]];
    for(NSDictionary *row in [self patchRows:_sectionPatch])[known addObject:row[@"path"]];
    NSString *bundle=[NSBundle.mainBundle.bundlePath stringByAppendingString:@"/"];
    NSString *base=[_base.path stringByAppendingString:@"/"];
    for(id value in requests){
        if(![value isKindOfClass:NSString.class])continue;
        NSString *path=value;
        if([path hasPrefix:bundle])path=[path substringFromIndex:bundle.length];
        else if([path hasPrefix:base])path=[path substringFromIndex:base.length];
        else if([path hasPrefix:@"/"])continue;
        if(![path hasPrefix:@"en/"])path=[@"en/" stringByAppendingString:path];
        path=path.stringByStandardizingPath;
        // Native queues also contain model keys and directories. A speculative
        // key such as "touch_guide.ssbp" must never expand the entire en/ tree.
        // Only a real pinned file may bring along relative atlas dependencies.
        if(!assetPath(path)||![known containsObject:path])continue;
        [wanted addObject:path];
        // SpriteStudio loads its atlases relative to the selected SSBP file.
        if([path.pathExtension isEqual:@"ssbp"])[folders addObject:[path.stringByDeletingLastPathComponent stringByAppendingString:@"/"]];
        if([path.pathExtension isEqual:@"plist"])[wanted addObject:[[path stringByDeletingPathExtension]stringByAppendingPathExtension:@"png"]];
    }
    NSMutableArray *selected=[NSMutableArray array];
    for(NSDictionary *row in _inventory[@"files"]){
        NSString *path=row[@"path"];BOOL include=[wanted containsObject:path];
        if(!include)for(NSString *folder in folders)if([path hasPrefix:folder]){include=YES;break;}
        if(include)[selected addObject:path];
    }
    for(NSDictionary *row in [self patchRows:_sectionPatch]){
        NSString *path=row[@"path"];BOOL include=[wanted containsObject:path];
        if(!include)for(NSString *folder in folders)if([path hasPrefix:folder]){include=YES;break;}
        if(include&&![selected containsObject:path])[selected addObject:path];
    }
    return selected;
}

- (BOOL)installSectionPatch:(NSArray *)paths progress:(void (^)(NSDictionary *))progress {
    NSSet *wanted=[NSSet setWithArray:paths];NSArray *rows=[self patchRows:_sectionPatch];
    if(!rows)return YES;
    NSURL *target=[_patch URLByAppendingPathComponent:digest(_sectionPatch) isDirectory:YES];
    NSMutableDictionary *installed=[NSMutableDictionary dictionary];
    unsigned long long total=0,bytes=0;NSUInteger count=0,done=0;
    for(NSDictionary *row in rows)if([wanted containsObject:row[@"path"]]){++count;total+=[row[@"bytes"]unsignedLongLongValue];}
    for(NSDictionary *row in rows){
        NSString *path=row[@"path"];NSURL *file=[target URLByAppendingPathComponent:path];
        BOOL ready=regular(file,row[@"bytes"])&&[digest([NSData dataWithContentsOfURL:file options:NSDataReadingMappedIfSafe error:nil])isEqual:row[@"sha256"]];
        if(!ready&&[wanted containsObject:path]){
            NSURL *object=[_patch URLByAppendingPathComponent:[@"objects/"stringByAppendingString:row[@"sha256"]]];
            NSData *data=[NSData dataWithContentsOfURL:object options:NSDataReadingMappedIfSafe error:nil];
            if(![digest(data)isEqual:row[@"sha256"]])data=[self fetch:[@"objects/"stringByAppendingString:row[@"sha256"]]limit:[row[@"bytes"]unsignedIntegerValue]];
            if(data.length!=[row[@"bytes"]unsignedIntegerValue]||![digest(data)isEqual:row[@"sha256"]]||!writeData(data,object)||!writeData(data,file))return NO;
            ready=YES;bytes+=data.length;report(progress,++done,count,bytes,total);
        }
        if(ready)installed[path]=file.path;
    }
    @synchronized(self){_paths=[installed copy];}return YES;
}

- (NSData *)fetchRangeForPack:(NSString *)pack first:(unsigned long long)first last:(unsigned long long)last total:(NSNumber *)total {
    NSURL *url=[_origin URLByAppendingPathComponent:[@"packs/"stringByAppendingString:pack]];
    NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:url];
    [request setValue:[NSString stringWithFormat:@"bytes=%llu-%llu",first,last] forHTTPHeaderField:@"Range"];
    dispatch_semaphore_t signal=dispatch_semaphore_create(0);__block NSData *data;
    NSURLSessionDownloadTask *task=[_session downloadTaskWithRequest:request completionHandler:^(NSURL *location,NSURLResponse *response,NSError *error){
        if(!error&&location&&[response isKindOfClass:NSHTTPURLResponse.class]&&[response.URL isEqual:url]){
            NSHTTPURLResponse *http=(id)response;
            NSString *expected=[NSString stringWithFormat:@"bytes %llu-%llu/%@",first,last,total];
            BOOL exact=http.statusCode==206&&[[http valueForHTTPHeaderField:@"Content-Range"]isEqual:expected];
            BOOL whole=http.statusCode==200&&first==0&&last+1==total.unsignedLongLongValue;
            NSNumber *size=[files()attributesOfItemAtPath:location.path error:nil][NSFileSize];
            if((exact||whole)&&size.unsignedLongLongValue==last-first+1)data=[NSData dataWithContentsOfURL:location options:NSDataReadingUncached error:nil];
        }
        dispatch_semaphore_signal(signal);
    }];
    [task resume];dispatch_semaphore_wait(signal,DISPATCH_TIME_FOREVER);return data;
}

- (BOOL)installSectionPaths:(NSArray *)paths progress:(void (^)(NSDictionary *))progress {
    if(![self sectionIndex])return NO;
    [_resources setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
    NSMutableSet *patchedPaths=[NSMutableSet set];for(NSDictionary *row in [self patchRows:_sectionPatch])[patchedPaths addObject:row[@"path"]];
    NSMutableArray *pending=[NSMutableArray array];unsigned long long total=0,received=0;
    for(NSString *path in paths){
        if([patchedPaths containsObject:path])continue;
        NSDictionary *pin=_pinsByPath[path],*row=pin[@"row"];if(!pin)return NO;
        NSURL *file=[_base URLByAppendingPathComponent:path];
        if(regular(file,row[@"bytes"])&&[digest([NSData dataWithContentsOfURL:file options:NSDataReadingMappedIfSafe error:nil])isEqual:row[@"sha256"]])continue;
        NSURL *bundled=[NSBundle.mainBundle.bundleURL URLByAppendingPathComponent:path];
        if(regular(bundled,row[@"bytes"])){NSData *data=[NSData dataWithContentsOfURL:bundled options:NSDataReadingMappedIfSafe error:nil];
            if([digest(data)isEqual:row[@"sha256"]]&&writeData(data,file))continue;
        }
        [pending addObject:pin];total+=[row[@"bytes"]unsignedLongLongValue];
    }
    [pending sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [a[@"index"]compare:b[@"index"]];}];
    if(pending.count)report(progress,0,pending.count,0,total);NSUInteger done=0;
    while(done<pending.count){
        NSDictionary *first=pending[done];NSUInteger end=done+1;
        unsigned long long start=[first[@"offset"]unsignedLongLongValue],length=[first[@"row"][@"bytes"]unsignedLongLongValue];
        // Coalesce adjacent requested files, without fetching unrequested packs.
        while(end<pending.count){NSDictionary *next=pending[end];
            if(![next[@"pack"]isEqual:first[@"pack"]]||[next[@"offset"]unsignedLongLongValue]!=start+length||
               length+[next[@"row"][@"bytes"]unsignedLongLongValue]>8*1024*1024)break;
            length+=[next[@"row"][@"bytes"]unsignedLongLongValue];++end;
        }
        NSData *data=length?[self fetchRangeForPack:first[@"pack"] first:start last:start+length-1 total:first[@"pack_bytes"]]:NSData.data;
        if(data.length!=length)return NO;
        for(NSUInteger i=done;i<end;++i){NSDictionary *pin=pending[i],*row=pin[@"row"];
            NSRange range=NSMakeRange([pin[@"offset"]unsignedLongLongValue]-start,[row[@"bytes"]unsignedLongLongValue]);
            NSData *asset=[data subdataWithRange:range];
            if(![digest(asset)isEqual:row[@"sha256"]]||!writeData(asset,[_base URLByAppendingPathComponent:row[@"path"]]))return NO;
        }
        received+=length;done=end;report(progress,done,pending.count,received,total);
    }
    return [self installSectionPatch:paths progress:progress];
}

- (void)preparePaths:(NSArray<NSString *> *)paths progress:(void (^)(NSDictionary *))progress completion:(void (^)(BOOL,NSString *))completion {
    if(_preparing){completion(NO,@"A resource download is already running.");return;}
    _preparing=YES;NSArray *requests=[paths copy];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        NSData *patch=[self fetch:@"patch.json" limit:4*1024*1024];
        if(patch&&[self patchRows:patch]&&writeData(patch,[self->_patch URLByAppendingPathComponent:@"current.json"]))self->_sectionPatch=patch;
        NSArray *selected=[self sectionPathsForRequests:requests];
        BOOL ready=[self installSectionPaths:selected progress:progress];
        dispatch_async(dispatch_get_main_queue(),^{self->_preparing=NO;completion(ready,ready?nil:@"Could not download this section. Check your connection and try again.");});
    });
}

- (void)prepareSectionCoreWithProgress:(void (^)(NSDictionary *))progress startupOnly:(BOOL)startupOnly completion:(void (^)(BOOL,NSString *))completion {
    if(_preparing){completion(NO,@"A resource download is already running.");return;}
    _preparing=YES;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        NSString *failure=nil;
        if([self repairPending]){
            if(![self clearDownloadedAssets])failure=@"Could not clear downloaded game files.";
            self->_sectionIndex=nil;self->_pinsByPath=nil;self->_sectionPatch=nil;
            @synchronized(self){self->_paths=nil;}
        }
        if(!failure){
            NSData *patch=[self fetch:@"patch.json" limit:4*1024*1024];
            if(patch&&[self patchRows:patch]&&writeData(patch,[self->_patch URLByAppendingPathComponent:@"current.json"]))self->_sectionPatch=patch;
            NSMutableArray *core=[NSMutableArray array];
            for(NSDictionary *row in self->_inventory[@"files"])if(startupOnly?sectionStartupPath(row[@"path"]):startupPath(row[@"path"]))[core addObject:row[@"path"]];
            for(NSDictionary *row in [self patchRows:self->_sectionPatch])if((startupOnly?sectionStartupPath(row[@"path"]):startupPath(row[@"path"]))&&![core containsObject:row[@"path"]])[core addObject:row[@"path"]];
            NSString *marker=startupOnly?@"startup-complete.json":@"core-complete.json";
            if(![self installSectionPaths:core progress:progress]||!writeData(encode(@{@"schema":@1,@"manifest_sha256":self->_manifestSHA}),[self->_base URLByAppendingPathComponent:marker]))failure=@"Could not download the shared game files. Check your connection and try again.";
        }
        dispatch_async(dispatch_get_main_queue(),^{self->_preparing=NO;completion(failure==nil,failure);});
    });
}

- (BOOL)repairPending { return regular([_base URLByAppendingPathComponent:@"repair.pending"], @0); }

- (BOOL)scheduleRepair {
    return !_preparing && writeData(NSData.data, [_base URLByAppendingPathComponent:@"repair.pending"]);
}

- (BOOL)clearDownloadedAssets {
    // These are the asset-only roots also recognized by StartupSaveInspection.
    for (NSString *name in @[@"original-startup-ui-v1", @"ios-scout-art-1", @"ios-v8-en-1"]) {
        NSURL *item = [_resources URLByAppendingPathComponent:name isDirectory:YES];
        if (![item.URLByResolvingSymlinksInPath.path isEqual:item.URLByStandardizingPath.path]) return NO;
        if ([files() fileExistsAtPath:item.path] && ![files() removeItemAtURL:item error:nil]) return NO;
    }
    return YES;
}

- (NSData *)fetch:(NSString *)name limit:(NSUInteger)limit {
    NSURL *url = [_origin URLByAppendingPathComponent:name];
    dispatch_semaphore_t signal = dispatch_semaphore_create(0);
    __block NSData *data;
    NSURLSessionDownloadTask *task = [_session downloadTaskWithURL:url
        completionHandler:^(NSURL *location, NSURLResponse *response, NSError *error) {
        if (!error && location && [response isKindOfClass:NSHTTPURLResponse.class] &&
            [(NSHTTPURLResponse *)response statusCode] == 200 && [response.URL isEqual:url]) {
            NSNumber *bytes = [files() attributesOfItemAtPath:location.path error:nil][NSFileSize];
            if (bytes && bytes.unsignedLongLongValue <= limit) {
                // URLSession owns the temporary file only until the callback returns.
                data = [NSData dataWithContentsOfURL:location options:NSDataReadingUncached error:nil];
            }
        }
        dispatch_semaphore_signal(signal);
    }];
    [task resume];
    dispatch_semaphore_wait(signal, DISPATCH_TIME_FOREVER);
    return data;
}

- (BOOL)validIndex:(NSDictionary *)index {
    return [index[@"schema"] isEqual:@1] && [index[@"base_manifest_sha256"] isEqual:_manifestSHA];
}

- (NSArray *)patchRows:(NSData *)data {
    NSDictionary *index = document(data);
    id rows = index[@"files"];
    if (![self validIndex:index] || ![rows isKindOfClass:NSArray.class] || [rows count] > 10000) return nil;
    NSMutableSet *seen = [NSMutableSet set];
    for (id row in rows) {
        if (![row isKindOfClass:NSDictionary.class]) return nil;
        NSString *path = row[@"path"];
        if (!assetPath(path) || [seen containsObject:path] || !hashName(row[@"sha256"]) ||
            !number(row[@"bytes"], objectLimit)) return nil;
        [seen addObject:path];
    }
    return rows;
}

- (NSDictionary *)pathsForPatch:(NSData *)data {
    NSArray *rows = [self patchRows:data];
    if (!rows) return nil;
    NSURL *release = [_patch URLByAppendingPathComponent:digest(data) isDirectory:YES];
    NSMutableDictionary *paths = [NSMutableDictionary dictionary];
    for (NSDictionary *row in rows) {
        NSURL *file = [release URLByAppendingPathComponent:row[@"path"]];
        if (!regular(file, row[@"bytes"])) return nil;
        paths[row[@"path"]] = file.path;
    }
    return paths;
}

- (NSDictionary *)installedPatchPaths {
    return [self pathsForPatch:[NSData dataWithContentsOfURL:[_patch URLByAppendingPathComponent:@"current.json"]]];
}

- (NSString *)pathForPatchedAsset:(NSString *)path {
    NSString *prefix = [NSBundle.mainBundle.bundlePath stringByAppendingString:@"/"];
    if ([path hasPrefix:prefix]) path = [path substringFromIndex:prefix.length];
    else if ([path hasPrefix:@"/"]) return nil;
    if (![path hasPrefix:@"en/"]) path = [@"en/" stringByAppendingString:path];
    @synchronized (self) { return _paths[path]; }
}

static void report(void (^progress)(NSDictionary *), NSUInteger done, NSUInteger count,
                   unsigned long long bytes, unsigned long long total) {
    if (!progress || !count || !total) return;
    NSDictionary *value = @{@"downloaded_files":@(done), @"total_download_files":@(count),
        @"downloaded_bytes":@(bytes), @"total_download_bytes":@(total)};
    dispatch_async(dispatch_get_main_queue(), ^{ progress(value); });
}

static BOOL startupPath(NSString *path) {
    // InitializeScene reads the masters and shared UI before Name Entry.
    for (NSString *prefix in @[@"en/data/", @"en/fonts/", @"en/ui/", @"en/images/title/",
                               @"en/images/bne/", @"en/images/wfs/",
                               @"en/ss/others/common/"])
        if ([path hasPrefix:prefix]) return YES;
    return [path isEqual:@"en/sound/se_system.ckb"] || [path isEqual:@"en/sound/se_preload.ckb"] || [path isEqual:@"en/sound/se_titlecall.ckb"];
}

static BOOL sectionStartupPath(NSString *path) {
    // Name Entry needs root masters and its original UI, not enemy partitions,
    // battle animations, or every feature's screen resources.
    if([path hasPrefix:@"en/data/"]&&path.pathComponents.count==3)return YES;
    for(NSString *prefix in @[@"en/fonts/",@"en/ui/title/",@"en/ui/download/",@"en/ui/tips/",
      @"en/ui/name_input/",@"en/ui/common/",@"en/ui/common_atlas_s/",@"en/ui/support/",@"en/ui/policy/",
      @"en/images/title/",@"en/images/bne/",@"en/images/wfs/",@"en/ss/others/common/touch_guide_s/"])
        if([path hasPrefix:prefix])return YES;
    return [path isEqual:@"en/sound/se_system.ckb"]||[path isEqual:@"en/sound/se_preload.ckb"]||[path isEqual:@"en/sound/se_titlecall.ckb"];
}

- (NSArray *)pendingBasePacks:(NSData *)data startupRows:(NSMutableIndexSet *)startupRows
                 selectedRows:(NSIndexSet *)selectedRows {
    if (![digest(data) isEqual:_baseSHA]) return nil;
    NSDictionary *index = document(data);
    NSArray *packs = index[@"packs"], *rows = _inventory[@"files"];
    if (![self validIndex:index] || ![packs isKindOfClass:NSArray.class] || !packs.count) return nil;
    NSMutableArray *pending = [NSMutableArray array];
    NSUInteger next = 0;
    for (NSDictionary *pack in packs) {
        if (![pack isKindOfClass:NSDictionary.class] || !number(pack[@"first"], rows.count) ||
            !number(pack[@"count"], rows.count - next) || !number(pack[@"bytes"], objectLimit) ||
            !hashName(pack[@"sha256"]) || [pack[@"first"] unsignedIntegerValue] != next ||
            ![pack[@"count"] unsignedIntegerValue]) return nil;
        NSRange range = NSMakeRange(next, [pack[@"count"] unsignedIntegerValue]);
        NSUInteger end = NSMaxRange(range);
        NSURL *mark = [_base URLByAppendingPathComponent:[@"packs/" stringByAppendingString:pack[@"sha256"]]];
        BOOL ready = !selectedRows && regular(mark, @0);
        BOOL needed = selectedRows ? [selectedRows intersectsIndexesInRange:range] : startupRows == nil;
        unsigned long long size = 0;
        for (; next < end; ++next) @autoreleasepool {
            NSDictionary *row = rows[next];
            if (!assetPath(row[@"path"]) || !hashName(row[@"sha256"]) || !number(row[@"bytes"], objectLimit)) return nil;
            size += [row[@"bytes"] unsignedLongLongValue];
            if (!selectedRows && !needed && startupPath(row[@"path"])) needed = YES;
            if (ready && !regular([_base URLByAppendingPathComponent:row[@"path"]], row[@"bytes"])) ready = NO;
        }
        if (size != [pack[@"bytes"] unsignedLongLongValue]) return nil;
        if (needed) {
            [startupRows addIndexesInRange:range];
            if (!ready) [pending addObject:pack];
        }
    }
    return next == rows.count ? pending : nil;
}

- (BOOL)installPack:(NSDictionary *)pack {
    NSString *hash = pack[@"sha256"];
    NSUInteger size = [pack[@"bytes"] unsignedIntegerValue];
    NSData *data = [self fetch:[@"packs/" stringByAppendingString:hash] limit:size];
    if (data.length != size || ![digest(data) isEqual:hash]) return NO;
    NSUInteger first = [pack[@"first"] unsignedIntegerValue], count = [pack[@"count"] unsignedIntegerValue];
    NSArray *rows = _inventory[@"files"];
    NSUInteger offset = 0;
    for (NSUInteger i = first; i < first + count; ++i) @autoreleasepool {
        NSDictionary *row = rows[i];
        NSUInteger length = [row[@"bytes"] unsignedIntegerValue];
        NSData *file = [data subdataWithRange:NSMakeRange(offset, length)];
        NSURL *path = [_base URLByAppendingPathComponent:row[@"path"]];
        if (![digest(file) isEqual:row[@"sha256"]] || !writeData(file, path)) return NO;
        offset += length;
    }
    NSURL *mark = [_base URLByAppendingPathComponent:[@"packs/" stringByAppendingString:hash]];
    return writeData(NSData.data, mark);
}

#include "SAOResourcePackTransfer.inc"

- (BOOL)installBase:(NSData *)index startupRows:(NSMutableIndexSet *)startupRows selectedRows:(NSIndexSet *)selectedRows
           progress:(void (^)(NSDictionary *))progress {
    NSArray *pending = [self pendingBasePacks:index startupRows:startupRows selectedRows:selectedRows];
    if (!pending || !makeDirectory(_base)) return NO;
    unsigned long long total = 0, bytes = 0;
    NSUInteger count = 0, done = 0;
    NSMutableArray *plan = [NSMutableArray arrayWithCapacity:pending.count];
    for (NSDictionary *pack in pending) @autoreleasepool {
        NSArray *missing = [self missingBaseFilesForPack:pack selectedRows:selectedRows];
        unsigned long long size = 0;
        for (NSDictionary *entry in missing) size += [entry[@"row"][@"bytes"] unsignedLongLongValue];
        NSRange range = NSMakeRange([pack[@"first"] unsignedIntegerValue], [pack[@"count"] unsignedIntegerValue]);
        BOOL completePack = !selectedRows || [selectedRows countOfIndexesInRange:range] == range.length;
        [plan addObject:@{@"pack":pack, @"missing":missing, @"bytes":@(size), @"complete_pack":@(completePack)}];
        count += missing.count;
        total += size;
    }
    [_resources setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
    report(progress, done, count, bytes, total);
    for (NSDictionary *entry in plan) @autoreleasepool {
        NSDictionary *pack = entry[@"pack"];
        NSArray *missing = entry[@"missing"];
        BOOL completePack = [entry[@"complete_pack"] boolValue];
        if (missing.count == [pack[@"count"] unsignedIntegerValue]) {
            if (![self installPack:pack]) return NO;
        } else if (![self installMissingBaseFiles:missing pack:pack completePack:completePack] &&
                   (!completePack || ![self installPack:pack])) {
            return NO;
        }
        bytes += [entry[@"bytes"] unsignedLongLongValue];
        done += missing.count;
        if (missing.count) report(progress, done, count, bytes, total);
    }
    if (selectedRows) return selectedRows.count > 0;
    if (startupRows) return startupRows.count > 0;
    NSData *receipt = encode(@{@"manifest_sha256":_manifestSHA, @"files":@([_inventory[@"files"] count]),
        @"bytes":_inventory[@"total_bytes"]});
    return writeData(receipt, [_base URLByAppendingPathComponent:@"complete.json"]);
}

- (BOOL)hasVerifiedStarterPlan { return _verifiedStarterRows.count > 0; }

- (void)prepareTutorialStarterWithProgress:(void (^)(NSDictionary *))progress
                                completion:(void (^)(NSIndexSet *, NSString *))completion {
    if (_preparing) { completion(nil, @"A resource download is already running."); return; }
    NSIndexSet *selection = _verifiedStarterRows;
    if (!selection.count || [self repairPending]) {
        completion(nil, @"The verified tutorial asset list is unavailable.");
        return;
    }
    _preparing = YES;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSData *base = [self baseIndexData];
        BOOL ready = [self installBase:base startupRows:nil selectedRows:selection progress:progress];
        dispatch_async(dispatch_get_main_queue(), ^{
            self->_preparing = NO;
            completion(ready ? selection : nil, ready ? nil :
                @"Could not download the tutorial files. Check your connection and available storage.");
        });
    });
}

- (void)prepareStartupWithProgress:(void (^)(NSDictionary *))progress
                       completion:(void (^)(NSIndexSet *, NSString *))completion {
    if([self sectionDownloadsEnabled]){
        [self prepareSectionCoreWithProgress:progress startupOnly:YES completion:^(BOOL ready,NSString *error){
            completion(ready?[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(0,[self->_inventory[@"files"]count])]:nil,error);
        }];return;
    }
    if (_preparing) { completion(nil, @"A resource download is already running."); return; }
    _preparing = YES;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSMutableIndexSet *rows = [NSMutableIndexSet indexSet];
        NSData *base = [self baseIndexData];
        BOOL ready = [self installBase:base startupRows:rows selectedRows:nil progress:progress];
        dispatch_async(dispatch_get_main_queue(), ^{
            self->_preparing = NO;
            completion(ready ? [rows copy] : nil, ready ? nil :
                @"Could not download the startup files. Check your connection and available storage.");
        });
    });
}

- (BOOL)installPatch:(NSData *)data progress:(void (^)(NSDictionary *))progress {
    NSArray *rows = [self patchRows:data];
    if (!rows) return NO;
    NSURL *current = [_patch URLByAppendingPathComponent:@"current.json"];
    if (!rows.count && ![files() fileExistsAtPath:current.path]) return YES;
    NSString *version = digest(data);
    if ([data isEqual:[NSData dataWithContentsOfURL:current]] && [self pathsForPatch:data]) return YES;
    NSURL *release = [_patch URLByAppendingPathComponent:version isDirectory:YES];
    NSMutableArray *missing = [NSMutableArray array];
    unsigned long long total = 0, bytes = 0;
    for (NSDictionary *row in rows) @autoreleasepool {
        NSURL *target = [release URLByAppendingPathComponent:row[@"path"]];
        if (regular(target, row[@"bytes"]) &&
            [digest([NSData dataWithContentsOfURL:target options:NSDataReadingMappedIfSafe error:nil]) isEqual:row[@"sha256"]]) continue;
        NSURL *object = [_patch URLByAppendingPathComponent:[@"objects/" stringByAppendingString:row[@"sha256"]]];
        if (!regular(object, row[@"bytes"]) ||
            ![digest([NSData dataWithContentsOfURL:object options:NSDataReadingMappedIfSafe error:nil]) isEqual:row[@"sha256"]]) {
            [missing addObject:row];
            total += [row[@"bytes"] unsignedLongLongValue];
        }
    }
    NSUInteger done = 0;
    report(progress, done, missing.count, bytes, total);
    for (NSDictionary *row in missing) @autoreleasepool {
        NSString *hash = row[@"sha256"];
        NSUInteger length = [row[@"bytes"] unsignedIntegerValue];
        NSURL *object = [_patch URLByAppendingPathComponent:[@"objects/" stringByAppendingString:hash]];
        if (!regular(object, row[@"bytes"]) ||
            ![digest([NSData dataWithContentsOfURL:object options:NSDataReadingMappedIfSafe error:nil]) isEqual:hash]) {
            NSData *value = [self fetch:[@"objects/" stringByAppendingString:hash] limit:length];
            if (value.length != length || ![digest(value) isEqual:hash] || !writeData(value, object)) return NO;
        }
        bytes += length;
        report(progress, ++done, missing.count, bytes, total);
    }
    for (NSDictionary *row in rows) @autoreleasepool {
        NSURL *target = [release URLByAppendingPathComponent:row[@"path"]];
        if (regular(target, row[@"bytes"]) &&
            [digest([NSData dataWithContentsOfURL:target options:NSDataReadingMappedIfSafe error:nil]) isEqual:row[@"sha256"]]) continue;
        NSURL *object = [_patch URLByAppendingPathComponent:[@"objects/" stringByAppendingString:row[@"sha256"]]];
        if (!makeDirectory(target.URLByDeletingLastPathComponent)) return NO;
        if ([files() fileExistsAtPath:target.path] && ![files() removeItemAtURL:target error:nil]) return NO;
        if (![files() linkItemAtURL:object toURL:target error:nil]) return NO;
    }
    return [self pathsForPatch:data] && writeData(data, current);
}

- (void)prepareWithProgress:(void (^)(NSDictionary *))progress completion:(void (^)(BOOL, NSString *))completion {
    if([self sectionDownloadsEnabled]){[self prepareSectionCoreWithProgress:progress startupOnly:NO completion:completion];return;}
    if (_preparing) { completion(NO, @"A resource download is already running."); return; }
    _preparing = YES;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSString *failure = nil;
        BOOL repairing = [self repairPending];
        BOOL existing = [self baseReady] && !repairing;
        if (!existing) {
            NSData *base = [self baseIndexData];
            if (![digest(base) isEqual:self->_baseSHA]) {
                failure = @"Could not reach the game file server. Check your connection and try again.";
            } else if (repairing && ![self clearDownloadedAssets]) {
                failure = @"Could not clear the downloaded game files.";
            } else if (![self installBase:base startupRows:nil selectedRows:nil progress:progress]) {
                failure = @"Could not download the game files. Check your connection and available storage.";
            }
        }
        if (!failure) {
            NSData *patch = [self fetch:@"patch.json" limit:4 * 1024 * 1024];
            if (patch && ![self installPatch:patch progress:progress])
                NSLog(@"[SAOMD] Resource patch deferred; active assets are unchanged");
            NSDictionary *paths = [self installedPatchPaths];
            @synchronized (self) { self->_paths = paths; }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            self->_preparing = NO;
            completion(failure == nil, failure);
        });
    });
}
@end
