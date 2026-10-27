#pragma once
#import <Foundation/Foundation.h>
#include <cstdint>
NSDictionary *SAONativeAppDefaults(std::uintptr_t image);
bool SAOEnsureNativeRegistrationMarker(std::uintptr_t image,std::uint64_t wire);
