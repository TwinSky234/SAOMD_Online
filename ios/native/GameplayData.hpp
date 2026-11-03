#pragma once
#import <Foundation/Foundation.h>
// Pointer-free receipt projection. No GameApi, account creation or defaults write.
NSDictionary *SAOGameplayWitness(NSDictionary *snapshot,BOOL attributes=NO);
BOOL SAOValidGameplayReceipt(NSDictionary *receipt,NSString *owner);
NSDictionary *SAOGameplayProjectCheckpoint(NSDictionary *snapshot,NSDictionary *receipt,NSString *owner);
NSDictionary *SAOGameplayResourcePayload(NSDictionary *receipt);
