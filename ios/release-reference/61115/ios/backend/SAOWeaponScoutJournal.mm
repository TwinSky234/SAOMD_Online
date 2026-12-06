#import "SAOWeaponScoutJournal.h"
#import <CommonCrypto/CommonDigest.h>
#import <TargetConditionals.h>
#include "../native/ArchivedWeaponCatalog.hpp"
#include "../native/WeaponStepQuote.hpp"
#include <algorithm>
#include <stdexcept>
#include <cerrno>
#include <cstdlib>
namespace {
void require(bool ok){if(!ok)throw std::invalid_argument("Weapon Scout recovery unavailable");}
bool matches(id value,NSString *pattern){return [value isKindOfClass:NSString.class]&&[value rangeOfString:pattern options:NSRegularExpressionSearch].location!=NSNotFound;}
bool uuid(id value){return matches(value,@"^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$");}
bool digest(id value){return matches(value,@"^[a-f0-9]{64}$");}
void keys(id value,NSArray *expected){require([value isKindOfClass:NSDictionary.class]&&[[NSSet setWithArray:[value allKeys]]isEqual:[NSSet setWithArray:expected]]);}
long long integer(id n,long long low,long long high){require([n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&[n doubleValue]>=low&&[n doubleValue]<=high&&[n doubleValue]==[n longLongValue]);return [n longLongValue];}
bool boolean(id n){return [n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)==CFBooleanGetTypeID();}
void nativeOwner(id value){require(matches(value,@"^[1-9][0-9]{0,19}$"));errno=0;char *end=nullptr;auto n=std::strtoull([value UTF8String],&end,10);require(errno!=ERANGE&&n&&end&&!*end);}
NSString *hash(NSDictionary *value){NSData *data=[NSJSONSerialization dataWithJSONObject:value options:NSJSONWritingSortedKeys error:nil];require(data&&data.length<=2097152);unsigned char out[32];CC_SHA256(data.bytes,(CC_LONG)data.length,out);NSMutableString *s=[NSMutableString string];for(unsigned i=0;i<32;++i)[s appendFormat:@"%02x",out[i]];return s;}
NSError *failure(){return [NSError errorWithDomain:@"org.saomd.weapon-scout-recovery" code:1 userInfo:@{NSLocalizedDescriptionKey:@"Weapon delivery is pending; saved account and equipment preserved"}];}
void equipment(id rows,NSInteger capacity){require([rows isKindOfClass:NSArray.class]&&[rows count]<=capacity);long long last=0;
 for(id row in rows){keys(row,@[@"id",@"master_equipment_id",@"level",@"favorite"]);last=integer(row[@"id"],last+1,INT32_MAX);integer(row[@"master_equipment_id"],1,INT32_MAX);integer(row[@"level"],1,1000);require(boolean(row[@"favorite"]));}}
const saomd::ArchivedWeaponRotation *rotationForRequest(NSDictionary *request){
 id digest=request[@"catalog_digest"];
 if(![digest isKindOfClass:NSString.class])return nullptr;
 const char *value=[digest UTF8String];
 return value?saomd::archivedWeaponRotation(std::string_view(value)):nullptr;
}
void request(NSDictionary *r){
 BOOL tutorial=[r[@"mode"]isEqual:@"tutorial-equipment-v1"];
 auto rotation=rotationForRequest(r);
 auto step=saomd::validatedWeaponStep(r[@"step_up"],rotation);
 require((rotation&&rotation->stepCount)?step!=nullptr:r[@"step_up"]==nil);
 NSMutableArray *expected=[@[@"version",@"build",@"request_key",@"catalog_digest",@"count",@"expected_balance",@"native_owner",@"formation_digest",@"character_digest",@"equipment_capacity",@"equipment"]mutableCopy];
 if(tutorial)[expected addObject:@"mode"];
 if(step)[expected addObject:@"step_up"];
 keys(r,expected);
 integer(r[@"version"],1,1);integer(r[@"build"],555,555);require(uuid(r[@"request_key"]));
 require([r[@"catalog_digest"]isEqual:[NSString stringWithUTF8String:saomd::ArchivedWeaponCatalogueDigest]]||(!tutorial&&rotationForRequest(r)));
 auto count=integer(r[@"count"],step?11:1,tutorial?1:11);require(count==1||count==11);
 integer(r[@"expected_balance"],tutorial?0:step?step->cost:(count==1?15:150),INT32_MAX);
 nativeOwner(r[@"native_owner"]);require(digest(r[@"formation_digest"])&&digest(r[@"character_digest"]));
 auto capacity=integer(r[@"equipment_capacity"],1,10000);equipment(r[@"equipment"],capacity);require([r[@"equipment"]count]+count<=capacity);
}
NSDictionary *before(NSDictionary *r){return @{@"native_owner":r[@"native_owner"],@"wallet":r[@"expected_balance"],@"equipment_capacity":r[@"equipment_capacity"],@"formation_digest":r[@"formation_digest"],@"character_digest":r[@"character_digest"],@"equipment":r[@"equipment"]};}
void witness(NSDictionary *w){keys(w,@[@"native_owner",@"wallet",@"equipment_capacity",@"formation_digest",@"character_digest",@"equipment"]);nativeOwner(w[@"native_owner"]);integer(w[@"wallet"],0,INT32_MAX);require(digest(w[@"formation_digest"])&&digest(w[@"character_digest"]));equipment(w[@"equipment"],integer(w[@"equipment_capacity"],1,10000));}
NSDictionary *after(NSDictionary *r,NSDictionary *receipt,NSString *owner){
 request(r);require(uuid(owner));
 auto rotation=rotationForRequest(r);
 auto step=saomd::validatedWeaponStep(r[@"step_up"],rotation);
 NSArray *fields=@[@"version",@"build",@"scope",@"owner",@"request_key",@"draw_id",@"catalog_digest",@"request_fingerprint",@"count",@"cost",@"balance",@"results",@"expected_native_digest"];
 if(step)fields=[fields arrayByAddingObject:@"step_up"];
 keys(receipt,fields);
 require(!step||[receipt[@"step_up"]isEqual:r[@"step_up"]]);
 integer(receipt[@"version"],1,1);integer(receipt[@"build"],555,555);
 require([receipt[@"scope"]isEqual:@"registered-weapon-scout-receipt"]&&[receipt[@"owner"]isEqual:owner]&&uuid(receipt[@"draw_id"])&&
  [receipt[@"request_key"]isEqual:r[@"request_key"]]&&[receipt[@"catalog_digest"]isEqual:r[@"catalog_digest"]]&&[receipt[@"request_fingerprint"]isEqual:hash(r)]);
 auto count=integer(receipt[@"count"],[r[@"count"]longLongValue],[r[@"count"]longLongValue]);
 auto expectedCost=[r[@"mode"]isEqual:@"tutorial-equipment-v1"]?0:step?step->cost:(count==1?15:150);
 auto cost=integer(receipt[@"cost"],expectedCost,expectedCost),wallet=integer(receipt[@"balance"],0,INT32_MAX);
 require([r[@"expected_balance"]longLongValue]-cost==wallet&&[receipt[@"results"]isKindOfClass:NSArray.class]&&[receipt[@"results"]count]==count);
 NSMutableArray *rows=[r[@"equipment"]mutableCopy];long long last=[rows.lastObject[@"id"]longLongValue];bool first=true;
 unsigned position=0,r4Count=0;
 for(id row in receipt[@"results"]){keys(row,@[@"native_id",@"master_equipment_id",@"rarity",@"level",@"favorite"]);
  auto id=integer(row[@"native_id"],last+1,first?INT32_MAX:last+1);first=false;last=id;
  auto master=integer(row[@"master_equipment_id"],1,INT32_MAX),rarity=integer(row[@"rarity"],2,4);
  require(saomd::archivedWeaponMatches(static_cast<std::uint32_t>(master),static_cast<std::uint32_t>(rarity),rotation));
  if(rarity==4)++r4Count;
  if(step&&position>=count-step->guaranteedCount){
   require(rarity==4);
   if(step->guaranteedEquipmentCount){
    const auto *first=step->guaranteedEquipmentIds,*last=first+step->guaranteedEquipmentCount;
    require(std::find(first,last,master)!=last);
   }
  }
  ++position;
  integer(row[@"level"],1,1);require(boolean(row[@"favorite"])&&![row[@"favorite"]boolValue]);
  [rows addObject:@{@"id":@(id),@"master_equipment_id":@(master),@"level":@1,@"favorite":@NO}];
 }
 require(!step||!step->maxR4||r4Count<=step->maxR4);
 NSMutableDictionary *w=[before(r)mutableCopy];w[@"wallet"]=@(wallet);w[@"equipment"]=rows;witness(w);
 require([receipt[@"expected_native_digest"]isEqual:hash(w)]);return w;
}
void state(NSDictionary *s,NSString *owner){
 require(uuid(owner));NSString *phase=s[@"phase"];bool pending=[phase isEqual:@"REQUESTED"];
 keys(s,pending?@[@"schema",@"owner",@"phase",@"request"]:@[@"schema",@"owner",@"phase",@"request",@"receipt"]);
 integer(s[@"schema"],1,1);require([s[@"owner"]isEqual:owner]&&[@[@"REQUESTED",@"RECEIPT",@"APPLYING",@"CHECKPOINTED",@"DELIVERED"]containsObject:phase]);request(s[@"request"]);
 if(!pending)after(s[@"request"],s[@"receipt"],owner);
}
NSString *decision(NSDictionary *s,NSDictionary *w){
 witness(w);NSString *phase=s[@"phase"];bool initial=[w isEqual:before(s[@"request"])];
 if([phase isEqual:@"REQUESTED"]){require(initial);return @"request";}
 bool applied=[w isEqual:after(s[@"request"],s[@"receipt"],s[@"owner"])];
 if([phase isEqual:@"RECEIPT"]){require(initial);return @"apply";}
 if([phase isEqual:@"APPLYING"]){require(initial||applied);return applied?@"checkpoint":@"apply";}
 require(applied);return [phase isEqual:@"CHECKPOINTED"]?@"ack":@"done";
}
NSDictionary *freeze(NSDictionary *value){require([value isKindOfClass:NSDictionary.class]&&[NSJSONSerialization isValidJSONObject:value]);NSData *data=[NSJSONSerialization dataWithJSONObject:value options:0 error:nil];require(data.length&&data.length<=2097152);return [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];}
}
NSString *SAOWeaponScoutRequestFingerprint(NSDictionary *r){try{request(r);return hash(r);}catch(...){return nil;}}
NSDictionary *SAOWeaponScoutExpectedWitness(NSDictionary *r,NSDictionary *receipt,NSString *owner){try{return after(r,receipt,owner);}catch(...){return nil;}}
@implementation SAOWeaponScoutJournal {NSURL *_directory,*_file;}
- (instancetype)initWithDirectory:(NSURL *)directory{
 if((self=[super init])){if(!directory.isFileURL)return nil;
  _directory=[[directory.URLByDeletingLastPathComponent.URLByResolvingSymlinksInPath URLByAppendingPathComponent:directory.lastPathComponent isDirectory:YES]URLByStandardizingPath];
  if(![_directory.path isEqual:_directory.URLByResolvingSymlinksInPath.path])return nil;
  _file=[_directory URLByAppendingPathComponent:@"weapon-scout-transaction-v1.json"];
 }return self;
}
- (NSDictionary *)read:(NSString *)owner error:(NSError **)error{
 if(![NSFileManager.defaultManager fileExistsAtPath:_file.path])return nil;
 try{
  require([_directory.path isEqual:_directory.URLByResolvingSymlinksInPath.path]&&[_file.path isEqual:_file.URLByResolvingSymlinksInPath.path]);
  NSDictionary *a=[NSFileManager.defaultManager attributesOfItemAtPath:_file.path error:error];require([a[NSFileType]isEqual:NSFileTypeRegular]&&[a fileSize]<=2097152);
  NSData *data=[NSData dataWithContentsOfURL:_file options:0 error:error];require(data&&data.length>=2&&data.length<=2097152);
  NSDictionary *s=[NSJSONSerialization JSONObjectWithData:data options:0 error:error];require([s isKindOfClass:NSDictionary.class]);state(s,owner);return s;
 }catch(...){if(error)*error=failure();return nil;}
}
- (BOOL)write:(NSDictionary *)s error:(NSError **)error{
 try{
  state(s,s[@"owner"]);require([_directory.path isEqual:_directory.URLByResolvingSymlinksInPath.path]&&[_file.path isEqual:_file.URLByResolvingSymlinksInPath.path]);
  NSDictionary *a=[NSFileManager.defaultManager attributesOfItemAtPath:_file.path error:nil];require(!a||[a[NSFileType]isEqual:NSFileTypeRegular]);
  require([NSFileManager.defaultManager createDirectoryAtURL:_directory withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700}error:error]);
  NSData *data=[NSJSONSerialization dataWithJSONObject:s options:NSJSONWritingSortedKeys error:error];require(data&&data.length<=2097152);
  NSDataWritingOptions options=NSDataWritingAtomic;
#if TARGET_OS_IPHONE
  options|=NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication;
#endif
  require([data writeToURL:_file options:options error:error]);require([NSFileManager.defaultManager setAttributes:@{NSFilePosixPermissions:@0600}ofItemAtPath:_file.path error:error]);
  [_file setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];require([[self read:s[@"owner"]error:error]isEqual:s]);return YES;
 }catch(...){if(error)*error=failure();return NO;}
}
- (NSDictionary *)snapshotForOwner:(NSString *)owner error:(NSError **)error{@synchronized(SAOWeaponScoutJournal.class){return [self read:owner error:error];}}
- (NSDictionary *)prepareRequest:(NSDictionary *)r owner:(NSString *)owner error:(NSError **)error{@synchronized(SAOWeaponScoutJournal.class){try{
 r=freeze(r);request(r);require(uuid(owner));NSError *readError=nil;NSDictionary *old=[self read:owner error:&readError];require(!readError&&(!old||[old[@"phase"]isEqual:@"DELIVERED"]));
 NSDictionary *s=@{@"schema":@1,@"owner":owner,@"phase":@"REQUESTED",@"request":r};if(![self write:s error:error])return nil;return [self read:owner error:error];
 }catch(...){if(error)*error=failure();return nil;}}}
- (BOOL)discardEndedRotation:(NSDictionary *)reply owner:(NSString *)owner error:(NSError **)error{@synchronized(SAOWeaponScoutJournal.class){try{
 auto saved=[self read:owner error:error];auto request=saved[@"request"];
 keys(reply,@[@"scope",@"owner",@"request_key",@"catalog_digest"]);
 require([saved[@"owner"]isEqual:owner]&&[saved[@"phase"]isEqual:@"REQUESTED"]&&rotationForRequest(request)&&
   [reply[@"scope"]isEqual:@"registered-weapon-rotation-ended"]&&[reply[@"owner"]isEqual:owner]&&
   [reply[@"request_key"]isEqual:request[@"request_key"]]&&[reply[@"catalog_digest"]isEqual:request[@"catalog_digest"]]);
 return [NSFileManager.defaultManager removeItemAtURL:_file error:error];
 }catch(...){if(error)*error=failure();return NO;}}}
- (BOOL)recordReceipt:(NSDictionary *)receipt owner:(NSString *)owner requestKey:(NSString *)key error:(NSError **)error{@synchronized(SAOWeaponScoutJournal.class){try{
 receipt=freeze(receipt);NSDictionary *s=[self read:owner error:error];require(s&&[s[@"request"][@"request_key"]isEqual:key]);after(s[@"request"],receipt,owner);
 if(s[@"receipt"]){require([s[@"receipt"]isEqual:receipt]);return YES;}
 require([s[@"phase"]isEqual:@"REQUESTED"]);NSMutableDictionary *next=[s mutableCopy];next[@"phase"]=@"RECEIPT";next[@"receipt"]=receipt;return [self write:next error:error];
 }catch(...){if(error)*error=failure();return NO;}}}
- (NSString *)decisionForOwner:(NSString *)owner requestKey:(NSString *)key witness:(NSDictionary *)w error:(NSError **)error{@synchronized(SAOWeaponScoutJournal.class){try{
 NSDictionary *s=[self read:owner error:error];require(s&&[s[@"request"][@"request_key"]isEqual:key]);return decision(s,w);
 }catch(...){if(error)*error=failure();return nil;}}}
- (BOOL)beginApplyingOwner:(NSString *)owner requestKey:(NSString *)key witness:(NSDictionary *)w error:(NSError **)error{@synchronized(SAOWeaponScoutJournal.class){try{
 NSDictionary *s=[self read:owner error:error];require(s&&[s[@"request"][@"request_key"]isEqual:key]&&[decision(s,w)isEqual:@"apply"]);
 NSMutableDictionary *next=[s mutableCopy];next[@"phase"]=@"APPLYING";return [self write:next error:error];
 }catch(...){if(error)*error=failure();return NO;}}}
- (BOOL)markCheckpointedOwner:(NSString *)owner requestKey:(NSString *)key witness:(NSDictionary *)w error:(NSError **)error{@synchronized(SAOWeaponScoutJournal.class){try{
 NSDictionary *s=[self read:owner error:error];require(s&&[s[@"request"][@"request_key"]isEqual:key]);NSString *d=decision(s,w);require([d isEqual:@"checkpoint"]||[d isEqual:@"ack"]);
 NSMutableDictionary *next=[s mutableCopy];next[@"phase"]=@"CHECKPOINTED";return [self write:next error:error];
 }catch(...){if(error)*error=failure();return NO;}}}
- (BOOL)recordAcknowledgement:(NSDictionary *)ack owner:(NSString *)owner requestKey:(NSString *)key witness:(NSDictionary *)w error:(NSError **)error{@synchronized(SAOWeaponScoutJournal.class){try{
 ack=freeze(ack);keys(ack,@[@"version",@"build",@"scope",@"owner",@"request_key",@"draw_id",@"acknowledged"]);
 integer(ack[@"version"],1,1);integer(ack[@"build"],555,555);require([ack[@"scope"]isEqual:@"registered-weapon-scout-ack"]&&[ack[@"owner"]isEqual:owner]&&[ack[@"request_key"]isEqual:key]&&boolean(ack[@"acknowledged"])&&[ack[@"acknowledged"]boolValue]);
 NSDictionary *s=[self read:owner error:error];require(s&&[s[@"request"][@"request_key"]isEqual:key]&&[s[@"receipt"][@"draw_id"]isEqual:ack[@"draw_id"]]);NSString *d=decision(s,w);require([d isEqual:@"ack"]||[d isEqual:@"done"]);
 NSMutableDictionary *next=[s mutableCopy];next[@"phase"]=@"DELIVERED";return [self write:next error:error];
 }catch(...){if(error)*error=failure();return NO;}}}
@end
