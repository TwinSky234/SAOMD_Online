#pragma once
#include <cstdint>
#include <unordered_map>
#include <vector>
#include <stdexcept>
namespace saomd {
// Build609 Network::update changes 1 to 9 before its original connect gate.
// SDK state0 is the constructor's disconnected state, not a joined session.
inline bool preparedPhotonIdle(std::uint8_t networkState,std::uint32_t sdkState,bool emptyRoom){
 return (networkState==1||networkState==9)&&sdkState==0&&emptyRoom;
}
// Constructor observations only: no account ID, authentication or connection.
// Only a client actually constructed with private config can be handed to the
// later verified-owner runtime. Destruction/address reuse invalidates proof.
class PhotonPreparedClients {
public:
 struct Entry {void *client,*listener;std::uintptr_t image;std::uint64_t generation;bool town,configured,returned,destroying;};
private:
 std::uintptr_t image_;std::uint64_t serial_=0;std::unordered_map<void *,Entry> entries_;
public:
 explicit PhotonPreparedClients(std::uintptr_t image):image_(image){if(!image)throw std::invalid_argument("Missing SDK image");}
 std::uint64_t begin(void *client,void *listener,std::uintptr_t caller,bool town,bool configured){
  if(!client||!listener||reinterpret_cast<std::uintptr_t>(listener)>UINTPTR_MAX-8||
    reinterpret_cast<std::uintptr_t>(client)!=reinterpret_cast<std::uintptr_t>(listener)+8||
    caller!=image_+0x10c798||entries_.count(client)||serial_==UINT64_MAX)return 0;
  auto id=++serial_;entries_.emplace(client,Entry{client,listener,image_,id,town,configured,false,false});return id;
 }
 bool returned(void *client,std::uint64_t id,bool originalReturned){auto at=entries_.find(client);if(at==entries_.end()||at->second.generation!=id||at->second.returned||at->second.destroying)return false;at->second.returned=originalReturned;return originalReturned;}
 std::uint64_t destroying(void *client){auto at=entries_.find(client);if(at==entries_.end()||at->second.destroying)return 0;at->second.destroying=true;return at->second.generation;}
 bool destroyed(void *client,std::uint64_t id){auto at=entries_.find(client);if(at==entries_.end()||at->second.generation!=id||!at->second.destroying)return false;entries_.erase(at);return true;}
 bool contains(void *client)const{return entries_.count(client)!=0;}
 std::vector<Entry> live()const{std::vector<Entry> out;for(const auto &row:entries_)if(!row.second.destroying)out.push_back(row.second);return out;}
};
}
