#pragma once
#import "../backend/SAOBackendClient.h"
#import "../backend/SAOStartupLedger.h"

BOOL SAORecoverDeviceTransfer(SAOKeychainVault *vault, NSString *namespaceName);
void SAOConfigureDeviceTransfer(SAOBackendClient *client, SAOStartupLedger *ledger, SAOKeychainVault *vault,
  NSString *namespaceName, uintptr_t image, void *interceptor);
BOOL SAOHandleDeviceTransferEvent(const char *channel);
BOOL SAODeviceTransferAwaitingCompletion(void);
