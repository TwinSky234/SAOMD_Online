#import "SAOScoutNativeJournal.h"
#import <TargetConditionals.h>
#include "../native/ScoutDrawData.hpp"
#include "../native/MedalScoutData.hpp"
#include "../native/TutorialScoutContract.hpp"
#include <stdexcept>
namespace {
void need(bool b){if(!b)throw std::invalid_argument("Native Scout application requires reconciliation");}
bool pattern(id s,NSString *p){return [s isKindOfClass:NSString.class]&&[s rangeOfString:p options:NSRegularExpressionSearch].location!=NSNotFound;}
long long number(id n,long long low,long long high){need([n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&
  [n doubleValue]>=low&&[n doubleValue]<=high&&[n doubleValue]==[n longLongValue]);return [n longLongValue];}
void keys(id d,NSArray *allowed){need([d isKindOfClass:NSDictionary.class]&&[d count]==allowed.count);for(id k in d)need([allowed containsObject:k]);}
void allowed(id d,NSArray *fields){need([d isKindOfClass:NSDictionary.class]);for(id k in d)need([fields containsObject:k]);}
void profileFields(NSDictionary *profile){
  allowed(profile,@[@"version",@"build",@"scope",@"complete",@"player",@"formation_revision",@"inventory",@"party",@"favorite_character_id",@"id_namespace"]);
  allowed(profile[@"player"],@[@"id",@"player_code",@"display_name",@"rank",@"rank_exp",@"diamonds",@"profile_comment",@"display_title_id"]);
  id comment=profile[@"player"][@"profile_comment"];
  need(!comment||([comment isKindOfClass:NSString.class]&&[comment lengthOfBytesUsingEncoding:NSUTF8StringEncoding]<=256));
  if(id title=profile[@"player"][@"display_title_id"])number(title,0,INT32_MAX);
  for(id row in profile[@"inventory"])allowed(row,@[@"character_id",@"backend_owned_id",@"level",@"copies",@"rarity",@"name",@"sprite_image"]);
  for(id row in profile[@"party"])keys(row,@[@"slot",@"character_id",@"backend_owned_id"]);
}
NSArray *sorted(NSArray *rows,NSString *key){return [rows sortedArrayUsingDescriptors:@[[NSSortDescriptor sortDescriptorWithKey:key ascending:YES]]];}
NSDictionary *witness(NSDictionary *s){
  keys(s,@[@"native_owner",@"formation_digest",@"wallet",@"roster",@"items"]);
  need(pattern(s[@"native_owner"],@"^(0|[1-9][0-9]{0,19})$")&&pattern(s[@"formation_digest"],@"^[a-f0-9]{64}$"));number(s[@"wallet"],0,INT32_MAX);
  NSArray *roster=s[@"roster"],*items=s[@"items"];need([roster isKindOfClass:NSArray.class]&&roster.count>0&&roster.count<=10000&&[items isKindOfClass:NSArray.class]&&items.count<=10000);
  NSMutableSet *ids=[NSMutableSet set],*masters=[NSMutableSet set];
  for(id row in roster){keys(row,@[@"native_user_id",@"character_id",@"level"]);number(row[@"native_user_id"],1,INT32_MAX);number(row[@"character_id"],1,INT32_MAX);number(row[@"level"],1,1000);
    need(![ids containsObject:row[@"native_user_id"]]&&![masters containsObject:row[@"character_id"]]);[ids addObject:row[@"native_user_id"]];[masters addObject:row[@"character_id"]];}
  [masters removeAllObjects];NSMutableArray *nonzero=[NSMutableArray array];
  for(id row in items){keys(row,@[@"master_item_id",@"amount"]);number(row[@"master_item_id"],1,INT32_MAX);auto amount=number(row[@"amount"],0,INT32_MAX);
    need(![masters containsObject:row[@"master_item_id"]]);[masters addObject:row[@"master_item_id"]];if(amount)[nonzero addObject:row];}
  return @{@"native_owner":s[@"native_owner"],@"formation_digest":s[@"formation_digest"],@"wallet":s[@"wallet"],@"roster":sorted(roster,@"native_user_id"),@"items":sorted(nonzero,@"master_item_id")};
}
NSArray *roster(NSDictionary *profile,NSArray *mapping){
  NSMutableArray *out=[NSMutableArray array];
  for(NSDictionary *entry in mapping){NSDictionary *found=nil;
    for(NSDictionary *row in profile[@"inventory"])if([row[@"character_id"] isEqual:entry[@"character_id"]]){need(!found);found=row;}
    need(found&&[found[@"backend_owned_id"] isEqual:entry[@"backend_owned_id"]]);
    [out addObject:@{@"native_user_id":entry[@"native_user_id"],@"character_id":entry[@"character_id"],@"level":found[@"level"]}];
  }
  return sorted(out,@"native_user_id");
}
NSDictionary *expected(NSDictionary *transaction,NSDictionary *after,NSArray *mapping,NSDictionary *before,bool tutorial){
  keys(transaction,@[@"schema",@"owner",@"request_key",@"phase",@"selection",@"before",@"native_before",@"formation_digest",@"receipt"]);
  NSDictionary *selection=transaction[@"selection"];
  need([selection isKindOfClass:NSDictionary.class]);
  NSDictionary *medal=selection[@"medal"];
  BOOL item=SAOItemScoutForBanner(selection[@"client_id"])!=nil;
  need(!medal||[medal isKindOfClass:NSDictionary.class]);
  NSArray *selectionFields=tutorial?@[@"owner",@"client_id",@"revision",@"cost",@"count",@"pool"]:
   medal?@[@"owner",@"client_id",@"cost",@"count",@"pool",@"medal"]:@[@"owner",@"client_id",@"catalog_digest",@"cost",@"count",@"pool"];
  keys(selection,selectionFields);
  if(medal){
   keys(medal,medal[@"event_id"]?@[@"id",@"revision",@"before",@"event_id"]:@[@"id",@"revision",@"before"]);
   NSNumber *currency=item?SAOItemScoutForBanner(selection[@"client_id"]):SAOMedalForScout(selection[@"client_id"]);
   number(medal[@"id"],1,INT32_MAX);
   need([currency isEqual:medal[@"id"]]);
   if(medal[@"event_id"])number(medal[@"event_id"],1,UINT32_MAX);
  }
  need(!item||medal[@"event_id"]);
  NSString *prefix=tutorial?@"tutorial_scout_":medal?(item?@"item_scout_":@"medal_"):@"scout_";
  NSString *keyPattern=[NSString stringWithFormat:@"^%@[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$",prefix];
  need([transaction[@"phase"] isEqual:@"RECEIPT"]&&
    pattern(transaction[@"request_key"],keyPattern)&&
    [transaction[@"owner"] isEqual:transaction[@"selection"][@"owner"]]&&
    [transaction[@"formation_digest"] isEqual:before[@"formation_digest"]]);
  // Validate receipt, backend owner, costs, sequential copies, stable old IDs,
  // levels and unchanged backend party BEFORE computing any native intent.
  NSDictionary *body=nil;
  if(tutorial){
    need([transaction[@"owner"]isEqual:transaction[@"before"][@"player"][@"id"]]&&[transaction[@"selection"]isEqual:saomd::tutorialScoutSelection(transaction[@"owner"])]);
    saomd::tutorialScoutReceipt(transaction[@"receipt"],transaction[@"before"]);
    body=SAOTutorialScoutDrawData(transaction[@"receipt"],transaction[@"before"],after,transaction[@"native_before"],mapping);
  }else body=SAOScoutDrawData(transaction[@"receipt"],transaction[@"selection"],transaction[@"before"],after,transaction[@"native_before"],mapping);
  number(transaction[@"schema"],1,1);profileFields(transaction[@"before"]);profileFields(after);
  for(id row in transaction[@"selection"][@"pool"])keys(row,@[@"characterId",@"rarity"]);
  for(id row in transaction[@"native_before"])keys(row,@[@"character_id",@"backend_owned_id",@"native_user_id"]);
  for(id row in mapping)keys(row,@[@"character_id",@"backend_owned_id",@"native_user_id"]);
  if(!tutorial&&!medal){
    allowed(transaction[@"receipt"],@[@"draw_id",@"banner_id",@"cost",@"balance",@"expected_catalog_digest",@"scheduled_source_banner_id",@"scheduled_source_target_id",@"results",@"step_up"]);
    if(transaction[@"receipt"][@"step_up"])need(SAOScoutPendingStepUp(transaction));
    for(id row in transaction[@"receipt"][@"results"])allowed(row,@[@"character_id",@"name",@"rarity",@"attribute",@"copies",@"is_new",@"replace_item_id",@"replace_item_amount"]);
  }
  need([before[@"roster"] isEqual:roster(transaction[@"before"],transaction[@"native_before"])]);
  NSMutableDictionary *amounts=[NSMutableDictionary dictionary];
  for(NSDictionary *row in before[@"items"])amounts[row[@"master_item_id"]]=row[@"amount"];
  if(medal){
   auto id=medal[@"id"];
   NSNumber *balance=SAOItemScoutAfterBalance(transaction[@"receipt"],selection);
   need([amounts[id]isEqual:medal[@"before"]]&&balance);amounts[id]=balance;
  }
  for(NSDictionary *item in body[@"data"][@"items"]){NSNumber *id=item[@"character_replace_item_id"];auto amount=[item[@"replace_item_amount"] longLongValue];
    if(amount){auto total=[amounts[id] longLongValue]+amount;need(total<=INT32_MAX);amounts[id]=@(total);}}
  NSMutableArray *items=[NSMutableArray array];for(NSNumber *id in amounts)[items addObject:@{@"master_item_id":id,@"amount":amounts[id]}];
  return witness(@{@"native_owner":before[@"native_owner"],@"formation_digest":before[@"formation_digest"],@"wallet":after[@"player"][@"diamonds"],@"roster":roster(after,mapping),@"items":items});
}
void validate(NSDictionary *r,bool tutorial){
  keys(r,@[@"schema",@"owner",@"request_key",@"phase",@"transaction",@"profile",@"mapping",@"before",@"expected"]);number(r[@"schema"],1,1);
  need([r[@"transaction"] isKindOfClass:NSDictionary.class]&&[@[@"INTENT",@"APPLIED"] containsObject:r[@"phase"]]&&[r[@"owner"] isEqual:r[@"transaction"][@"owner"]]&&[r[@"request_key"] isEqual:r[@"transaction"][@"request_key"]]);
  auto before=witness(r[@"before"]),after=witness(r[@"expected"]);
  need([before isEqual:r[@"before"]]&&[after isEqual:r[@"expected"]]&&![before isEqual:after]&&
    [after isEqual:expected(r[@"transaction"],r[@"profile"],r[@"mapping"],before,tutorial)]);
}
NSError *failure(){return [NSError errorWithDomain:@"org.saomd.scout-native-recovery" code:1 userInfo:@{NSLocalizedDescriptionKey:@"Native Scout delivery remains pending; callback replay blocked until state reconciles"}];}
}
@interface SAOScoutNativeJournal ()
- (instancetype)initWithDirectory:(NSURL *)directory tutorial:(BOOL)tutorial;
@end
@implementation SAOScoutNativeJournal {NSURL *_file;BOOL _tutorial;}
- (instancetype)initWithDirectory:(NSURL *)directory {return [self initWithDirectory:directory tutorial:NO];}
- (instancetype)initForTutorialWithDirectory:(NSURL *)directory {return [self initWithDirectory:directory tutorial:YES];}
- (instancetype)initWithDirectory:(NSURL *)directory tutorial:(BOOL)tutorial {if((self=[super init])){if(!directory.isFileURL)return nil;_tutorial=tutorial;_file=[directory URLByAppendingPathComponent:tutorial?@"tutorial-scout-native-application-v1.json":@"scout-native-application-v1.json"];}return self;}
- (NSDictionary *)read:(NSError **)error {
  if(![NSFileManager.defaultManager fileExistsAtPath:_file.path])return nil;
  NSDictionary *attributes=[NSFileManager.defaultManager attributesOfItemAtPath:_file.path error:error];need(attributes&&[attributes fileSize]<=8388608);
  NSData *data=[NSData dataWithContentsOfURL:_file options:0 error:error];need(data&&data.length>=2&&data.length<=8388608);
  NSDictionary *record=[NSJSONSerialization JSONObjectWithData:data options:0 error:error];validate(record,_tutorial);return record;
}
- (BOOL)write:(NSDictionary *)record error:(NSError **)error {
  validate(record,_tutorial);NSData *data=[NSJSONSerialization dataWithJSONObject:record options:NSJSONWritingSortedKeys error:error];need(data&&data.length<=8388608);
  need([NSFileManager.defaultManager createDirectoryAtURL:_file.URLByDeletingLastPathComponent withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:error]);
  NSDataWritingOptions options=NSDataWritingAtomic;
#if TARGET_OS_IOS
  options|=NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication;
#endif
  need([data writeToURL:_file options:options error:error]);need([NSFileManager.defaultManager setAttributes:@{NSFilePosixPermissions:@0600} ofItemAtPath:_file.path error:error]);
  [_file setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];return YES;
}
- (NSDictionary *)prepareTransaction:(NSDictionary *)transaction profile:(NSDictionary *)after nativeMapping:(NSArray *)mapping observed:(NSDictionary *)observed error:(NSError **)error {
  @synchronized(SAOScoutNativeJournal.class){try{
    need([transaction isKindOfClass:NSDictionary.class]);
    NSError *readError=nil;NSDictionary *old=[self read:&readError];need(!readError);
    if(old){need([old[@"owner"] isEqual:transaction[@"owner"]]);
      if([old[@"request_key"] isEqual:transaction[@"request_key"]]){
        // Never replace the saved before/expected witnesses with a new runtime
        // state after a crash. A changed intent for this key must be rejected.
        need([old[@"transaction"] isEqual:transaction]&&[old[@"profile"] isEqual:after]&&[old[@"mapping"] isEqual:mapping]);return old;
      }
      need(!_tutorial&&[old[@"phase"] isEqual:@"APPLIED"]);
    }
    auto before=witness(observed);auto target=expected(transaction,after,mapping,before,_tutorial);
    NSDictionary *record=@{@"schema":@1,@"owner":transaction[@"owner"],@"request_key":transaction[@"request_key"],@"phase":@"INTENT",
      @"transaction":transaction,@"profile":after,@"mapping":mapping,@"before":before,@"expected":target};
    if(![self write:record error:error])return nil;return [self read:error];
  }catch(...){if(error)*error=failure();return nil;}}
}
- (NSString *)decisionForOwner:(NSString *)owner requestKey:(NSString *)key observed:(NSDictionary *)observed error:(NSError **)error {
  @synchronized(SAOScoutNativeJournal.class){try{
    NSDictionary *record=[self read:error];need(record&&[record[@"owner"] isEqual:owner]&&[record[@"request_key"] isEqual:key]);auto current=witness(observed);
    if([current isEqual:record[@"expected"]])return @"confirm";
    need([record[@"phase"] isEqual:@"INTENT"]&&[current isEqual:record[@"before"]]);return @"apply";
  }catch(...){if(error)*error=failure();return nil;}}
}
- (BOOL)confirmForOwner:(NSString *)owner requestKey:(NSString *)key observed:(NSDictionary *)observed error:(NSError **)error {
  @synchronized(SAOScoutNativeJournal.class){try{
    NSDictionary *record=[self read:error];need(record&&[record[@"owner"] isEqual:owner]&&[record[@"request_key"] isEqual:key]&&[witness(observed) isEqual:record[@"expected"]]);
    if([record[@"phase"] isEqual:@"APPLIED"])return YES;NSMutableDictionary *next=[record mutableCopy];next[@"phase"]=@"APPLIED";return [self write:next error:error];
  }catch(...){if(error)*error=failure();return NO;}}
}
@end
