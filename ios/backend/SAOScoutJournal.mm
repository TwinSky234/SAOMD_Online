#import "SAOScoutJournal.h"
#import <TargetConditionals.h>
#include "../native/ScoutDrawData.hpp"
#include <stdexcept>
namespace {
void require(bool b){if(!b)throw std::invalid_argument("Scout recovery record unavailable");}
bool match(id s,NSString *pattern){return [s isKindOfClass:NSString.class]&&[s rangeOfString:pattern options:NSRegularExpressionSearch].location!=NSNotFound;}
bool uuid(id s){return match(s,@"^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$");}
bool digest(id s){return match(s,@"^[a-f0-9]{64}$");}
long long integer(id n,long long low,long long high){require([n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&
  [n doubleValue]>=low&&[n doubleValue]<=high&&[n doubleValue]==[n longLongValue]);return [n longLongValue];}
void keys(id d,NSArray *allowed){require([d isKindOfClass:NSDictionary.class]);for(id key in d)require([allowed containsObject:key]);}
NSError *failure(){return [NSError errorWithDomain:@"org.saomd.scout-recovery" code:1 userInfo:@{NSLocalizedDescriptionKey:@"Scout delivery is pending; existing account and party preserved"}];}
void profile(NSDictionary *p,NSString *owner,NSArray *native){
  keys(p,@[@"version",@"build",@"scope",@"complete",@"player",@"formation_revision",@"inventory",@"party",@"favorite_character_id",@"id_namespace"]);
  require([p[@"scope"] isEqual:@"registered-owned-profile"]&&[p[@"complete"] isKindOfClass:NSNumber.class]&&
    CFGetTypeID((__bridge CFTypeRef)p[@"complete"])==CFBooleanGetTypeID()&&[p[@"complete"] boolValue]);
  integer(p[@"version"],1,1);integer(p[@"build"],555,555);integer(p[@"formation_revision"],1,INT32_MAX);
  keys(p[@"player"],@[@"id",@"player_code",@"display_name",@"rank",@"rank_exp",@"diamonds"]);
  require([p[@"player"][@"id"] isEqual:owner]);integer(p[@"player"][@"diamonds"],0,INT32_MAX);
  NSArray *rows=p[@"inventory"],*party=p[@"party"];require([rows isKindOfClass:NSArray.class]&&rows.count>0&&rows.count<=10000&&
    [native isKindOfClass:NSArray.class]&&native.count==rows.count&&[party isKindOfClass:NSArray.class]&&party.count>0&&party.count<=3);
  NSMutableDictionary *masters=[NSMutableDictionary dictionary];NSMutableSet *backend=[NSMutableSet set];
  for(id r in rows){keys(r,@[@"character_id",@"backend_owned_id",@"level",@"copies",@"rarity",@"name",@"sprite_image"]);
    integer(r[@"character_id"],1,INT32_MAX);integer(r[@"backend_owned_id"],1,INT32_MAX);integer(r[@"level"],1,1000);integer(r[@"copies"],1,INT32_MAX);integer(r[@"rarity"],1,6);
    require(!masters[r[@"character_id"]]&&![backend containsObject:r[@"backend_owned_id"]]);masters[r[@"character_id"]]=r;[backend addObject:r[@"backend_owned_id"]];}
  NSMutableSet *slots=[NSMutableSet set],*members=[NSMutableSet set],*local=[NSMutableSet set],*mapped=[NSMutableSet set];
  for(id r in party){keys(r,@[@"slot",@"character_id",@"backend_owned_id"]);integer(r[@"slot"],1,3);integer(r[@"character_id"],1,INT32_MAX);
    require(masters[r[@"character_id"]]&&[masters[r[@"character_id"]][@"backend_owned_id"] isEqual:r[@"backend_owned_id"]]&&
      ![slots containsObject:r[@"slot"]]&&![members containsObject:r[@"character_id"]]);[slots addObject:r[@"slot"]];[members addObject:r[@"character_id"]];}
  require([slots containsObject:@1]);id favorite=p[@"favorite_character_id"];require(favorite&&([favorite isEqual:NSNull.null]||masters[favorite]));
  for(id r in native){keys(r,@[@"character_id",@"backend_owned_id",@"native_user_id"]);integer(r[@"character_id"],1,INT32_MAX);integer(r[@"native_user_id"],1,INT32_MAX);
    require(masters[r[@"character_id"]]&&[masters[r[@"character_id"]][@"backend_owned_id"] isEqual:r[@"backend_owned_id"]]&&
      ![mapped containsObject:r[@"character_id"]]&&![local containsObject:r[@"native_user_id"]]);[mapped addObject:r[@"character_id"]];[local addObject:r[@"native_user_id"]];}
}
void selection(NSDictionary *s){
  keys(s,@[@"owner",@"client_id",@"catalog_digest",@"cost",@"count",@"pool"]);require(uuid(s[@"owner"])&&digest(s[@"catalog_digest"]));
  integer(s[@"client_id"],1,INT32_MAX);integer(s[@"cost"],1,INT32_MAX);auto count=integer(s[@"count"],1,11);require(count==1||count==11);
  id pool=s[@"pool"];require([pool isKindOfClass:NSArray.class]&&[pool count]>0&&[pool count]<=4096);NSMutableSet *ids=[NSMutableSet set];
  for(id r in pool){keys(r,@[@"characterId",@"rarity"]);integer(r[@"characterId"],1,INT32_MAX);integer(r[@"rarity"],1,6);require(![ids containsObject:r[@"characterId"]]);[ids addObject:r[@"characterId"]];}
}
void receipt(NSDictionary *r,NSDictionary *state){
  keys(r,@[@"draw_id",@"banner_id",@"cost",@"balance",@"expected_catalog_digest",@"scheduled_source_banner_id",@"scheduled_source_target_id",@"results"]);
  NSDictionary *s=state[@"selection"];require(uuid(r[@"draw_id"])&&[r[@"banner_id"] isEqual:@"personal-client555"]&&[r[@"expected_catalog_digest"] isEqual:s[@"catalog_digest"]]);
  integer(r[@"cost"],1,INT32_MAX);integer(r[@"balance"],0,INT32_MAX);
  require([r[@"cost"] isEqual:s[@"cost"]]&&[state[@"before"][@"player"][@"diamonds"] longLongValue]-[r[@"cost"] longLongValue]==[r[@"balance"] longLongValue]);
  NSArray *results=r[@"results"];require([results isKindOfClass:NSArray.class]&&results.count==[s[@"count"] unsignedIntegerValue]);
  NSMutableDictionary *counts=[NSMutableDictionary dictionary],*rarities=[NSMutableDictionary dictionary];
  for(id row in state[@"before"][@"inventory"])counts[row[@"character_id"]]=row[@"copies"];
  for(id row in s[@"pool"])rarities[row[@"characterId"]]=row[@"rarity"];
  for(id row in results){keys(row,@[@"character_id",@"name",@"rarity",@"attribute",@"copies",@"is_new",@"replace_item_id",@"replace_item_amount"]);
    integer(row[@"character_id"],1,INT32_MAX);integer(row[@"rarity"],1,6);require([rarities[row[@"character_id"]] isEqual:row[@"rarity"]]);
    auto previous=[counts[row[@"character_id"]] longLongValue];integer(row[@"copies"],previous+1,previous+1);
    require([row[@"is_new"] isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)row[@"is_new"])==CFBooleanGetTypeID()&&[row[@"is_new"] boolValue]==(previous==0));
    auto item=integer(row[@"replace_item_id"],0,INT32_MAX),amount=integer(row[@"replace_item_amount"],0,INT32_MAX);
    require((item==0)==(amount==0)&&(previous||item==0));counts[row[@"character_id"]]=row[@"copies"];
  }
}
void state(NSDictionary *s,NSString *owner){
  keys(s,@[@"schema",@"owner",@"request_key",@"phase",@"selection",@"before",@"native_before",@"formation_digest",@"receipt",@"after",@"native_after"]);
  integer(s[@"schema"],1,1);require(uuid(owner)&&[s[@"owner"] isEqual:owner]&&match(s[@"request_key"],@"^scout_[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$")&&digest(s[@"formation_digest"]));
  selection(s[@"selection"]);require([s[@"selection"][@"owner"] isEqual:owner]);profile(s[@"before"],owner,s[@"native_before"]);
  require([s[@"before"][@"player"][@"diamonds"] longLongValue]>=[s[@"selection"][@"cost"] longLongValue]);
  NSString *phase=s[@"phase"];require([@[@"REQUESTED",@"RECEIPT",@"HYDRATED",@"DELIVERED"] containsObject:phase]);
  if([phase isEqual:@"REQUESTED"]){require(!s[@"receipt"]&&!s[@"after"]&&!s[@"native_after"]);return;}
  receipt(s[@"receipt"],s);
  if([phase isEqual:@"RECEIPT"]){require(!s[@"after"]&&!s[@"native_after"]);return;}
  profile(s[@"after"],owner,s[@"native_after"]);
  SAOScoutDrawData(s[@"receipt"],s[@"selection"],s[@"before"],s[@"after"],s[@"native_before"],s[@"native_after"]);
}
}
@implementation SAOScoutJournal {NSURL *_file;}
- (instancetype)initWithDirectory:(NSURL *)directory {if((self=[super init])){if(!directory.isFileURL)return nil;_file=[directory URLByAppendingPathComponent:@"scout-transaction-v1.json"];}return self;}
- (NSDictionary *)read:(NSString *)owner error:(NSError **)error {
  if(![NSFileManager.defaultManager fileExistsAtPath:_file.path])return nil;
  try{
    NSDictionary *attributes=[NSFileManager.defaultManager attributesOfItemAtPath:_file.path error:error];require(attributes&&[attributes fileSize]<=4194304);
    NSData *data=[NSData dataWithContentsOfURL:_file options:0 error:error];require(data&&data.length>=2&&data.length<=4194304);
    NSDictionary *s=[NSJSONSerialization JSONObjectWithData:data options:0 error:error];state(s,owner);return s;
  }catch(...){if(error)*error=failure();return nil;}
}
- (BOOL)write:(NSDictionary *)s error:(NSError **)error {
  try{
    state(s,s[@"owner"]);NSData *data=[NSJSONSerialization dataWithJSONObject:s options:NSJSONWritingSortedKeys error:error];require(data&&data.length<=4194304);
    NSURL *parent=[_file URLByDeletingLastPathComponent];require([NSFileManager.defaultManager createDirectoryAtURL:parent withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:error]);
    NSDataWritingOptions options=NSDataWritingAtomic;
#if TARGET_OS_IOS
    options|=NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication;
#endif
    require([data writeToURL:_file options:options error:error]);require([NSFileManager.defaultManager setAttributes:@{NSFilePosixPermissions:@0600} ofItemAtPath:_file.path error:error]);
    [_file setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];return YES;
  }catch(...){if(error)*error=failure();return NO;}
}
- (NSDictionary *)snapshotForOwner:(NSString *)owner error:(NSError **)error {@synchronized(SAOScoutJournal.class){return [self read:owner error:error];}}
- (NSDictionary *)prepareSelection:(NSDictionary *)s before:(NSDictionary *)before nativeRoster:(NSArray *)native formationDigest:(NSString *)formation error:(NSError **)error {
  @synchronized(SAOScoutJournal.class){try{
    selection(s);NSError *readError=nil;NSDictionary *old=[self read:s[@"owner"] error:&readError];require(!readError&&(!old||[old[@"phase"] isEqual:@"DELIVERED"]));
    NSDictionary *next=@{@"schema":@1,@"owner":s[@"owner"],@"selection":s,@"before":before,@"native_before":native,@"formation_digest":formation,
      @"request_key":[@"scout_" stringByAppendingString:NSUUID.UUID.UUIDString.lowercaseString],@"phase":@"REQUESTED"};
    if(![self write:next error:error])return nil;return [self read:s[@"owner"] error:error];
  }catch(...){if(error)*error=failure();return nil;}}
}
- (BOOL)recordReceipt:(NSDictionary *)r owner:(NSString *)owner requestKey:(NSString *)key error:(NSError **)error {
  @synchronized(SAOScoutJournal.class){try{
    NSDictionary *old=[self read:owner error:error];require(old&&[old[@"request_key"] isEqual:key]);receipt(r,old);
    if(old[@"receipt"])return [old[@"receipt"] isEqual:r];
    require([old[@"phase"] isEqual:@"REQUESTED"]);NSMutableDictionary *next=[old mutableCopy];next[@"receipt"]=r;next[@"phase"]=@"RECEIPT";return [self write:next error:error];
  }catch(...){if(error)*error=failure();return NO;}}
}
- (BOOL)recordHydratedProfile:(NSDictionary *)after nativeRoster:(NSArray *)native formationDigest:(NSString *)formation owner:(NSString *)owner requestKey:(NSString *)key error:(NSError **)error {
  @synchronized(SAOScoutJournal.class){try{
    NSDictionary *old=[self read:owner error:error];require(old&&[old[@"request_key"] isEqual:key]&&[old[@"formation_digest"] isEqual:formation]);
    require([@[@"RECEIPT",@"HYDRATED"] containsObject:old[@"phase"]]);
    NSMutableDictionary *next=[old mutableCopy];next[@"after"]=after;next[@"native_after"]=native;next[@"phase"]=@"HYDRATED";return [self write:next error:error];
  }catch(...){if(error)*error=failure();return NO;}}
}
- (BOOL)acknowledgeNativeReceipt:(NSString *)drawID nativeRoster:(NSArray *)native formationDigest:(NSString *)formation owner:(NSString *)owner requestKey:(NSString *)key error:(NSError **)error {
  @synchronized(SAOScoutJournal.class){try{
    NSDictionary *old=[self read:owner error:error];require(old&&[old[@"request_key"] isEqual:key]&&[old[@"receipt"][@"draw_id"] isEqual:drawID]&&
      [old[@"formation_digest"] isEqual:formation]&&[old[@"native_after"] isEqual:native]&&[@[@"HYDRATED",@"DELIVERED"] containsObject:old[@"phase"]]);
    if([old[@"phase"] isEqual:@"DELIVERED"])return YES;
    NSMutableDictionary *next=[old mutableCopy];next[@"phase"]=@"DELIVERED";return [self write:next error:error];
  }catch(...){if(error)*error=failure();return NO;}}
}
@end
