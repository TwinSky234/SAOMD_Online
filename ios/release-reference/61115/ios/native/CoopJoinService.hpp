#pragma once
#import "../backend/SAOBackendClient.h"
#include <cstdint>
#include <string>
// Explicit original join DRIVER action. The HTTP reservation acknowledges the
// original pending slot0; only later native Photon host properties assign it.
extern "C" bool sao_request_original_coop_join(SAOBackendClient *client,const void *container,
    std::uintptr_t image,bool byRoomKey,NSString *session,NSString *room,std::uint32_t quest,
    std::uint8_t nativeDifficulty,BOOL(^current)(void),SAOReply completion) noexcept;
