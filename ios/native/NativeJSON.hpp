#pragma once
#import <Foundation/Foundation.h>
#include "NativeValue.hpp"
namespace saomd {
// Caller owns the result for the entire synchronous original-decoder call.
// No original engine may retain or destroy this borrowed map.
NativeValue nativeJSONMap(NSDictionary *input);
}
