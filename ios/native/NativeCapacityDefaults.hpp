#pragma once
#import <Foundation/Foundation.h>
#include <cstdint>
// Original build609 DummyDriver::fetchUser1d6550 calls the protected capacity
// setter28680 with100 at1d6604..1d660c. This is a compatibility baseline from
// the supplied offline native loader, not a recovered online rank formula.
// Only absent/zero constructor values are repaired; never replace an existing
// positive limit, rank, selected party, owned roster, wallet or progression.
inline NSDictionary *SAONativeCapacityDefaults(NSDictionary *info){
 if(![info isKindOfClass:NSDictionary.class])return nil;
 id value=info[@"party_capacity"];
 if(value&&(![value isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)value)==CFBooleanGetTypeID()||[value doubleValue]!=[value longLongValue]||[value longLongValue]<0||[value longLongValue]>INT32_MAX))return nil;
 if(value&&[value longLongValue]>0)return info;
 NSMutableDictionary *fixed=[info mutableCopy];fixed[@"party_capacity"]=@100;return fixed;
}
