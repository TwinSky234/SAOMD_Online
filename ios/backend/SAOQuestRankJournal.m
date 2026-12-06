#import "SAOQuestRankJournal.h"
#import "SAORequestContract.h"
#import <TargetConditionals.h>
#import <math.h>
static NSError *invalidRankRun(void){return [NSError errorWithDomain:@"org.saomd.quest-rank" code:1 userInfo:nil];}
static const uint32_t firstShadowyCheckpoint=4801001,lastShadowyCheckpoint=4801040;
static BOOL number(id n,long long low,long long high){return [n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&[n doubleValue]==[n longLongValue]&&[n longLongValue]>=low&&[n longLongValue]<=high;}
static BOOL validDrops(NSArray *drops){
 if(![drops isKindOfClass:NSArray.class]||drops.count>512)return NO;
 for(id entry in drops)if(!number(entry,1,INT32_MAX))return NO;
 return YES;
}
static BOOL validObjectiveEvidence(id evidence){
 if(![evidence isKindOfClass:NSDictionary.class]||[evidence count]!=2||!number(evidence[@"deaths"],0,1000))return NO;
 id all=evidence[@"all_enemies_defeated"];
 return [all isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)all)==CFBooleanGetTypeID();
}
static BOOL pendingRanking(NSDictionary *row){return row[@"ranking"]&&![row[@"ranking_delivered"]isEqual:@YES];}
static BOOL validCombatScore(id score){
 return [score isKindOfClass:NSDictionary.class]&&[score count]==3&&
  number(score[@"enemy_damage"],1,INT32_MAX)&&number(score[@"player_damage"],0,INT32_MAX)&&
  number(score[@"native_score"],0,INT32_MAX);
}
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
   (row[@"save"]&&(![row[@"save"]isKindOfClass:NSDictionary.class]||(row[@"save"][@"native_drops"]&&!validDrops(row[@"save"][@"native_drops"]))||
    (row[@"save"][@"objective_evidence"]&&!validObjectiveEvidence(row[@"save"][@"objective_evidence"]))||
    (row[@"save"][@"combat_score"]&&!validCombatScore(row[@"save"][@"combat_score"]))))||
   (row[@"ranking"]&&(![row[@"ranking"]isKindOfClass:NSDictionary.class]||!number(row[@"ranking"][@"event_id"],1,UINT32_MAX)||
    !number(row[@"ranking"][@"event_points"],0,1000000)))||
   (row[@"completion"]&&(!SAOValidQuestRankCompletion(row[@"completion"])||![row[@"completion"][@"run_id"]isEqual:row[@"start"][@"run_id"]]))){ok=NO;break;}
  [seen addObject:row[@"start"][@"run_id"]];
 }
 if(!ok){if(error)*error=invalidRankRun();return nil;}return state;
}
- (BOOL)write:(NSDictionary *)state error:(NSError **)error{
 NSData *data=[NSJSONSerialization dataWithJSONObject:state options:NSJSONWritingSortedKeys error:error];
 while(data.length>1048576&&[state[@"runs"]count]>1){NSMutableArray *runs=state[@"runs"];NSUInteger found=NSNotFound;
  for(NSUInteger i=0;i<runs.count;++i){NSDictionary *row=runs[i];if(![row[@"start"][@"run_id"]isEqual:state[@"current"]]&&(!row[@"completion"]||([row[@"delivered"]isEqual:@YES]&&!pendingRanking(row)))){found=i;break;}}
  if(found==NSNotFound)break;[runs removeObjectAtIndex:found];data=[NSJSONSerialization dataWithJSONObject:state options:NSJSONWritingSortedKeys error:error];
 }
 if(!data||data.length>1048576||![NSFileManager.defaultManager createDirectoryAtURL:_file.URLByDeletingLastPathComponent withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:error])return NO;
 NSDataWritingOptions flags=NSDataWritingAtomic;
#if TARGET_OS_IOS
 flags|=NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication;
#endif
 return [data writeToURL:_file options:flags error:error];
}
- (NSDictionary *)beginQuest:(NSNumber *)quest difficulty:(NSNumber *)difficulty error:(NSError **)error{
 return [self beginQuest:quest difficulty:difficulty gameplayContext:nil error:error];
}
- (NSDictionary *)beginQuest:(NSNumber *)quest difficulty:(NSNumber *)difficulty gameplayContext:(NSDictionary *)context error:(NSError **)error{
 NSMutableDictionary *start=[@{@"run_id":NSUUID.UUID.UUIDString.lowercaseString,@"quest_id":quest,@"difficulty":difficulty} mutableCopy];
 if(context[@"guild_castle_session"]||context[@"guild_ranking_session"])
  start[@"coop_session"]=context[@"guild_castle_session"]?:context[@"guild_ranking_session"];
 if(!SAOValidQuestRankStart(start)){if(error)*error=invalidRankRun();return nil;}
 NSMutableDictionary *state=[self read:error];if(!state)return nil;NSMutableArray *rows=state[@"runs"];
 // Only completed+delivered or abandoned uncompleted entries can be retired.
 while(rows.count>=1000){id row=rows.firstObject;if(row[@"completion"]&&(![row[@"delivered"]isEqual:@YES]||pendingRanking(row))){if(error)*error=invalidRankRun();return nil;}[rows removeObjectAtIndex:0];}
 NSMutableDictionary *row=[@{@"start":start}mutableCopy];if(context){
  if(![context isKindOfClass:NSDictionary.class]||![context[@"player_id"]isEqual:_owner]||![context[@"party"]isKindOfClass:NSArray.class]||[context[@"party"]count]<1||[context[@"party"]count]>3){if(error)*error=invalidRankRun();return nil;}
  row[@"gameplay_context"]=context;
 }
 [rows addObject:row];state[@"current"]=start[@"run_id"];
 return [self write:state error:error]?start:nil;
}
- (NSDictionary *)current:(NSError **)error{NSMutableDictionary *state=[self read:error];for(NSDictionary *row in state[@"runs"])if([row[@"start"][@"run_id"]isEqual:state[@"current"]])return row;return nil;}
- (BOOL)observeSave:(NSDictionary *)save error:(NSError **)error{
 return [self observeSave:save nativeDrops:nil error:error];
}
- (BOOL)observeSave:(NSDictionary *)save nativeDrops:(NSArray<NSNumber *> *)drops error:(NSError **)error{
 NSMutableDictionary *state=[self read:error];if(!state)return NO;
 for(NSMutableDictionary *row in state[@"runs"])if([row[@"start"][@"run_id"]isEqual:state[@"current"]]){
  if(row[@"completion"])return YES;
  id stage=save[@"last_stage_id"],seconds=save[@"elapsed_time"],clear=save[@"quest_clear"];
  if(!number(stage,1,INT32_MAX)||[stage longLongValue]/100!=[row[@"start"][@"quest_id"]longLongValue]||
   ![clear isKindOfClass:NSNumber.class]||[clear doubleValue]!=[clear intValue]||[clear intValue]<0||[clear intValue]>1||![seconds isKindOfClass:NSNumber.class]||!isfinite([seconds doubleValue])||[seconds doubleValue]<=0||[seconds doubleValue]>86400){if(error)*error=invalidRankRun();return NO;}
  NSMutableArray *defeated=[NSMutableArray array];NSMutableSet *seen=[NSMutableSet set];id stages=save[@"stage_status"];
  BOOL validStages=[stages isKindOfClass:NSArray.class]&&[stages count]>0&&[stages count]<=1000;
  BOOL allDefeated=validStages,sawEnemy=NO;
  if(validStages)for(id part in stages){if(![part isKindOfClass:NSDictionary.class]){allDefeated=NO;continue;}
   id stageID=part[@"id"]?:part[@"stage_id"];if(!number(stageID,1,INT32_MAX))stageID=@0;id enemies=part[@"enemy_status"];
   if(![enemies isKindOfClass:NSArray.class]||[enemies count]>10000){allDefeated=NO;continue;}
   for(id enemy in enemies){
    sawEnemy=YES;
    if(![enemy isKindOfClass:NSDictionary.class]||!number(enemy[@"hp"],INT32_MIN,0)){allDefeated=NO;continue;}
    if(!number(enemy[@"id"],1,INT32_MAX))continue;
    NSString *key=[NSString stringWithFormat:@"%@:%@",stageID,enemy[@"id"]];if([seen containsObject:key])continue;[seen addObject:key];
    if(defeated.count<10000)[defeated addObject:@{@"stage_id":stageID,@"enemy_id":enemy[@"id"]}];
   }
  }
  NSMutableDictionary *record=[@{@"last_stage_id":stage,@"elapsed_time":seconds,@"quest_clear":clear,@"defeated":defeated}mutableCopy];
  if([save[@"ranking_native_clear"]isEqual:@YES]&&[clear isEqual:@1]){
   record[@"ranking_native_clear"]=@YES;
   if(number(save[@"ranking_event_id"],1,UINT32_MAX))record[@"ranking_event_id"]=save[@"ranking_event_id"];
  }
  if(number(save[@"dead_count"],0,1000))record[@"objective_evidence"]=@{@"deaths":save[@"dead_count"],@"all_enemies_defeated":allDefeated&&sawEnemy?@YES:@NO};
  NSDictionary *guild=save[@"guild_combat"];
  if([guild isKindOfClass:NSDictionary.class]&&number(guild[@"parries"],0,100000)&&number(guild[@"combo"],0,100000))
   record[@"guild_combat"]=[guild copy];
  NSDictionary *score=save[@"enemy_damage"]&&save[@"player_damage"]&&save[@"event_score"]?
   @{@"enemy_damage":save[@"enemy_damage"],@"player_damage":save[@"player_damage"],@"native_score":save[@"event_score"]}:nil;
  if(validCombatScore(score))record[@"combat_score"]=score;
  if(validDrops(drops))record[@"native_drops"]=[drops copy];
  else if(row[@"save"][@"native_drops"])record[@"native_drops"]=row[@"save"][@"native_drops"];
  row[@"save"]=record;return [self write:state error:error];
 }return NO;
}
- (NSDictionary *)completeQuest:(NSNumber *)quest difficulty:(NSNumber *)difficulty elapsed:(NSNumber *)elapsed error:(NSError **)error{
 return [self completeQuest:quest difficulty:difficulty elapsed:elapsed nativeDrops:nil error:error];
}
- (NSDictionary *)completeQuest:(NSNumber *)quest difficulty:(NSNumber *)difficulty elapsed:(NSNumber *)elapsed nativeDrops:(NSArray<NSNumber *> *)drops error:(NSError **)error{
 return [self completeQuest:quest difficulty:difficulty elapsed:elapsed nativeDrops:drops eventID:0 eventPoints:0 error:error];
}
- (NSDictionary *)completeQuest:(NSNumber *)quest difficulty:(NSNumber *)difficulty elapsed:(NSNumber *)elapsed nativeDrops:(NSArray<NSNumber *> *)drops eventID:(uint32_t)event eventPoints:(uint32_t)points error:(NSError **)error{
 NSMutableDictionary *state=[self read:error];if(!state)return nil;
 for(NSMutableDictionary *row in state[@"runs"])if([row[@"start"][@"run_id"]isEqual:state[@"current"]]){
  if(![row[@"start"][@"quest_id"]isEqual:quest]||![row[@"start"][@"difficulty"]isEqual:difficulty])return nil;
  NSDictionary *save=row[@"save"];double seconds=[save[@"elapsed_time"]doubleValue];
  if(!save||!isfinite([elapsed doubleValue])||fabs(seconds-[elapsed doubleValue])>0.1)return nil;
  NSMutableDictionary *completion=[@{@"run_id":row[@"start"][@"run_id"],@"outcome":[save[@"quest_clear"]boolValue]?@"success":@"failed",@"duration_ms":@((long long)llround(seconds*1000))}mutableCopy];
  if((quest.unsignedIntValue>=firstShadowyCheckpoint&&quest.unsignedIntValue<=lastShadowyCheckpoint)||row[@"start"][@"coop_session"])
   completion[@"last_stage_id"]=save[@"last_stage_id"];
  if(!SAOValidQuestRankCompletion(completion)||(row[@"completion"]&&![row[@"completion"]isEqual:completion]))return nil;
  if(!row[@"completion"]&&validDrops(drops)){
   NSMutableDictionary *confirmed=[save mutableCopy];
   confirmed[@"native_drops"]=[drops copy];
   row[@"save"]=confirmed;
  }
  if(!row[@"completion"]&&event&&points<=1000000&&[save[@"quest_clear"]boolValue]&&validCombatScore(save[@"combat_score"])){
   NSMutableDictionary *ranking=[save[@"combat_score"]mutableCopy];
   ranking[@"event_id"]=@(event);ranking[@"event_points"]=@(points);row[@"ranking"]=ranking;
  }
  row[@"completion"]=completion;return [self write:state error:error]?[row copy]:nil;
 }return nil;
}
- (NSDictionary *)completeObservedClear:(NSString *)run error:(NSError **)error {
 NSDictionary *row=[self current:error];
 NSDictionary *start=row[@"start"],*save=row[@"save"];
 if(!run||![start[@"run_id"]isEqual:run]||row[@"completion"]||![save[@"ranking_native_clear"]isEqual:@YES]||![save[@"quest_clear"]isEqual:@1])return nil;
 return [self completeQuest:start[@"quest_id"] difficulty:start[@"difficulty"] elapsed:save[@"elapsed_time"]
  nativeDrops:nil eventID:[save[@"ranking_event_id"]unsignedIntValue] eventPoints:0 error:error];
}
- (NSDictionary *)recoverInterruptedShadowyCastleClear:(NSError **)error{
 NSDictionary *row=[self current:error],*start=row[@"start"],*save=row[@"save"],*context=row[@"gameplay_context"];
 if(row[@"completion"]||![start[@"difficulty"]isEqual:@1]||![save[@"quest_clear"]isEqual:@1]||
    ![context isKindOfClass:NSDictionary.class]||![context[@"player_id"]isEqual:_owner])return nil;
 uint32_t quest=[start[@"quest_id"]unsignedIntValue];
 if(quest<firstShadowyCheckpoint||quest>lastShadowyCheckpoint)return nil;
 // The original checkpoints alternate three and two floors.
 uint32_t finalStage=quest*100+((quest-firstShadowyCheckpoint)%2?2:3);
 if(!number(save[@"last_stage_id"],finalStage,finalStage))return nil;
 NSArray *party=context[@"party"];
 if(![party isKindOfClass:NSArray.class]||party.count==0||party.count>3)return nil;
 NSMutableSet *seen=[NSMutableSet setWithCapacity:party.count];
 for(id member in party){
  if(!number(member,1,INT32_MAX)||[seen containsObject:member])return nil;
  [seen addObject:member];
 }
 return [self completeQuest:start[@"quest_id"] difficulty:start[@"difficulty"] elapsed:save[@"elapsed_time"] error:error];
}
- (NSArray *)pending:(NSError **)error{NSMutableDictionary *state=[self read:error];if(!state)return nil;NSMutableArray *out=[NSMutableArray array];for(NSDictionary *row in state[@"runs"])if(row[@"completion"]&&![row[@"delivered"]isEqual:@YES])[out addObject:row];return out;}
- (NSArray *)pendingRanking:(NSError **)error {
 NSMutableDictionary *state=[self read:error];if(!state)return nil;NSMutableArray *out=[NSMutableArray array];
 for(NSDictionary *row in state[@"runs"])if([row[@"delivered"]isEqual:@YES]&&pendingRanking(row))[out addObject:row];
 return out;
}
- (BOOL)deliveredRanking:(NSString *)run error:(NSError **)error {
 NSMutableDictionary *state=[self read:error];if(!state)return NO;
 for(NSMutableDictionary *row in state[@"runs"])if([row[@"start"][@"run_id"]isEqual:run]&&[row[@"delivered"]isEqual:@YES]&&row[@"ranking"]){
  row[@"ranking_delivered"]=@YES;return [self write:state error:error];
 }return NO;
}
- (BOOL)delivered:(NSString *)run error:(NSError **)error{NSMutableDictionary *state=[self read:error];if(!state)return NO;for(NSMutableDictionary *row in state[@"runs"])if([row[@"start"][@"run_id"]isEqual:run]&&row[@"completion"]){row[@"delivered"]=@YES;return [self write:state error:error];}return NO;}
- (BOOL)discardDeniedRun:(NSString *)run error:(NSError **)error{
 NSMutableDictionary *state=[self read:error];if(!state)return NO;
 NSMutableArray *rows=state[@"runs"];
 NSUInteger index=[rows indexOfObjectPassingTest:^BOOL(id row,NSUInteger i,BOOL *stop){
  return [row[@"start"][@"run_id"]isEqual:run]&&row[@"completion"]&&![row[@"delivered"]isEqual:@YES];
 }];
 if(index==NSNotFound)return NO;
 [rows removeObjectAtIndex:index];
 if([state[@"current"]isEqual:run])[state removeObjectForKey:@"current"];
 return [self write:state error:error];
}
@end
