#pragma once
#import "../backend/SAOBackendClient.h"
#include <cstdint>
#include "CoopControllerRequest.hpp"
// Explicit original create DRIVER action only. The callback is captured before
// HTTP, then the authenticated publication is decoded by the original parser.
// It creates no Photon player/ready/depart event and never selects a formation.
extern "C" bool sao_request_original_host_party(SAOBackendClient *client,const void *container,
    std::uintptr_t image,NSString *session,NSString *room,std::uint32_t quest,
    std::uint8_t difficulty,std::uint8_t nativeDifficulty,const saomd::CoopCreateSelection *selection,BOOL(^current)(void),SAOReply completion) noexcept;
