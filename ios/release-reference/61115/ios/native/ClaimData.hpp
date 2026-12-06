#pragma once
#import <Foundation/Foundation.h>
// Builds ONLY verified reward fields. No profile/party/formation snapshot can
// reach the original claim decoder through this adapter.
NSDictionary *SAOClaimNativeData(NSDictionary *reply,NSString *kind,NSArray *selection,BOOL all);

// Canonical read-only claim witnesses and the original consumer's expected
// after-state. Includes mission statuses and Gift count to distinguish a
// zero-currency claim from an unexecuted callback after a restart.
NSDictionary *SAOClaimWitness(NSDictionary *source);
NSDictionary *SAOClaimExpectedWitness(NSDictionary *reply,NSString *kind,NSArray *selection,BOOL all,NSDictionary *before);
