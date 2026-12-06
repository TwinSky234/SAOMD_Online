#import <Foundation/Foundation.h>
#include <stdint.h>
static inline NSURL *SAOPublicNoticeURL(void){return [NSURL URLWithString:@"https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-notices/announcement"];}
static inline NSURL *SAOEventNoticeURL(uint32_t eventID,BOOL rewards){
 if(!eventID||eventID>INT32_MAX)return nil;
 return [NSURL URLWithString:[NSString stringWithFormat:@"event-detail?id=%u&tab=%@",eventID,rewards?@"first":@"rules"] relativeToURL:SAOPublicNoticeURL()].absoluteURL;
}
static inline BOOL SAOPublicNoticeURLAllowed(NSURL *url){
 if(![url.scheme.lowercaseString isEqual:@"https"]||![url.host.lowercaseString isEqual:SAOPublicNoticeURL().host]||url.user||url.password||url.port)return NO;
 return [@[@"/functions/v1/saomd-notices/announcement",@"/functions/v1/saomd-notices/announcement-detail",@"/functions/v1/saomd-notices/event-detail"]containsObject:url.path];
}
