#pragma once
#import <Foundation/Foundation.h>
#include <cstdint>
NSDictionary *SAONativeAppDefaults(std::uintptr_t image);
bool SAOEnsureNativeRegistrationMarker(std::uintptr_t image,std::uint64_t wire);
bool SAOEnsureNativeRegistrationMarker(std::uintptr_t image,std::uint64_t wire,bool restoringTransfer);
bool SAORestoreTransferPartySelection(std::uintptr_t image,std::int32_t party);
