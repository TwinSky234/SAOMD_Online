#import "../native/PublicNoticePolicy.h"
#include <stdio.h>
#include <stdlib.h>
static unsigned checks;static void require(BOOL v){++checks;if(!v)abort();}
int main(){@autoreleasepool{
 require(SAOPublicNoticeURLAllowed(SAOPublicNoticeURL()));
 require(SAOPublicNoticeURLAllowed([NSURL URLWithString:@"announcement-detail?id=1" relativeToURL:SAOPublicNoticeURL()]));
 for(NSString *s in @[@"http://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-notices/announcement",@"https://example.com/functions/v1/saomd-notices/announcement",@"https://user@dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-notices/announcement",@"https://dwttylsjxqgpukszxayf.supabase.co:444/functions/v1/saomd-notices/announcement",@"https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-api/v1/me",@"file:///private/saves",@"javascript:alert(1)"]){require(!SAOPublicNoticeURLAllowed([NSURL URLWithString:s]));}
 printf("PASS: %u public Notices URL, private API isolation and foreign-route rejection checks.\n",checks);
}return 0;}
