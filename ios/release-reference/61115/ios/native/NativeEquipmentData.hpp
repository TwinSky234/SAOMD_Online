#pragma once
#include "NativeEquipment.hpp"
#import <Foundation/Foundation.h>
NSDictionary *SAONativeEquipmentWitness(const saomd::NativeEquipmentState &state);
extern "C" NSDictionary *sao_read_original_equipment_witness(std::uintptr_t image) noexcept;
