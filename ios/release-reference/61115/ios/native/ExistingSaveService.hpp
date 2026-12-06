#pragma once
#import <Foundation/Foundation.h>
#include <cstdint>
// Inactive until the existing-save coordinator explicitly requests preservation.
// Local backup only; never returns permission to bind/register an online player.
extern "C" NSDictionary *sao_preserve_existing_save(std::uintptr_t image,NSString *enrollment,NSError **error) noexcept;
