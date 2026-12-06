#import "SAOQuestClearQueue.h"
#import "SAORequestContract.h"
#import <TargetConditionals.h>
#import <CoreFoundation/CoreFoundation.h>
static NSError *queueFailure(void){return [NSError errorWithDomain:@"org.saomd.quest-clear-queue" code:1 userInfo:@{NSLocalizedDescriptionKey:@"Saved quest completion needs recovery"}];}
static BOOL objectiveInteger(id n,long long low,long long high){return [n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&[n doubleValue]==[n longLongValue]&&[n longLongValue]>=low&&[n longLongValue]<=high;}
static BOOL objectiveSlots(id slots,BOOL allowEmpty){
 if(![slots isKindOfClass:NSArray.class]||[slots count]>3||(!allowEmpty&&![slots count]))return NO;
 long long last=0;for(id n in slots){if(!objectiveInteger(n,1,3)||[n longLongValue]<=last)return NO;last=[n longLongValue];}return YES;
}
static BOOL objectiveSelection(id row){
 if(![row isKindOfClass:NSDictionary.class]||[row count]!=2||!objectiveInteger(row[@"stage_id"],1,INT32_MAX)||!objectiveSlots(row[@"slots"],NO))return NO;
 long long stage=[row[@"stage_id"]longLongValue];return stage/100>0&&stage%100>=1&&stage%100<=2;
}
static NSArray *unionSlots(NSArray *a,NSArray *b){NSMutableSet *set=[NSMutableSet setWithArray:a];[set addObjectsFromArray:b];return [[set allObjects]sortedArrayUsingSelector:@selector(compare:)];}
@implementation SAOQuestClearQueue {NSURL *_directory,*_file;NSString *_owner;}
- (instancetype)initWithDirectory:(NSURL *)directory owner:(NSString *)owner {
 if(!directory.isFileURL||![owner isKindOfClass:NSString.class]||[owner rangeOfString:@"^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$" options:NSRegularExpressionSearch].location==NSNotFound)return nil;
 if((self=[super init])){_directory=[directory copy];_owner=[owner copy];_file=[directory URLByAppendingPathComponent:[owner stringByAppendingString:@".json"]];}return self;
}
- (NSMutableDictionary *)read:(NSError **)error {
 if(![NSFileManager.defaultManager fileExistsAtPath:_file.path])return [@{@"schema":@1,@"player_id":_owner,@"pending":[NSMutableArray array],@"completed":[NSMutableArray array],@"objectives":[NSMutableArray array]}mutableCopy];
 NSDictionary *attr=[NSFileManager.defaultManager attributesOfItemAtPath:_file.path error:error];
 if(![attr[NSFileType]isEqual:NSFileTypeRegular]||[attr[NSFileSize]unsignedLongLongValue]>1048576){if(error)*error=queueFailure();return nil;}
 NSData *data=[NSData dataWithContentsOfURL:_file options:0 error:error];id state=data?[NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingMutableContainers error:error]:nil;
 BOOL valid=[state isKindOfClass:NSMutableDictionary.class]&&[state[@"schema"]isEqual:@1]&&[state[@"player_id"]isEqual:_owner]&&[state[@"pending"]isKindOfClass:NSMutableArray.class]&&[state[@"completed"]isKindOfClass:NSMutableArray.class];
 NSMutableSet *seen=[NSMutableSet set];
 if(valid)for(NSString *kind in @[@"pending",@"completed"]){NSArray *rows=state[kind];if(rows.count>1000){valid=NO;break;}
  for(id row in rows){if(![row isKindOfClass:NSDictionary.class]||!SAOValidMutation(@"/saomd-api/v1/story/clear",row)){valid=NO;break;}
   NSData *key=[NSJSONSerialization dataWithJSONObject:row options:NSJSONWritingSortedKeys error:nil];if(!key||[seen containsObject:key]){valid=NO;break;}[seen addObject:key];}
 }
 if(valid){
  if(!state[@"objectives"])state[@"objectives"]=[NSMutableArray array]; // Existing schema1 files remain readable.
  id rows=state[@"objectives"];valid=[rows isKindOfClass:NSMutableArray.class]&&[rows count]<=1000;NSMutableSet *stages=[NSMutableSet set];
  if(valid)for(id row in rows){
   if(![row isKindOfClass:NSMutableDictionary.class]||[row count]!=3||!objectiveSelection(@{@"stage_id":row[@"stage_id"]?:NSNull.null,@"slots":row[@"slots"]?:NSNull.null})||!objectiveSlots(row[@"delivered"],YES)||[stages containsObject:row[@"stage_id"]]||![[NSSet setWithArray:row[@"delivered"]]isSubsetOfSet:[NSSet setWithArray:row[@"slots"]]]){valid=NO;break;}
   [stages addObject:row[@"stage_id"]];
  }
 }
 if(!valid){if(error)*error=queueFailure();return nil;}return state;
}
- (BOOL)write:(NSDictionary *)state error:(NSError **)error {
 NSData *bytes=[NSJSONSerialization dataWithJSONObject:state options:NSJSONWritingSortedKeys error:error];
 if(!bytes||bytes.length>1048576||![NSFileManager.defaultManager createDirectoryAtURL:_directory withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:error])return NO;
 NSDataWritingOptions options=NSDataWritingAtomic;
#if TARGET_OS_IOS
 options|=NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication;
#endif
 if(![bytes writeToURL:_file options:options error:error]||![NSFileManager.defaultManager setAttributes:@{NSFilePosixPermissions:@0600} ofItemAtPath:_file.path error:error])return NO;
 [_file setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];return YES;
}
- (BOOL)enqueue:(NSDictionary *)selection error:(NSError **)error {
 if(!SAOValidMutation(@"/saomd-api/v1/story/clear",selection)){if(error)*error=queueFailure();return NO;}
 NSDictionary *frozen=[NSJSONSerialization JSONObjectWithData:[NSJSONSerialization dataWithJSONObject:selection options:0 error:nil] options:0 error:nil];
 NSMutableDictionary *state=[self read:error];if(!state||!frozen)return NO;
 if([state[@"pending"]containsObject:frozen]||[state[@"completed"]containsObject:frozen])return YES;
 if([state[@"pending"]count]>=1000){if(error)*error=queueFailure();return NO;}
 [state[@"pending"]addObject:frozen];return [self write:state error:error];
}
- (NSDictionary *)head:(NSError **)error {return [[self read:error][@"pending"]firstObject];}
- (BOOL)enqueueBattle:(NSDictionary *)selection objectiveSlots:(NSArray<NSNumber *> *)slots error:(NSError **)error {
 if(!SAOValidMutation(@"/saomd-api/v1/story/clear",selection)||![selection[@"clear_kind"]isEqual:@"battle"]||!objectiveSlots(slots,YES)||!objectiveSelection(@{@"stage_id":selection[@"native_stage_id"],@"slots":@[@1]})){if(error)*error=queueFailure();return NO;}
 NSDictionary *frozen=[NSJSONSerialization JSONObjectWithData:[NSJSONSerialization dataWithJSONObject:selection options:0 error:nil] options:0 error:nil];
 NSMutableDictionary *state=[self read:error];if(!state||!frozen)return NO;BOOL changed=NO;
 if(![state[@"pending"]containsObject:frozen]&&![state[@"completed"]containsObject:frozen]){
  if([state[@"pending"]count]>=1000){if(error)*error=queueFailure();return NO;}[state[@"pending"]addObject:frozen];changed=YES;
 }
 if(slots.count){
  NSMutableDictionary *existing=nil;for(NSMutableDictionary *row in state[@"objectives"])if([row[@"stage_id"]isEqual:frozen[@"native_stage_id"]]){existing=row;break;}
  if(existing){NSArray *merged=unionSlots(existing[@"slots"],slots);if(![merged isEqual:existing[@"slots"]]){existing[@"slots"]=merged;changed=YES;}}
  else{if([state[@"objectives"]count]>=1000){if(error)*error=queueFailure();return NO;}[state[@"objectives"]addObject:[@{@"stage_id":frozen[@"native_stage_id"],@"slots":[slots copy],@"delivered":@[]}mutableCopy]];changed=YES;}
 }
 // One atomic replacement retains both clear selection and trophy proof. A
 // process exit between two separate file writes cannot strand the witness.
 return !changed||[self write:state error:error];
}
- (NSArray<NSDictionary *> *)completed:(NSError **)error {return [[self read:error][@"completed"]copy];}
- (BOOL)completeHead:(NSDictionary *)selection error:(NSError **)error {
 NSMutableDictionary *state=[self read:error];if(!state)return NO;
 if([state[@"completed"]containsObject:selection])return YES;
 if(![[state[@"pending"]firstObject]isEqual:selection]||[state[@"completed"]count]>=1000){if(error)*error=queueFailure();return NO;}
 [state[@"completed"]addObject:selection];[state[@"pending"]removeObjectAtIndex:0];return [self write:state error:error];
}
- (BOOL)recordObjectiveStage:(NSNumber *)stage slots:(NSArray<NSNumber *> *)slots error:(NSError **)error {
 NSDictionary *selection=@{@"stage_id":stage?:NSNull.null,@"slots":slots?:NSNull.null};
 if(!objectiveSelection(selection)){if(error)*error=queueFailure();return NO;}
 NSMutableDictionary *state=[self read:error];if(!state)return NO;
 for(NSMutableDictionary *row in state[@"objectives"])if([row[@"stage_id"]isEqual:stage]){NSArray *merged=unionSlots(row[@"slots"],slots);if([merged isEqual:row[@"slots"]])return YES;row[@"slots"]=merged;return [self write:state error:error];}
 if([state[@"objectives"]count]>=1000){if(error)*error=queueFailure();return NO;}
 [state[@"objectives"]addObject:[@{@"stage_id":[stage copy],@"slots":[slots copy],@"delivered":@[]}mutableCopy]];return [self write:state error:error];
}
- (NSArray<NSDictionary *> *)pendingObjectives:(NSError **)error {
 NSDictionary *state=[self read:error];if(!state)return nil;NSMutableArray *out=[NSMutableArray array];
 for(NSDictionary *row in state[@"objectives"]){NSMutableArray *slots=[row[@"slots"]mutableCopy];[slots removeObjectsInArray:row[@"delivered"]];if(slots.count)[out addObject:@{@"stage_id":row[@"stage_id"],@"slots":[slots copy]}];}return [out copy];
}
- (NSArray<NSDictionary *> *)deliveredObjectives:(NSError **)error {
 NSDictionary *state=[self read:error];if(!state)return nil;NSMutableArray *out=[NSMutableArray array];
 for(NSDictionary *row in state[@"objectives"])if([row[@"delivered"]count])[out addObject:@{@"stage_id":row[@"stage_id"],@"slots":[row[@"delivered"]copy]}];return [out copy];
}
- (BOOL)acknowledgeObjectives:(NSDictionary *)selection error:(NSError **)error {
 if(!objectiveSelection(selection)){if(error)*error=queueFailure();return NO;}NSMutableDictionary *state=[self read:error];if(!state)return NO;
 for(NSMutableDictionary *row in state[@"objectives"])if([row[@"stage_id"]isEqual:selection[@"stage_id"]]){
  if(![[NSSet setWithArray:selection[@"slots"]]isSubsetOfSet:[NSSet setWithArray:row[@"slots"]]])break;
  NSArray *merged=unionSlots(row[@"delivered"],selection[@"slots"]);if([merged isEqual:row[@"delivered"]])return YES;row[@"delivered"]=merged;return [self write:state error:error];
 }if(error)*error=queueFailure();return NO;
}
@end
