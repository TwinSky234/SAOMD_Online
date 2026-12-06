#import "SAOFreshOwnedImportJournal.h"
#import "SAOCoopContract.h"
#import <TargetConditionals.h>
namespace {
NSError *invalid(){return [NSError errorWithDomain:@"org.saomd.fresh-owned-import" code:1 userInfo:nil];}
bool canonical(NSURL *url){return [[url.URLByResolvingSymlinksInPath.path stringByStandardizingPath]isEqual:[url.URLByStandardizingPath.path stringByStandardizingPath]];}
bool uuid(id value){return [value isKindOfClass:NSString.class]&&[value rangeOfString:@"^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$" options:NSRegularExpressionSearch].location!=NSNotFound;}
bool valid(id r){
 if(![r isKindOfClass:NSDictionary.class]||[r count]!=6||![r[@"schema"]isEqual:@1]||!uuid(r[@"enrollment"])||
  ![@[@"PREPARED",@"IMPORTING",@"DELIVERED"]containsObject:r[@"phase"]]||![r[@"owner"]isKindOfClass:NSDictionary.class]||
  !SAOValidMultiplayerIdentity(r[@"identity"],r[@"owner"])||![r[@"payload"]isKindOfClass:NSDictionary.class])return false;
 NSDictionary *p=r[@"payload"];
 if(p.count!=8||![p[@"user"]isKindOfClass:NSDictionary.class]||![p[@"user"][@"info"]isKindOfClass:NSDictionary.class]||
  ![p[@"user"][@"info"][@"id"]isKindOfClass:NSNumber.class]||[p[@"user"][@"info"][@"id"]longLongValue]!=[r[@"identity"][@"native_user_id"]longLongValue])return false;
 for(NSString *key in @[@"character",@"party",@"extra_party",@"title",@"equipment",@"item",@"function_lock"])if(![p[key]isKindOfClass:NSArray.class])return false;
 return [p[@"character"]count]==1&&[p[@"party"]count]==1;
}
}
@implementation SAOFreshOwnedImportJournal {NSURL *_file;NSDictionary *_record;}
- (instancetype)initWithURL:(NSURL *)file error:(NSError **)error {
 if((self=[super init])){
  if(!file.isFileURL||!canonical(file)){if(error)*error=invalid();return nil;}_file=[file copy];
  if([NSFileManager.defaultManager fileExistsAtPath:file.path]){
   NSDictionary *attributes=[NSFileManager.defaultManager attributesOfItemAtPath:file.path error:error];
   if(![attributes[NSFileType]isEqual:NSFileTypeRegular]||[attributes fileSize]>1048576){if(error)*error=invalid();return nil;}
   NSData *data=[NSData dataWithContentsOfURL:file options:0 error:error];
   id value=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:error]:nil;
   if(!valid(value)){if(error)*error=invalid();return nil;}_record=value;
  }
 }return self;
}
- (BOOL)commit:(NSDictionary *)record error:(NSError **)error {
 NSData *data=[NSJSONSerialization dataWithJSONObject:record options:NSJSONWritingSortedKeys error:error];
 if(!data||data.length>1048576||!canonical(_file))return NO;
 if([NSFileManager.defaultManager fileExistsAtPath:_file.path]){
  NSDictionary *attrs=[NSFileManager.defaultManager attributesOfItemAtPath:_file.path error:error];
  if(![attrs[NSFileType]isEqual:NSFileTypeRegular]||[attrs fileSize]>1048576)return NO;
  NSData *saved=[NSData dataWithContentsOfURL:_file options:0 error:error];
  id actual=saved?[NSJSONSerialization JSONObjectWithData:saved options:0 error:error]:nil;
  if(!_record||![actual isEqual:_record]){if(error)*error=invalid();return NO;}
 }else if(_record){if(error)*error=invalid();return NO;}
 NSURL *parent=_file.URLByDeletingLastPathComponent;
 if(![NSFileManager.defaultManager createDirectoryAtURL:parent withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:error]||!canonical(parent))return NO;
 NSDataWritingOptions options=NSDataWritingAtomic;
#if TARGET_OS_IOS
 options|=NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication;
#endif
 if(![data writeToURL:_file options:options error:error])return NO;
 [NSFileManager.defaultManager setAttributes:@{NSFilePosixPermissions:@0600} ofItemAtPath:_file.path error:nil];
 [_file setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
 _record=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];return YES;
}
- (BOOL)prepareOwner:(NSDictionary *)owner enrollment:(NSString *)enrollment identity:(NSDictionary *)identity payload:(NSDictionary *)payload error:(NSError **)error {
 @synchronized(self){
  NSDictionary *record=@{@"schema":@1,@"phase":@"PREPARED",@"owner":owner?:@{},@"enrollment":enrollment?:@"",@"identity":identity?:@{},@"payload":payload?:@{}};
  if(!valid(record)||![NSJSONSerialization isValidJSONObject:record]){if(error)*error=invalid();return NO;}
  if(_record)return [_record isEqual:record]; // Never replay a consumed initial party.
  return [self commit:record error:error];
 }
}
- (BOOL)transition:(NSString *)from to:(NSString *)to owner:(NSDictionary *)owner enrollment:(NSString *)enrollment error:(NSError **)error {
 @synchronized(self){
  if(![_record[@"owner"]isEqual:owner]||![_record[@"enrollment"]isEqual:enrollment]||![_record[@"phase"]isEqual:from]){if(error)*error=invalid();return NO;}
  NSMutableDictionary *next=[_record mutableCopy];next[@"phase"]=to;return [self commit:next error:error];
 }
}
- (BOOL)beginDeliveryForOwner:(NSDictionary *)owner enrollment:(NSString *)enrollment error:(NSError **)error {return [self transition:@"PREPARED" to:@"IMPORTING" owner:owner enrollment:enrollment error:error];}
- (BOOL)deliveredForOwner:(NSDictionary *)owner enrollment:(NSString *)enrollment error:(NSError **)error {return [self transition:@"IMPORTING" to:@"DELIVERED" owner:owner enrollment:enrollment error:error];}
- (NSString *)phase {@synchronized(self){return [_record[@"phase"]copy];}}
@end
