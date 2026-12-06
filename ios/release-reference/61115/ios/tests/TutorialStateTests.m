#import "../backend/SAOTutorialState.h"
#include <stdio.h>
static unsigned checks;static void require(BOOL v){if(!v)abort();++checks;}
int main(){@autoreleasepool{
 NSDictionary *three=@{@"tutorial_type":@3,@"tutorial_version":@1,@"step":@4,@"clear_state":@1},*seven=@{@"tutorial_type":@7,@"tutorial_version":@2,@"step":@8,@"clear_state":@1};
 NSDictionary *snapshot=@{@"tutorial_ids":@[@3,@7],@"tutorial_progress":@[seven,three]};
 require([SAOOriginalTutorialRows(snapshot) isEqual:@[three,seven]]);
 require([SAOOriginalTutorialRows(@{@"tutorial_ids":@[],@"tutorial_progress":@[]}) isEqual:@[]]);
 require(!SAOOriginalTutorialRows(@{@"tutorial_ids":@[@3,@7],@"tutorial_progress":@[]}));
 require(!SAOOriginalTutorialRows(@{@"tutorial_ids":@[@3,@7],@"tutorial_progress":@[@3,@7]}));
 require(!SAOOriginalTutorialRows(@{@"tutorial_ids":@[@3],@"tutorial_progress":@[three,seven]}));
 require(!SAOOriginalTutorialRows(@{@"tutorial_ids":@[@3,@3],@"tutorial_progress":@[three]}));
 require(!SAOOriginalTutorialRows(@{@"tutorial_ids":@[@3],@"tutorial_progress":@[three,three]}));
 for(NSDictionary *change in @[@{@"step":@YES},@{@"clear_state":@2},@{@"tutorial_version":@-1},@{@"tutorial_type":@0},@{@"unexpected":@1}]){
  NSMutableDictionary *bad=[three mutableCopy];[bad addEntriesFromDictionary:change];require(!SAOOriginalTutorialRows(@{@"tutorial_ids":@[@3],@"tutorial_progress":@[bad]}));
 }
 NSMutableDictionary *active=[seven mutableCopy];active[@"clear_state"]=@0;
 require([SAOOriginalTutorialRows(@{@"tutorial_ids":@[@3],@"tutorial_progress":@[three,active]}) isEqual:@[three,active]]);
 require([three[@"step"] isEqual:@4]&&[seven[@"step"] isEqual:@8]);
 printf("PASS: %u original tutorial row shape, version/step, completed-ID consistency and active-guide checks.\n",checks);
}return 0;}
