#pragma once
#import <Foundation/Foundation.h>
// Pure receipt conversion. Both profiles and the receipt must already belong
// to the same authenticated, journaled operation. This function makes no draw.
// Conversion validates stable IDs but does not prove native delivery. The
// journal requires readbacks; the delivery adapter may use a proposed after-map
// only when it verifies the original roster after invoking the native consumer.
bool SAOScoutStepUpReceipt(NSDictionary *receipt, NSDictionary *selection);
bool SAOScoutPendingStepUp(NSDictionary *transaction);
NSDictionary *SAOScoutDrawData(NSDictionary *receipt,NSDictionary *selection,
    NSDictionary *before,NSDictionary *after,NSArray *nativeBefore,NSArray *nativeAfter);
// Stable proposal only; the native application journal persists it before use.
NSArray *SAOScoutNativeMapping(NSArray *before,NSDictionary *profile);
// Dedicated zero-cost tutorial receipt. This is not a paid-Scout selection and
// never converts an already-applied claim into another character grant.
NSDictionary *SAOTutorialScoutDrawData(NSDictionary *receipt,NSDictionary *before,
    NSDictionary *after,NSArray *nativeBefore,NSArray *nativeAfter);
