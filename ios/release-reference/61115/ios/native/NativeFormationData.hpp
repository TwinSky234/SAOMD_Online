#pragma once
#import <Foundation/Foundation.h>
#include "NativeFormation.hpp"
NSDictionary *SAONativeFormationWitness(const saomd::NativeFormationState &state);
extern "C" NSDictionary *sao_read_original_formation_witness(std::uintptr_t image) noexcept;
