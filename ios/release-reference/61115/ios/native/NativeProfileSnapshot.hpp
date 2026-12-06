#pragma once
#import <Foundation/Foundation.h>
#include "StartupProfileDelivery.hpp"
// Account-bound roster checkpoint. It does not represent a server quest or
// transaction receipt, and never grants inventory or creates an account.
NSDictionary *SAONativeProfileSnapshot(std::uintptr_t image,const void *api,NSDictionary *preferences);
bool SAORestorePrivateProfileCells(std::uintptr_t image,const saomd::StartupUserAllView &data,NSDictionary *payload);
bool SAOLinkPrivateProfileEquipment(const saomd::StartupUserAllView &data);
bool SAORestorePrivateZeroItems(std::uintptr_t image,const saomd::StartupUserAllView &data,NSDictionary *payload);
NSDictionary *SAORuntimeOwnedProfile(NSDictionary *server,NSDictionary *nativeSnapshot);
NSURL *SAOProfileStateURL(NSString *name);
BOOL SAOSaveLiveProfileCheckpoint(std::uintptr_t image,NSDictionary *binding,NSDictionary *owner,NSString *enrollment);
BOOL SAOCommitReadbackProfileCheckpoint(NSDictionary *snapshot,NSDictionary *binding,NSDictionary *owner,NSString *enrollment,unsigned *step=nullptr);
