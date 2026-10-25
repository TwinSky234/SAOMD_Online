#pragma once
#import "../backend/SAOBackendClient.h"
#include <cstdint>
// Main-thread original-driver entry only. current must bind the actual active
// scene/request generation. It is rechecked before native callback and ACK.
extern "C" bool sao_request_original_claim(SAOBackendClient *client,const void *container,
 std::uintptr_t image,NSString *kind,NSArray *ids,bool all,BOOL(^current)(void)) noexcept;
