#pragma once
#import <Foundation/Foundation.h>
#import "../backend/SAOWeaponScoutJournal.h"
// Build609's TutorialEquipmentLotteryLayer (263040) writes clear_state_15
// after receiving the original result. TutorialManager's progress refresh
// (555300) resets non-opening tutorial_step_* to zero, so zero is not evidence
// of an unfinished draw. The original final-step table edf25c assigns type15
// step1. Preserve that result only with its validated, delivered receipt and
// the exact granted native equipment still belonging to this owner.
inline NSDictionary *SAOCompletedEquipmentGuide(NSDictionary *state,NSString *owner,
    NSDictionary *preferences,NSDictionary *transaction,NSString *nativeOwner,NSArray *equipment){
 if(![state[@"phase"]isEqual:@"ACCOUNT_BOUND"]||![state[@"owner"]isEqual:owner]||
    ![state[@"original_flow_revision"]isEqual:@1]||![state[@"original_registration"][@"player_id"]isEqual:owner]||
    ![transaction[@"phase"]isEqual:@"DELIVERED"]||![transaction[@"owner"]isEqual:owner]||
    ![transaction[@"request"][@"mode"]isEqual:@"tutorial-equipment-v1"]||
    ![transaction[@"request"][@"native_owner"]isEqual:nativeOwner])return nil;
 id flag=preferences[@"tutorial_clear_state_15"];
 if(![flag isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)flag)!=CFBooleanGetTypeID()||![flag boolValue])return nil;
 NSDictionary *started=nil;
 for(NSDictionary *row in state[@"tutorial_progress"])if([row[@"tutorial_type"]isEqual:@15]){if(started)return nil;started=row;}
 if(!started||![started[@"tutorial_version"]isEqual:@1]||[started[@"clear_state"]boolValue]||
    ![started[@"step"]isKindOfClass:NSNumber.class]||[started[@"step"]longLongValue]>1)return nil;
 auto after=SAOWeaponScoutExpectedWitness(transaction[@"request"],transaction[@"receipt"],owner);
 if(!after||[transaction[@"receipt"][@"results"]count]!=1)return nil;
 NSDictionary *reward=transaction[@"receipt"][@"results"][0];unsigned matches=0;
 for(NSDictionary *row in equipment)if([row[@"id"]isEqual:reward[@"native_id"]]){
  if(![row[@"master_equipment_id"]isEqual:reward[@"master_equipment_id"]])return nil;++matches;
 }
 if(matches!=1)return nil;
 return @{@"tutorial_type":@15,@"tutorial_version":@1,@"step":@1,@"clear_state":@1};
}
