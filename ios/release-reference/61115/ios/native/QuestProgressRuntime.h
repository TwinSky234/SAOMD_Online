#pragma once
#import "../backend/SAOBackendClient.h"
#include <cstdint>
extern "C" void *sao_install_quest_progress_runtime(void *,std::uintptr_t,SAOBackendClient *,BOOL(^)(void));
extern "C" NSDictionary *sao_quest_progress_runtime_status(void *);
extern "C" void sao_record_extra_quest_clear(NSDictionary *rankReply,NSDictionary *gameplay);
extern "C" void sao_project_shadowy_castle_clears(void);
