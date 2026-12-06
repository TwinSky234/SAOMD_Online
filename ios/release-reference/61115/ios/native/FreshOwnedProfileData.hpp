#pragma once
#import <Foundation/Foundation.h>
// First pristine registered account only. This is not an existing-save export
// or resume snapshot. The original parser/constructors supply native defaults.
NSDictionary *SAOFreshOwnedProfileData(NSDictionary *profile,NSDictionary *identity,NSDictionary *owner);
