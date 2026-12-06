#import "../backend/SAORequestContract.h"
#include <cstdio>
// Link this Objective-C++ caller against the separately compiled Objective-C
// implementation, as the device claim service does. Unit tests compiled wholly
// as Objective-C cannot detect a mismatched C++ linkage declaration.
int main(){@autoreleasepool{
  if(SAOValidMutation(@"unsupported",@{})||SAOValidRequestKey(@"unsupported",@"invalid")||
     SAOValidStoryReply(@{},@{},@"invalid")||SAOValidStoryObjectiveSelection(@{})||SAOValidStoryObjectiveReply(@{},@"invalid"))return 1;
  std::puts("PASS: five Objective-C request contracts link from Objective-C++ callers.");
}return 0;}
