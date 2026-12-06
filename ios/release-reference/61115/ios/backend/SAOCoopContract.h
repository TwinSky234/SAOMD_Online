#import <Foundation/Foundation.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
BOOL SAOValidCoopRequest(NSDictionary *request);
BOOL SAOValidCoopReply(NSDictionary *reply,NSDictionary *request);
BOOL SAOValidMultiplayerIdentity(NSDictionary *reply,NSDictionary *owner);
// The wire contract uses a decimal NSString, not NSNumber. Zero is invalid.
uint32_t SAOMultiplayerWireUserID(NSDictionary *reply,NSDictionary *owner);
#ifdef __cplusplus
}
#endif
