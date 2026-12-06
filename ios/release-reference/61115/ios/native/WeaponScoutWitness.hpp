#pragma once
#import <Foundation/Foundation.h>
// Pointer-free full checkpoint -> compact transaction witness. Does not alter
// wallet, models, defaults, equipment assignments, or the selected formation.
NSDictionary *SAOWeaponScoutWitness(NSDictionary *snapshot);
// Startup-only projection on a pointer-free checkpoint after durable APPLYING.
// The original full-profile parser will construct and verify the new equipment;
// this helper never edits live GameApi models or writes the checkpoint itself.
NSDictionary *SAOWeaponScoutProjectCheckpoint(NSDictionary *snapshot,NSDictionary *transaction);
