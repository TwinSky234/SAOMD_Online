#pragma once
#import <Foundation/Foundation.h>
// Builds ONLY verified reward fields. No profile/party/formation snapshot can
// reach the original claim decoder through this adapter.
NSDictionary *SAOClaimNativeData(NSDictionary *reply,NSString *kind,NSArray *selection,BOOL all);
