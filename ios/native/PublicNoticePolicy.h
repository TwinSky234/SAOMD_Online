#import <Foundation/Foundation.h>
static inline NSURL *SAOPublicNoticeURL(void){return [NSURL URLWithString:@"https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-notices/announcement"];}
static inline BOOL SAOPublicNoticeURLAllowed(NSURL *url){
 if(![url.scheme.lowercaseString isEqual:@"https"]||![url.host.lowercaseString isEqual:SAOPublicNoticeURL().host]||url.user||url.password||url.port)return NO;
 return [@[@"/functions/v1/saomd-notices/announcement",@"/functions/v1/saomd-notices/announcement-detail"]containsObject:url.path];
}
