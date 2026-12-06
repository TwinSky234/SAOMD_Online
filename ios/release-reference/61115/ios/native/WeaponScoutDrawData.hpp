#pragma once
#import <Foundation/Foundation.h>
// Pure conversion to the original iOS LotteryResult payload. Validation uses
// the signed archive and immutable journal receipt; no network or save writes.
NSDictionary *SAOWeaponScoutDrawData(NSDictionary *request, NSDictionary *receipt,
                                   NSString *owner, NSDictionary *liveBefore);
