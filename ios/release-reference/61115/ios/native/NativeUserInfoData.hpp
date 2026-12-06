#pragma once
#include "NativeUserInfo.hpp"
#import <Foundation/Foundation.h>
NSDictionary *SAONativeUserInfoWitness(const saomd::NativeUserInfoState &state);
extern "C" NSDictionary *sao_read_original_user_info_witness(std::uintptr_t image) noexcept;
