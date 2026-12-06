#pragma once
#import <Foundation/Foundation.h>
#include "ArchivedWeaponCatalog.hpp"

namespace saomd {
inline bool weaponStepInteger(id value,long long min,long long max){
 return [value isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)value)!=CFBooleanGetTypeID()&&
  [value doubleValue]==[value longLongValue]&&[value longLongValue]>=min&&[value longLongValue]<=max;
}
inline const ArchivedWeaponStep *validatedWeaponStep(id quote,const ArchivedWeaponRotation *rotation){
 if(![quote isKindOfClass:NSDictionary.class]||[quote count]!=5||!rotation||
    !weaponStepInteger(quote[@"window_start"],1,INT32_MAX)||
    !weaponStepInteger(quote[@"revision"],rotation->stepRevision,rotation->stepRevision)||
    !weaponStepInteger(quote[@"sequence"],0,100000)||!weaponStepInteger(quote[@"step"],1,16))return nullptr;
 std::uint32_t number=0;
 const auto *step=archivedWeaponStep(rotation,[quote[@"sequence"]unsignedIntValue],&number);
 return step&&[quote[@"step"]unsignedIntValue]==number&&weaponStepInteger(quote[@"cost"],step->cost,step->cost)?step:nullptr;
}
}
