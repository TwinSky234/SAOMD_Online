#pragma once
#import <Foundation/Foundation.h>
// Pointer-free receipt projection. No GameApi, account creation or defaults write.
NSDictionary *SAOGameplayWitness(NSDictionary *snapshot,BOOL attributes=NO);
BOOL SAOValidGameplayReceipt(NSDictionary *receipt,NSString *owner);
BOOL SAOGameplayMatchesBefore(NSDictionary *witness,NSDictionary *validatedReceipt);
NSDictionary *SAOGameplayProjectCheckpoint(NSDictionary *snapshot,NSDictionary *receipt,NSString *owner);
NSDictionary *SAOGameplayResourcePayload(NSDictionary *receipt);
NSArray *SAOGameplayMaterialRecovery(NSArray *local,NSArray *saved);
