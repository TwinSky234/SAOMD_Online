#pragma once
#import <Foundation/Foundation.h>
// Pure receipt conversion. Both profiles and the receipt must already belong
// to the same authenticated, journaled operation. This function makes no draw.
// Native maps are readbacks of the original roster, never IDs invented here.
NSDictionary *SAOScoutDrawData(NSDictionary *receipt,NSDictionary *selection,
    NSDictionary *before,NSDictionary *after,NSArray *nativeBefore,NSArray *nativeAfter);
