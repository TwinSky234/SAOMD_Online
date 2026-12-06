#pragma once
#import "../backend/SAOBackendClient.h"
#include "CoopSearchDelivery.hpp"
extern "C" bool sao_request_original_coop_search(SAOBackendClient *client,const void *container,
 std::uintptr_t image,const saomd::CoopSearchSelection *selection,BOOL(^current)(void),SAOReply completion) noexcept;
