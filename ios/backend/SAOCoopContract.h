#import <Foundation/Foundation.h>
#ifdef __cplusplus
extern "C" {
#endif
BOOL SAOValidCoopRequest(NSDictionary *request);
BOOL SAOValidCoopReply(NSDictionary *reply,NSDictionary *request);
BOOL SAOValidMultiplayerIdentity(NSDictionary *reply,NSDictionary *owner);
#ifdef __cplusplus
}
#endif
