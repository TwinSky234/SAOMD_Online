#import <Foundation/Foundation.h>
BOOL SAOValidCoopRequest(NSDictionary *request);
BOOL SAOValidCoopReply(NSDictionary *reply,NSDictionary *request);
BOOL SAOValidMultiplayerIdentity(NSDictionary *reply,NSDictionary *owner);
