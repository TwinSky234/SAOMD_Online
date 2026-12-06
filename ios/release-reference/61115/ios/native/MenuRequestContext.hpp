#pragma once
#import "../backend/SAOBackendClient.h"
#include "ScoutRoster.hpp"
// Freeze the native owner/profile for asynchronous read-only menu requests.
// A response cannot update a newly adopted profile or a different account.
inline BOOL(^SAOMenuRequestContext(SAOBackendClient *client,std::uintptr_t image,const void *api))(void){
 if(!NSThread.isMainThread||!api||!client)return nil;
 NSDictionary *owner=[[client existingPublicOwner:nil]copy];
 auto user=saomd::scoutRead<const void *>(api,0x60);auto uid=saomd::scoutRead<std::uint64_t>(api,0x80);
 if(!owner||!user||!uid)return nil;
 return [^BOOL{
  return NSThread.isMainThread&&[[client existingPublicOwner:nil]isEqual:owner]&&
   reinterpret_cast<void *(*)()>(image+0x3fbe0c)()==api&&
   saomd::scoutRead<const void *>(api,0x60)==user&&saomd::scoutRead<std::uint64_t>(api,0x80)==uid;
 }copy];
}
