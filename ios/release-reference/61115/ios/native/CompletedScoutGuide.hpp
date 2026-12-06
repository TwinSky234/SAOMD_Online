#pragma once
#import <Foundation/Foundation.h>
// A grant alone is not a guide completion. Require the original native clear
// flag, its actual final step, a durable delivered receipt and the same native
// reward identity. Formation is intentionally absent: the following party
// guide may already have put the delivered character into a different slot.
inline NSDictionary *SAOCompletedScoutGuide(NSDictionary *state,NSString *owner,NSDictionary *preferences,NSDictionary *transaction,NSArray *roster){
 if(![state[@"phase"]isEqual:@"ACCOUNT_BOUND"]||![state[@"owner"]isEqual:owner]||
    ![state[@"original_flow_revision"]isEqual:@1]||![state[@"original_registration"][@"player_id"]isEqual:owner]||
    ![transaction[@"phase"]isEqual:@"DELIVERED"]||![transaction[@"owner"]isEqual:owner]||
    ![transaction[@"receipt"][@"player_id"]isEqual:owner])return nil;
 id flag=preferences[@"tutorial_clear_state_3"],step=preferences[@"tutorial_step_3"];
 if(![flag isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)flag)!=CFBooleanGetTypeID()||![flag boolValue]||
    ![step isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)step)==CFBooleanGetTypeID()||
    [step doubleValue]!=[step longLongValue]||[step longLongValue]<1||[step longLongValue]>10000)return nil;
 NSDictionary *started=nil;for(NSDictionary *row in state[@"tutorial_progress"])if([row[@"tutorial_type"]isEqual:@3]){if(started)return nil;started=row;}
 if(!started||[started[@"clear_state"]boolValue]||![started[@"tutorial_version"]isKindOfClass:NSNumber.class]||
    [started[@"tutorial_version"]longLongValue]<1||[started[@"step"]longLongValue]>[step longLongValue])return nil;
 NSDictionary *receipt=transaction[@"receipt"],*mapping=nil;
 for(NSDictionary *row in transaction[@"native_after"])if([row[@"character_id"]isEqual:receipt[@"master_id"]]&&[row[@"backend_owned_id"]isEqual:receipt[@"backend_owned_id"]]){if(mapping)return nil;mapping=row;}
 if(!mapping)return nil;unsigned matches=0;
 for(NSDictionary *row in roster)if([row[@"native_user_id"]isEqual:mapping[@"native_user_id"]]&&[row[@"character_id"]isEqual:mapping[@"character_id"]])++matches;
 if(matches!=1)return nil;
 return @{@"tutorial_type":@3,@"tutorial_version":started[@"tutorial_version"],@"step":step,@"clear_state":@1};
}
