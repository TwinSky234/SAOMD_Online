#pragma once
#import <Foundation/Foundation.h>
#include "PhotonPreparedClients.hpp"
extern "C" BOOL sao_install_photon_prelude(void *gum,std::uintptr_t image);
// Called inside the verified runtime's interceptor transaction. Suspend never
// destroys a native client. Failure restoration reattaches the pre-owner gate.
bool sao_suspend_photon_prelude();
bool sao_resume_photon_prelude();
std::vector<saomd::PhotonPreparedClients::Entry> sao_prepared_photon_clients();
extern "C" NSDictionary *sao_photon_prelude_status();
