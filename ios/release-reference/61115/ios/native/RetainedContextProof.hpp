#pragma once
#import <Foundation/Foundation.h>
// Construct escaping blocks OUTSIDE temporary C++ lambdas. A block nested in a
// reference-capturing lambda may retain the lambda's stack reference instead
// of the pointed-to process-lived runtime, even when the block itself is copied.
template<class Context>
inline BOOL(^SAORetainedContextProof(Context *context,bool(*validate)(Context *)))(void){
 if(!context||!validate)return nil;
 return [^BOOL{return validate(context)?YES:NO;}copy];
}
