#pragma once
#include <cstdint>
#include <stdexcept>
#include <string>
#include <utility>
namespace saomd {
// Controller request lifetime only; does not manufacture Photon state/events.
struct CoopDirectoryEnd {std::string room,session;bool host=false;};
class CoopControllerSession {
 std::uint64_t generation_=0,nativeGeneration_=0;std::uintptr_t nativeClient_=0;bool pending_=false;CoopDirectoryEnd active_;
public:
 bool active()const{return !active_.session.empty();}
 bool pending()const{return pending_;}
 const CoopDirectoryEnd &room()const{return active_;}
 bool matches(std::uint64_t n)const{return n==generation_&&active();}
 std::uint64_t generation()const{return generation_;}
 bool nativeLobbyBound()const{return nativeClient_!=0;}
 bool belongsTo(std::uintptr_t client,std::uint64_t generation)const{return nativeClient_&&nativeClient_==client&&nativeGeneration_==generation;}
 bool observeNativeLobby(std::uint64_t generation,std::uintptr_t client,std::uint64_t nativeGeneration){
  if(!matches(generation)||pending_||!client||!nativeGeneration)return false;
  if(nativeClient_)return nativeClient_==client&&nativeGeneration_==nativeGeneration;
  nativeClient_=client;nativeGeneration_=nativeGeneration;return true;
 }
 std::uint64_t begin(std::string room,std::string session,bool host){
  if(active()||room.size()!=5||room.find_first_not_of("0123456789")!=std::string::npos||session.size()!=36)throw std::invalid_argument("Co-op controller already active/invalid");
  for(std::size_t i=0;i<session.size();++i){bool dash=i==8||i==13||i==18||i==23;
   if(dash?session[i]!='-':std::string("0123456789abcdef").find(session[i])==std::string::npos)throw std::invalid_argument("Co-op session UUID invalid");}
  active_={std::move(room),std::move(session),host};nativeClient_=nativeGeneration_=0;pending_=true;return ++generation_;
 }
 bool finish(std::uint64_t generation,bool ok){
  if(!matches(generation)||!pending_)return false;pending_=false;
  if(!ok){active_={};nativeClient_=nativeGeneration_=0;++generation_;}return true;
 }
 // Caller must first witness original SDK disconnect, empty actors, removed
 // native Party and unchanged owner/selected formation. A server reply alone
 // cannot retire a room. Return a COPY so old cleanup never targets a new room.
 CoopDirectoryEnd originalRoomEnded(const std::string &room,std::uintptr_t client,std::uint64_t nativeGeneration){
  if(!active()||pending_||room!=active_.room||!belongsTo(client,nativeGeneration))return {};
  auto old=std::move(active_);active_={};nativeClient_=nativeGeneration_=0;++generation_;return old;
 }
 // Original SDK destruction is a second terminal observation. There may be no
 // frame left to witness native phase9. The caller must verify original dtor
 // return for the exact previously joined pointer/generation before calling.
 // No SDK/native Party state is read or written through the destroyed pointer.
 CoopDirectoryEnd originalClientDestroyed(std::uintptr_t client,std::uint64_t nativeGeneration){
  if(!active()||pending_||!belongsTo(client,nativeGeneration))return {};
  auto old=std::move(active_);active_={};nativeClient_=nativeGeneration_=0;++generation_;return old;
 }
};
}
