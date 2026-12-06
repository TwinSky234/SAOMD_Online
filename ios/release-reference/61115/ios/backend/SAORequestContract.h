#import <Foundation/Foundation.h>
FOUNDATION_EXPORT BOOL SAOValidQuestRankStart(NSDictionary *body);
FOUNDATION_EXPORT BOOL SAOValidQuestRankCompletion(NSDictionary *body);
FOUNDATION_EXPORT BOOL SAOValidQuestRankReply(NSDictionary *reply,NSString *owner);
FOUNDATION_EXPORT BOOL SAOValidStoryObjectiveSelection(NSDictionary *selection);
FOUNDATION_EXPORT BOOL SAOValidStoryObjectiveReply(NSDictionary *reply, NSString *owner);

// Exact allowlisted wire shapes. These do not authorize a native completion;
// only a separately verified original callback may initiate a request.
FOUNDATION_EXPORT BOOL SAOValidMutation(NSString *path, NSDictionary *body);
FOUNDATION_EXPORT BOOL SAOValidRequestKey(NSString *path, id key);
FOUNDATION_EXPORT BOOL SAOValidStoryReply(NSDictionary *reply, NSDictionary *selection, NSString *owner);
FOUNDATION_EXPORT BOOL SAOValidStoryProgress(NSDictionary *reply, NSString *owner);
