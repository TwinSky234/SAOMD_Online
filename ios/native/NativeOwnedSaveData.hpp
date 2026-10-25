#pragma once
#include "NativeCharacterSave.hpp"
#import <Foundation/Foundation.h>
NSDictionary *SAONativeCharacterSaveWitness(const saomd::NativeCharacterSaveState &state);
NSDictionary *SAONativeInventoryWitness(std::uint64_t owner,std::int32_t diamonds,const std::vector<saomd::ScoutItemRow> &items);
extern "C" NSDictionary *sao_read_original_character_save_witness(std::uintptr_t image) noexcept;
extern "C" NSDictionary *sao_read_original_inventory_witness(std::uintptr_t image) noexcept;
