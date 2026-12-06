#pragma once
#include "NativeCharacterSave.hpp"
#include "NativeTutorialProgress.hpp"
#include "NativeQuestProgress.hpp"
#include "NativeTitles.hpp"
#import <Foundation/Foundation.h>
NSDictionary *SAONativeCharacterSaveWitness(const saomd::NativeCharacterSaveState &state);
NSDictionary *SAONativeInventoryWitness(std::uint64_t owner,std::int32_t diamonds,const std::vector<saomd::ScoutItemRow> &items);
extern "C" NSDictionary *sao_read_original_character_save_witness(std::uintptr_t image) noexcept;
extern "C" NSDictionary *sao_read_original_inventory_witness(std::uintptr_t image) noexcept;

NSDictionary *SAONativeTutorialWitness(std::uint64_t owner,const std::vector<saomd::NativeTutorialRow> &rows);
extern "C" NSDictionary *sao_read_original_tutorial_witness(std::uintptr_t image) noexcept;

NSDictionary *SAONativeQuestWitness(const saomd::NativeQuestProgress &state);
extern "C" NSDictionary *sao_read_original_quest_witness(std::uintptr_t image) noexcept;

NSDictionary *SAONativeTitleWitness(std::uint64_t owner,const std::vector<saomd::NativeTitleRow> &titles);
extern "C" NSDictionary *sao_read_original_claim_witness(std::uintptr_t image) noexcept;
