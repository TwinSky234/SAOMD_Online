#import <Foundation/Foundation.h>

// Exact allowlisted wire shapes. These do not authorize a native completion;
// only a separately verified original callback may initiate a request.
BOOL SAOValidMutation(NSString *path, NSDictionary *body);
BOOL SAOValidRequestKey(NSString *path, id key);
BOOL SAOValidStoryReply(NSDictionary *reply, NSDictionary *selection, NSString *owner);
