#import "SAOQuestRankJournal.h"
#import "SAORequestContract.h"
#import <TargetConditionals.h>
#import <math.h>
static NSError *invalidRankRun(void){return [NSError errorWithDomain:@"org.saomd.quest-rank" code:1 userInfo:nil];}
static BOOL number(id n,long long low,long long high){return [n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&[n doubleValue]==[n longLongValue]&&[n longLongValue]>=low&&[n longLongValue]<=high;}
@implementation SAOQuestRankJournal {NSURL *_file;NSString *_owner;}
- (instancetype)initWithURL:(NSURL *)file owner:(NSString *)owner{if((self=[super init])){if(!file.isFileURL||![[NSUUID alloc]initWithUUIDString:owner])return nil;_file=file;_owner=[owner copy];}return self;}
- (NSMutableDictionary *)read:(NSError **)error{
 if(![NSFileManager.defaultManager fileExistsAtPath:_file.path])return [@{@"schema":@1,@"player_id":_owner,@"runs":[NSMutableArray array]}mutableCopy];
 NSDictionary *attr=[NSFileManager.defaultManager attributesOfItemAtPath:_file.path error:error];
 if(![attr[NSFileType]isEqual:NSFileTypeRegular]||[attr[NSFileSize]unsignedLongLongValue]>1048576){if(error)*error=invalidRankRun();return nil;}
 NSData *raw=[NSData dataWithContentsOfURL:_file options:0 error:error];id state=raw?[NSJSONSerialization JSONObjectWithData:raw options:NSJSONReadingMutableContainers error:error]:nil;
 BOOL ok=[state isKindOfClass:NSMutableDictionary.class]&&[state[@"schema"]isEqual:@1]&&[state[@"player_id"]isEqual:_owner]&&[state[@"runs"]isKindOfClass:NSMutableArray.class]&&[state[@"runs"]count]<=1000;
 NSMutableSet *seen=[NSMutableSet set];if(ok)for(id row in state[@"runs"]){
  if(![row isKindOfClass:NSDictionary.class]||!SAOValidQuestRankStart(row[@"start"])||[seen containsObject:row[@"start"][@"run_id"]]||
   (row[@"completion"]&&(!SAOValidQuestRankCompletion(row[@"completion"])||![row[@"completion"][@"run_id"]isEqual:row[@"start"][@"run_id"]]))){ok=NO;break;}
  [seen addObject:row[@"start"][@"run_id"]];
 }
 if(!ok){if(error)*error=invalidRankRun();return nil;}return state;
}
- (BOOL)write:(NSDictionary *)state error:(NSError **)error{
 NSData *data=[NSJSONSerialization dataWithJSONObject:state options:NSJSONWritingSortedKeys error:error];
 if(!data||data.length>1048576||![NSFileManager.defaultManager createDirectoryAtURL:_file.URLByDeletingLastPathComponent withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:error])return NO;
 NSDataWritingOptions flags=NSDataWritingAtomic;
#if TARGET_OS_IOS
 flags|=NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication;
#endif
 return [data writeToURL:_file options:flags error:error];
}
- (NSDictionary *)beginQuest:(NSNumber *)quest difficulty:(NSNumber *)difficulty error:(NSError **)error{
 NSDictionary *start=@{@"run_id":NSUUID.UUID.UUIDString.lowercaseString,@"quest_id":quest,@"difficulty":difficulty};if(!SAOValidQuestRankStart(start)){if(error)*error=invalidRankRun();return nil;}
 NSMutableDictionary *state=[self read:error];if(!state)return nil;NSMutableArray *rows=state[@"runs"];
 // Only completed+delivered or abandoned uncompleted entries can be retired.
 while(rows.count>=1000){id row=rows.firstObject;if(row[@"completion"]&&![row[@"delivered"]isEqual:@YES]){if(error)*error=invalidRankRun();return nil;}[rows removeObjectAtIndex:0];}
 [rows addObject:[@{@"start":start}mutableCopy]];state[@"current"]=start[@"run_id"];
 return [self write:state error:error]?start:nil;
}
- (NSDictionary *)current:(NSError **)error{NSMutableDictionary *state=[self read:error];for(NSDictionary *row in state[@"runs"])if([row[@"start"][@"run_id"]isEqual:state[@"current"]])return row;return nil;}
- (BOOL)observeSave:(NSDictionary *)save error:(NSError **)error{
 NSMutableDictionary *state=[self read:error];if(!state)return NO;
 for(NSMutableDictionary *row in state[@"runs"])if([row[@"start"][@"run_id"]isEqual:state[@"current"]]){
  if(row[@"completion"])return YES;
  id stage=save[@"last_stage_id"],seconds=save[@"elapsed_time"],clear=save[@"quest_clear"];
  if(!number(stage,1,INT32_MAX)||[stage longLongValue]/100!=[row[@"start"][@"quest_id"]longLongValue]||
   ![clear isKindOfClass:NSNumber.class]||[clear doubleValue]!=[clear intValue]||[clear intValue]<0||[clear intValue]>1||![seconds isKindOfClass:NSNumber.class]||!isfinite([seconds doubleValue])||[seconds doubleValue]<=0||[seconds doubleValue]>86400){if(error)*error=invalidRankRun();return NO;}
  row[@"save"]=@{@"last_stage_id":stage,@"elapsed_time":seconds,@"quest_clear":clear};return [self write:state error:error];
 }return NO;
}
- (NSDictionary *)completeQuest:(NSNumber *)quest difficulty:(NSNumber *)difficulty elapsed:(NSNumber *)elapsed error:(NSError **)error{
 NSMutableDictionary *state=[self read:error];if(!state)return nil;
 for(NSMutableDictionary *row in state[@"runs"])if([row[@"start"][@"run_id"]isEqual:state[@"current"]]){
  if(![row[@"start"][@"quest_id"]isEqual:quest]||![row[@"start"][@"difficulty"]isEqual:difficulty])return nil;
  NSDictionary *save=row[@"save"];double seconds=[save[@"elapsed_time"]doubleValue];
  if(!save||!isfinite([elapsed doubleValue])||fabs(seconds-[elapsed doubleValue])>0.1)return nil;
  NSDictionary *completion=@{@"run_id":row[@"start"][@"run_id"],@"outcome":[save[@"quest_clear"]boolValue]?@"success":@"failed",@"duration_ms":@((long long)llround(seconds*1000))};
  if(!SAOValidQuestRankCompletion(completion)||(row[@"completion"]&&![row[@"completion"]isEqual:completion]))return nil;
  row[@"completion"]=completion;return [self write:state error:error]?[row copy]:nil;
 }return nil;
}
- (NSArray *)pending:(NSError **)error{NSMutableDictionary *state=[self read:error];if(!state)return nil;NSMutableArray *out=[NSMutableArray array];for(NSDictionary *row in state[@"runs"])if(row[@"completion"]&&![row[@"delivered"]isEqual:@YES])[out addObject:row];return out;}
- (BOOL)delivered:(NSString *)run error:(NSError **)error{NSMutableDictionary *state=[self read:error];if(!state)return NO;for(NSMutableDictionary *row in state[@"runs"])if([row[@"start"][@"run_id"]isEqual:run]&&row[@"completion"]){row[@"delivered"]=@YES;return [self write:state error:error];}return NO;}
@end
