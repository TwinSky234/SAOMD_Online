#pragma once
#import <Foundation/Foundation.h>
// Original build609 final-step table edf25c (types1..16). Types17..19
// follow the original55544c default step0. These are completion records,
// never instructions to advance a guide or release a feature.
inline NSNumber *SAOOriginalGuideFinalStep(unsigned type){
 static const unsigned steps[]={8,7,2,5,1,1,4,1,4,2,1,5,2,2,1,3};
 return type>=1&&type<=19?@(type<=16?steps[type-1]:0):nil;
}
inline NSArray *SAOCompletedNativeGuides(NSDictionary *state,NSString *owner,NSDictionary *preferences){
 if(![state[@"owner"]isEqual:owner]||![state[@"phase"]isEqual:@"ACCOUNT_BOUND"]||
    ![state[@"original_flow_revision"]isEqual:@1]||![state[@"original_registration"][@"player_id"]isEqual:owner])return @[];
 NSMutableArray *out=[NSMutableArray array];NSMutableSet *seen=[NSMutableSet set];
 for(NSDictionary *row in state[@"tutorial_progress"]){
  NSNumber *kind=row[@"tutorial_type"];
  if(![kind isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)kind)==CFBooleanGetTypeID()||
     [kind doubleValue]!=[kind unsignedIntValue])continue;
  if([seen containsObject:kind])return @[];[seen addObject:kind];
  // Scout guides keep their independent receipt/inventory verification.
  if([kind isEqual:@3]||[kind isEqual:@15]||[row[@"clear_state"]boolValue]||
     [state[@"tutorial_ids"]containsObject:kind]||![row[@"tutorial_version"]isEqual:@1])continue;
  auto last=SAOOriginalGuideFinalStep(kind.unsignedIntValue);if(!last)continue;
  id flag=preferences[[NSString stringWithFormat:@"tutorial_clear_state_%u",kind.unsignedIntValue]];
  if(![flag isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)flag)!=CFBooleanGetTypeID()||![flag boolValue])continue;
  id step=row[@"step"];
  if(![step isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)step)==CFBooleanGetTypeID()||
     [step doubleValue]!=[step longLongValue]||[step longLongValue]<0||[step longLongValue]>last.longLongValue)continue;
  [out addObject:@{@"tutorial_type":kind,@"tutorial_version":@1,@"step":last,@"clear_state":@1}];
 }
 return [out copy];
}
