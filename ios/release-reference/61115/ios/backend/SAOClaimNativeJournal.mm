#import "SAOClaimNativeJournal.h"
#import <CommonCrypto/CommonDigest.h>
#import <TargetConditionals.h>
#include "../native/ClaimData.hpp"
#include <stdexcept>
namespace {
void need(bool value){if(!value)throw std::invalid_argument("Native claim intent unavailable");}
bool uuid(id text){return [text isKindOfClass:NSString.class]&&[text rangeOfString:@"^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$" options:NSRegularExpressionSearch].location!=NSNotFound;}
NSString *sha(NSData *bytes){unsigned char digest[CC_SHA256_DIGEST_LENGTH];CC_SHA256(bytes.bytes,(CC_LONG)bytes.length,digest);NSMutableString *text=[NSMutableString string];for(auto n:digest)[text appendFormat:@"%02x",n];return text;}
NSError *pending(){return [NSError errorWithDomain:@"org.saomd.claim-native-recovery" code:1 userInfo:@{NSLocalizedDescriptionKey:@"Claim delivery requires reconciliation; repeated native reward application is blocked"}];}
void validate(NSDictionary *r){
 need([r isKindOfClass:NSDictionary.class]&&r.count==10&&[r[@"schema"]isEqual:@1]&&[r[@"scope"]isEqual:@"build609-native-claim-intent"]&&uuid(r[@"owner"])&&uuid(r[@"request_key"]));
 need([@[@"normal",@"daily",@"gifts"]containsObject:r[@"kind"]]&&[r[@"receipt"]isKindOfClass:NSDictionary.class]&&[r[@"receipt"][@"player_id"]isEqual:r[@"owner"]]&&[r[@"receipt"][@"ios_request_key"]isEqual:r[@"request_key"]]);
 need([r[@"all"]isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)r[@"all"])==CFBooleanGetTypeID());
 auto before=SAOClaimWitness(r[@"before"]),after=SAOClaimExpectedWitness(r[@"receipt"],r[@"kind"],r[@"selection"],[r[@"all"]boolValue],before);
 need([before isEqual:r[@"before"]]&&[after isEqual:r[@"expected"]]&&![before isEqual:after]);
}
}
@implementation SAOClaimNativeJournal {NSURL *_directory;}
- (instancetype)initWithDirectory:(NSURL *)directory{if((self=[super init])){if(!directory.isFileURL)return nil;_directory=[directory copy];}return self;}
- (NSURL *)fileOwner:(NSString *)owner key:(NSString *)key{need(uuid(owner)&&uuid(key));return [_directory URLByAppendingPathComponent:[NSString stringWithFormat:@"%@-%@.plist",owner,key]];}
- (NSDictionary *)readOwner:(NSString *)owner key:(NSString *)key error:(NSError **)error{
 try{
  NSURL *file=[self fileOwner:owner key:key];need([_directory.URLByResolvingSymlinksInPath.path isEqual:_directory.URLByStandardizingPath.path]);
  NSError *readError=nil;NSDictionary *attributes=[NSFileManager.defaultManager attributesOfItemAtPath:file.path error:&readError];
  if(!attributes){if([readError.domain isEqual:NSCocoaErrorDomain]&&(readError.code==NSFileNoSuchFileError||readError.code==NSFileReadNoSuchFileError))return nil;need(false);}
  need([attributes[NSFileType]isEqual:NSFileTypeRegular]&&[attributes fileSize]<=8388608);
  NSData *bytes=[NSData dataWithContentsOfURL:file options:0 error:&readError];need(bytes&&bytes.length<=8388608);
  NSDictionary *envelope=[NSPropertyListSerialization propertyListWithData:bytes options:NSPropertyListImmutable format:nil error:&readError];
  need([envelope isKindOfClass:NSDictionary.class]&&envelope.count==2&&[envelope[@"payload"]isKindOfClass:NSData.class]&&[sha(envelope[@"payload"])isEqual:envelope[@"sha256"]]);
  NSDictionary *record=[NSJSONSerialization JSONObjectWithData:envelope[@"payload"] options:0 error:&readError];validate(record);
  need([record[@"owner"]isEqual:owner]&&[record[@"request_key"]isEqual:key]);return record;
 }catch(...){if(error)*error=pending();return nil;}
}
- (NSDictionary *)prepareOwner:(NSString *)owner key:(NSString *)key kind:(NSString *)kind selection:(NSArray *)selection all:(BOOL)all receipt:(NSDictionary *)receipt before:(NSDictionary *)before error:(NSError **)error{
 @synchronized(SAOClaimNativeJournal.class){try{
  NSError *readError=nil;NSDictionary *old=[self readOwner:owner key:key error:&readError];need(!readError);
  if(old){
   NSMutableDictionary *saved=[old[@"receipt"] mutableCopy],*incoming=[receipt mutableCopy];
   [saved removeObjectForKey:@"replayed"];[incoming removeObjectForKey:@"replayed"];
   need([old[@"kind"]isEqual:kind]&&[old[@"selection"]isEqual:selection]&&[old[@"all"]isEqual:@(all)]&&[saved isEqual:incoming]);
   return old;
  }
  auto canonical=SAOClaimWitness(before),expected=SAOClaimExpectedWitness(receipt,kind,selection,all,canonical);
  NSDictionary *record=@{@"schema":@1,@"scope":@"build609-native-claim-intent",@"owner":owner,@"request_key":key,@"kind":kind,@"selection":selection,@"all":@(all),@"receipt":receipt,@"before":canonical,@"expected":expected};validate(record);
  NSData *payload=[NSJSONSerialization dataWithJSONObject:record options:NSJSONWritingSortedKeys error:&readError];need(payload&&payload.length<=4194304);
  NSData *bytes=[NSPropertyListSerialization dataWithPropertyList:@{@"payload":payload,@"sha256":sha(payload)} format:NSPropertyListBinaryFormat_v1_0 options:0 error:&readError];need(bytes);
  auto fm=NSFileManager.defaultManager;need([fm createDirectoryAtURL:_directory withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:&readError]);
  need([_directory.URLByResolvingSymlinksInPath.path isEqual:_directory.URLByStandardizingPath.path]);
  NSURL *temporary=[_directory URLByAppendingPathComponent:[@"pending-" stringByAppendingString:NSUUID.UUID.UUIDString]];
  BOOL ok=[bytes writeToURL:temporary options:NSDataWritingWithoutOverwriting error:&readError];
  if(ok)ok=[fm setAttributes:@{NSFilePosixPermissions:@0600} ofItemAtPath:temporary.path error:&readError];
#if TARGET_OS_IPHONE
  if(ok)ok=[fm setAttributes:@{NSFileProtectionKey:NSFileProtectionCompleteUntilFirstUserAuthentication} ofItemAtPath:temporary.path error:&readError];
#endif
  if(ok)ok=[fm moveItemAtURL:temporary toURL:[self fileOwner:owner key:key] error:&readError];
  if(!ok){[fm removeItemAtURL:temporary error:nil];need(false);}
  NSDictionary *saved=[self readOwner:owner key:key error:&readError];need(!readError&&[saved isEqual:record]);return saved;
 }catch(...){if(error)*error=pending();return nil;}}
}
- (NSString *)decision:(NSDictionary *)record observed:(NSDictionary *)observed error:(NSError **)error{
 try{validate(record);auto state=SAOClaimWitness(observed);if([state isEqual:record[@"expected"]])return @"confirm";if([state isEqual:record[@"before"]])return @"apply";need(false);return nil;}
 catch(...){if(error)*error=pending();return nil;}
}
@end
