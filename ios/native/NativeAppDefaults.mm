#include "NativeAppDefaults.hpp"
#include "NativeJSON.hpp"
#include "ScoutRoster.hpp"
#include "NativeRegistrationMarker.hpp"
namespace {
void *defaults(std::uintptr_t image){
 if(!image||!NSThread.isMainThread)return nullptr;
 auto object=saomd::scoutRead<void *>(reinterpret_cast<void *>(image),0x155bb08);
 if(!object||saomd::scoutRead<std::uintptr_t>(object,0)!=image+0x1115798||saomd::scoutRead<std::uintptr_t>(object,8)!=image+0x1115740)return nullptr;
 return object;
}
}
NSDictionary *SAONativeAppDefaults(std::uintptr_t image){
 auto object=defaults(image);if(!object)return nil;
 return saomd::nativeJSONDictionary(*reinterpret_cast<const saomd::NativeValueMap *>(static_cast<const unsigned char *>(object)+16));
}
bool SAORestoreTransferPartySelection(std::uintptr_t image,std::int32_t party){
 if(party<=0)return false;
 auto object=defaults(image);if(!object)return false;
 auto before=SAONativeAppDefaults(image);if(!before)return false;
 if([before[@"OfflinePartyId"]isEqual:@(party)])return true;
 auto table=saomd::scoutRead<const std::uintptr_t *>(object,0);
 if(table[7]!=image+0x192718||table[12]!=image+0x192920)return false;
 reinterpret_cast<void(*)(void *,const char *,std::int32_t)>(table[7])(object,"OfflinePartyId",party);
 NSMutableDictionary *expected=[before mutableCopy];expected[@"OfflinePartyId"]=@(party);
 if(![SAONativeAppDefaults(image)isEqual:expected])return false;
 reinterpret_cast<void(*)(void *)>(table[12])(object);
 return true;
}
bool SAOEnsureNativeRegistrationMarker(std::uintptr_t image,std::uint64_t wire){
 return SAOEnsureNativeRegistrationMarker(image,wire,false);
}
bool SAOEnsureNativeRegistrationMarker(std::uintptr_t image,std::uint64_t wire,bool restoringTransfer){
 if(wire<100000000||wire>INT32_MAX)return false;auto object=defaults(image);auto before=SAONativeAppDefaults(image);if(!object||!before)return false;
 id old=before[@"register_user"];
 // A fresh transfer has an authenticated binding without running native registration.
 if(!old&&restoringTransfer)old=@0;
 if(![old isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)old)==CFBooleanGetTypeID()||
   [old doubleValue]!=[old longLongValue])return false;
 auto plan=saomd::registrationMarkerPlan([old longLongValue],wire);
 if(plan==saomd::RegistrationMarkerPlan::Reject)return false;
 if(plan==saomd::RegistrationMarkerPlan::WriteRegistered){
  auto table=saomd::scoutRead<const std::uintptr_t *>(object,0);
  if(table[7]!=image+0x192718||table[12]!=image+0x192920)return false;
  reinterpret_cast<void(*)(void *,const char *,std::int32_t)>(table[7])(object,"register_user",1);
  auto after=SAONativeAppDefaults(image);NSMutableDictionary *expected=[before mutableCopy];expected[@"register_user"]=@1;
  if(![after isEqual:expected])return false;
  reinterpret_cast<void(*)(void *)>(table[12])(object);
 }
 return true;
}
