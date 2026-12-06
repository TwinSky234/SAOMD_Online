#import "SAOTutorialState.h"
#import <CoreFoundation/CoreFoundation.h>
static BOOL number(id n,unsigned long long low,unsigned long long high){return [n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&[n doubleValue]>=low&&[n doubleValue]<=high&&[n doubleValue]==[n longLongValue];}
NSArray *SAOOriginalTutorialRows(NSDictionary *snapshot){
  if(![snapshot isKindOfClass:NSDictionary.class]||![snapshot[@"tutorial_ids"] isKindOfClass:NSArray.class]||![snapshot[@"tutorial_progress"] isKindOfClass:NSArray.class])return nil;
  NSArray *ids=snapshot[@"tutorial_ids"],*rows=snapshot[@"tutorial_progress"];
  if(ids.count>512||rows.count>128||[NSSet setWithArray:ids].count!=ids.count)return nil;
  for(id identifier in ids)if(!number(identifier,1,UINT32_MAX))return nil;
  NSMutableSet *seen=[NSMutableSet set],*cleared=[NSMutableSet set];
  NSMutableArray *out=[NSMutableArray array];
  for(id row in rows){
    if(![row isKindOfClass:NSDictionary.class]||[row count]!=4||!number(row[@"tutorial_type"],1,UINT32_MAX)||
      !number(row[@"tutorial_version"],0,INT32_MAX)||!number(row[@"step"],0,INT32_MAX)||!number(row[@"clear_state"],0,1)||
      [seen containsObject:row[@"tutorial_type"]])return nil;
    [seen addObject:row[@"tutorial_type"]];if([row[@"clear_state"] intValue])[cleared addObject:row[@"tutorial_type"]];
    [out addObject:@{@"tutorial_type":row[@"tutorial_type"],@"tutorial_version":row[@"tutorial_version"],@"step":row[@"step"],@"clear_state":row[@"clear_state"]}];
  }
  if(![cleared isEqual:[NSSet setWithArray:ids]])return nil;
  [out sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [a[@"tutorial_type"] compare:b[@"tutorial_type"]];}];
  return [out copy];
}
