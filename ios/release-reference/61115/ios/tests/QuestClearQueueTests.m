#import "../backend/SAOQuestClearQueue.h"
#import "../backend/SAORequestContract.h"
#include <stdio.h>
static unsigned checks;static void need(BOOL v){if(!v)abort();++checks;}
int main(){@autoreleasepool{
 NSURL *root=[[NSURL fileURLWithPath:NSTemporaryDirectory()]URLByAppendingPathComponent:[@"saomd-quest-queue-"stringByAppendingString:NSUUID.UUID.UUIDString]];
 NSString *owner=@"11111111-1111-4111-8111-111111111111";
 SAOQuestClearQueue *q=[[SAOQuestClearQueue alloc]initWithDirectory:root owner:owner];need(q!=nil);NSError *error=nil;
 need(![q head:&error]&&!error);need([q completed:&error].count==0);need(![NSFileManager.defaultManager fileExistsAtPath:root.path]);
 NSMutableDictionary *first=[@{@"quest_id":@1001001,@"native_stage_id":@100100101,@"clear_kind":@"battle"}mutableCopy];
 need([q enqueue:first error:&error]);NSDictionary *saved=[first copy];first[@"quest_id"]=@1002001;need([[q head:&error]isEqual:saved]);
 NSDictionary *story=@{@"quest_id":@1002002,@"native_stage_id":NSNull.null,@"clear_kind":@"story"};
 need([q enqueue:story error:&error]);need([q enqueue:saved error:&error]);
 q=[[SAOQuestClearQueue alloc]initWithDirectory:root owner:owner];need([[q head:&error]isEqual:saved]);
 need(![q completeHead:story error:&error]);error=nil;need([q completeHead:saved error:&error]);need([[q head:&error]isEqual:story]);
 need([q completeHead:saved error:&error]);need([q completed:&error].count==1);need([q enqueue:saved error:&error]);need([[q head:&error]isEqual:story]);
 need([q completeHead:story error:&error]);need(![q head:&error]);need([q completed:&error].count==2);
 SAOQuestClearQueue *other=[[SAOQuestClearQueue alloc]initWithDirectory:root owner:@"22222222-2222-4222-8222-222222222222"];need(![other head:&error]);need([other completed:&error].count==0);
 need(![q enqueue:@{@"quest_id":@1,@"native_stage_id":@2,@"clear_kind":@"battle"}error:&error]);
 error=nil;need([q recordObjectiveStage:@100100101 slots:@[@1]error:&error]);
 need([q recordObjectiveStage:@100100101 slots:@[@1,@2]error:&error]);
 NSDictionary *witness=@{@"stage_id":@100100101,@"slots":@[@1,@2]};
 need([[q pendingObjectives:&error]isEqual:@[witness]]);need([q deliveredObjectives:&error].count==0);
 q=[[SAOQuestClearQueue alloc]initWithDirectory:root owner:owner];need([[q pendingObjectives:&error]isEqual:@[witness]]);
 need([q acknowledgeObjectives:@{@"stage_id":@100100101,@"slots":@[@1]}error:&error]);
 need([[q pendingObjectives:&error]isEqual:@[@{@"stage_id":@100100101,@"slots":@[@2]}]]);
 need(![q acknowledgeObjectives:@{@"stage_id":@100100101,@"slots":@[@3]}error:&error]);error=nil;
 need([q acknowledgeObjectives:witness error:&error]);need([q acknowledgeObjectives:witness error:&error]);
 need([q pendingObjectives:&error].count==0&&[[q deliveredObjectives:&error]isEqual:@[witness]]);
 need([other pendingObjectives:&error].count==0&&[other deliveredObjectives:&error].count==0);
 for(NSArray *invalid in @[@[],@[@YES],@[@0],@[@4],@[@1,@1],@[@2,@1]]){need(![q recordObjectiveStage:@100100101 slots:invalid error:&error]);error=nil;}
 need(![q recordObjectiveStage:@100100103 slots:@[@1]error:&error]);error=nil;
 need(SAOValidStoryObjectiveSelection(witness));need(!SAOValidStoryObjectiveSelection(@{@"stage_id":@100100101,@"slots":@[@YES]}));
 NSMutableDictionary *reply=[@{@"scope":@"registered-mission-gift-reply",@"player_id":owner,@"operation":@"bonus",@"version":@1,@"build":@555,@"accepted":@YES,@"formation_changes":@NO}mutableCopy];
 need(SAOValidStoryObjectiveReply(reply,owner));reply[@"accepted"]=@1;need(!SAOValidStoryObjectiveReply(reply,owner));
 reply[@"accepted"]=@YES;need(!SAOValidStoryObjectiveReply(reply,@"wrong-owner"));
 need([other enqueueBattle:saved objectiveSlots:@[@1,@2]error:&error]);
 other=[[SAOQuestClearQueue alloc]initWithDirectory:root owner:@"22222222-2222-4222-8222-222222222222"];
 need([[other head:&error]isEqual:saved]&&[[other pendingObjectives:&error]isEqual:@[witness]]);
 need([other enqueueBattle:saved objectiveSlots:@[@1,@2]error:&error]);need([[other pendingObjectives:&error]isEqual:@[witness]]);
 need(![other enqueueBattle:story objectiveSlots:@[@1]error:&error]);error=nil;need([[other head:&error]isEqual:saved]);
 NSURL *file=[root URLByAppendingPathComponent:[owner stringByAppendingString:@".json"]];need([@"{}"writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:nil]);error=nil;
 need(![q completed:&error]&&error);error=nil;need(![q enqueue:saved error:&error]&&error);
 need([NSFileManager.defaultManager removeItemAtURL:root error:nil]);
 printf("PASS: %u quest-clear queue durability, restart, order, duplicate, owner isolation and corruption checks; no game accounts.\n",checks);
}return 0;}
