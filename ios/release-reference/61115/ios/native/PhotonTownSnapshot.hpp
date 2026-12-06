#pragma once
#include "PhotonPacketIdentity.hpp"
#include "ScoutRoster.hpp"
namespace saomd {
struct PhotonTownSnapshot {
 std::uint64_t owner=0;std::uint32_t character=0,master=0,level=0,nameChecksum=0,title=0;
 bool valid()const{return owner>=100000000&&owner<=INT32_MAX&&character&&character<=4096&&master&&master<=INT32_MAX&&level&&level<=1000;}
};
// Android's original type4 snapshot plus its v1 public character extension.
// The packet remains owned by its caller; no inventory or formation is edited.
class PhotonTownPacket {
 PhotonPacketFunctions f_;const void *(*data_)(const void *);
 bool integer(const void *packet,std::uint8_t key,std::uint32_t &out)const{
  auto field=f_.find(packet,&key);if(!field||f_.type(field)!=0x69||f_.dimensions(field))return false;
  auto data=data_(field);if(!data)return false;std::memcpy(&out,data,4);return true;
 }
 void put(void *packet,std::uint8_t key,std::uint32_t integer)const{
  struct Object {alignas(8) unsigned char bytes[48]{};PhotonPacketFunctions f;bool live=false;~Object(){if(live)f.destroy(bytes);}} k{{},f_},v{{},f_};
  const int count=1;f_.construct(k.bytes,&key,0x62,0,0,&count,true);k.live=true;
  f_.construct(v.bytes,&integer,0x69,0,0,&count,true);v.live=true;f_.put(packet,k.bytes,v.bytes);
 }
public:
 PhotonTownPacket(PhotonPacketFunctions f,const void *(*data)(const void *)):f_(f),data_(data){if(!f.valid()||!data)throw std::invalid_argument("Town packet functions unavailable");}
 std::uint32_t character(const void *packet)const{std::uint32_t id=0;const std::uint8_t key=1;auto field=packet?f_.find(packet,&key):nullptr;auto data=field&&f_.type(field)==0x62&&!f_.dimensions(field)?data_(field):nullptr;return data&&*static_cast<const std::uint8_t *>(data)==4&&integer(packet,4,id)?id:0;}
 bool read(const void *packet,PhotonTownSnapshot &out)const{
  if(!packet)return false;PhotonTownSnapshot value;value.character=character(packet);std::uint32_t version=0;
  const std::uint8_t key=2;auto uid=f_.find(packet,&key);if(!uid||f_.type(uid)!=0x6c||f_.dimensions(uid))return false;
  const void *view=packet;value.owner=f_.sender(&view);
  integer(packet,0x20,value.nameChecksum); // The original reader also defaults an absent key to zero.
  if(!value.character||!integer(packet,0xc0,version)||version!=1||
     !integer(packet,0xc1,value.master)||!integer(packet,0xc2,value.level)||!value.valid())return false;
  integer(packet,0xc3,value.title);
  out=value;return true;
 }
 bool publish(void *packet,const PhotonTownSnapshot &value)const{
  if(!packet||!value.valid()||character(packet)!=value.character)return false;
  const void *view=packet;if(f_.sender(&view)!=value.owner)return false;
  put(packet,0xc0,1);put(packet,0xc1,value.master);put(packet,0xc2,value.level);put(packet,0xc3,value.title);
  PhotonTownSnapshot observed;return read(packet,observed)&&observed.owner==value.owner&&observed.character==value.character&&observed.master==value.master&&observed.level==value.level&&observed.title==value.title;
 }
};
// The actor list is separate from co-op's host-assigned u1..u6 slots.
inline std::uint32_t photonRoomPeerActor(const void *network,std::uint64_t peer,std::uint64_t local){
 if(!network||peer==local||peer<100000000||peer>INT32_MAX||scoutRead<std::uint8_t>(network,0x298)!=5)return 0;
 auto begin=scoutRead<std::uintptr_t>(network,0x2d0),end=scoutRead<std::uintptr_t>(network,0x2d8),cap=scoutRead<std::uintptr_t>(network,0x2e0);
 if(!begin||end<=begin||end>cap||begin%8||end%8||(end-begin)%16||(end-begin)/16>64)return 0;
 std::unordered_set<std::uint64_t> ids;std::unordered_set<std::uint32_t> actors;std::uint32_t found=0;
 for(auto p=begin;p<end;p+=16){auto id=scoutRead<std::uint64_t>(reinterpret_cast<void *>(p),0);auto actor=scoutRead<std::uint32_t>(reinterpret_cast<void *>(p),8);
  if(id<100000000||id>INT32_MAX||!actor||actor>INT32_MAX||!ids.insert(id).second||!actors.insert(actor).second)return 0;if(id==peer)found=actor;
 }return found;
}
}
