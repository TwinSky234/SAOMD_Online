#include "../native/PhotonPacketIdentity.hpp"
#include "../native/PhotonIncomingPacket.hpp"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <initializer_list>
#include <new>
static unsigned checks,live,constructs;static bool dropWrite;
static void require(bool v){if(!v)std::abort();++checks;}
struct Object {std::uint64_t magic;void *data;unsigned type,dimensions;unsigned char pad[24];};
static_assert(sizeof(Object)==48);
struct Packet {Object field{};std::uint64_t sender=1,other=77;bool present=true;};
static void *construct(void *at,const void *value,std::uint8_t type,std::uint8_t custom,unsigned dimensions,const int *size,bool copy){
  require(value&&custom==0&&dimensions==0&&size&&*size==1&&copy&&(type==0x62||type==0x6c));
  auto object=new(at)Object{};object->magic=123;object->type=type;object->data=new unsigned char[8]{};
  std::memcpy(object->data,value,type==0x62?1:8);++live;++constructs;return at;
}
static void destroy(void *at){auto object=static_cast<Object *>(at);require(object->magic==123&&object->data);delete[] static_cast<unsigned char *>(object->data);object->data=nullptr;--live;}
static void put(void *p,const void *key,const void *value){
  auto k=static_cast<const Object *>(key),v=static_cast<const Object *>(value);require(k->type==0x62&&v->type==0x6c&&k->dimensions==0&&v->dimensions==0);
  require(*static_cast<const std::uint8_t *>(k->data)==2);auto packet=static_cast<Packet *>(p);if(!dropWrite)std::memcpy(&packet->sender,v->data,8);
}
static const void *find(const void *p,const std::uint8_t *key){auto packet=static_cast<const Packet *>(p);return packet->present&&*key==2?&packet->field:nullptr;}
static unsigned type(const void *o){return static_cast<const Object *>(o)->type;}
static unsigned dimensions(const void *o){return static_cast<const Object *>(o)->dimensions;}
static std::uint64_t sender(const void *view){return (*static_cast<Packet *const *>(view))->sender;}
static unsigned tables;
static void *copyTable(void *at,const void *original){static_assert(sizeof(Packet)<=72);++tables;return new(at)Packet(*static_cast<const Packet *>(original));}
static void destroyTable(void *at){require(tables>0);--tables;static_cast<Packet *>(at)->~Packet();}
int main(){using Identity=saomd::PhotonPacketIdentity;using D=Identity::Decision;
  Identity identity({construct,destroy,put,find,type,dimensions,sender});Packet packet;packet.field.type=0x6c;
  require(identity.translateOwnedSender(&packet,1,123456789)==D::Translated&&packet.sender==123456789&&packet.other==77&&live==0&&constructs==2);
  require(identity.translateOwnedSender(&packet,1,123456789)==D::AlreadyTranslated&&constructs==2);
  packet.sender=999999999;require(identity.translateOwnedSender(&packet,1,123456789)==D::PassThrough&&packet.sender==999999999&&constructs==2);
  packet.sender=0;packet.present=false;require(identity.translateOwnedSender(&packet,0,123456789)==D::Block&&constructs==2);
  using saomd::originalOwnedPartyPackets;
  require(originalOwnedPartyPackets(true,5,15,123456789,123456789));
  require(!originalOwnedPartyPackets(false,5,15,123456789,123456789));
  require(!originalOwnedPartyPackets(true,4,15,123456789,123456789));
  require(!originalOwnedPartyPackets(true,5,22,123456789,123456789));
  require(!originalOwnedPartyPackets(true,5,15,123456788,123456789));
  for(auto invalid:{0u,99999999u,2147483648u})
    require(!originalOwnedPartyPackets(true,5,15,invalid,invalid));
  packet.present=true;packet.field.dimensions=1;require(identity.translateOwnedSender(&packet,0,123456789)==D::Block&&constructs==2);
  packet.field.dimensions=0;packet.field.type=0x69;require(identity.translateOwnedSender(&packet,0,123456789)==D::Block&&constructs==2);
  packet.field.type=0x6c;require(identity.translateOwnedSender(&packet,0,123456789)==D::Translated&&packet.other==77&&live==0);
  for(auto wire:{0u,99999999u,2147483648u})require(identity.translateOwnedSender(&packet,0,wire)==D::Block);
  packet.sender=4294967297ULL;require(identity.translateOwnedSender(&packet,4294967297ULL,123456789)==D::Translated&&live==0);
  packet.sender=1;dropWrite=true;require(identity.translateOwnedSender(&packet,1,123456789)==D::Block&&packet.sender==1&&live==0);
  require(identity.translateOwnedSender(nullptr,1,123456789)==D::Block);
  dropWrite=false;packet.sender=123456789;
  {
    saomd::PhotonIncomingPacket incoming({copyTable,destroyTable},{construct,destroy,put,find,type,dimensions,sender},&packet,0,123456789);
    auto copy=static_cast<const Packet *>(incoming.data());
    require(incoming.decision()==D::Translated&&copy->sender==0&&copy->other==77&&packet.sender==123456789&&tables==1&&live==0);
    packet.sender=123456790;require(copy->sender==0); // SDK may change its own payload later.
  }
  require(tables==0);
  packet.sender=123456790;require(identity.translateIncomingSender(&packet,1,123456789)==D::PassThrough&&packet.sender==123456790);
  packet.sender=123456789;require(identity.translateIncomingSender(&packet,4294967297ULL,123456789)==D::Translated&&packet.sender==4294967297ULL&&live==0);
  require(identity.translateIncomingSender(&packet,4294967297ULL,123456789)==D::AlreadyTranslated);
  packet.sender=123456789;require(identity.translateIncomingSender(&packet,123456790,123456789)==D::Block&&packet.sender==123456789);
  packet.field.dimensions=1;require(identity.translateIncomingSender(&packet,0,123456789)==D::Block);packet.field.dimensions=0;
  packet.present=false;require(identity.translateIncomingSender(&packet,0,123456789)==D::Block);packet.present=true;
  for(auto wire:{0u,99999999u,2147483648u})require(identity.translateIncomingSender(&packet,1,wire)==D::Block);
  require(tables==0&&live==0);
  std::printf("PASS: %u scoped Photon scalar sender, foreign packet, zero-ID, readback and object ownership checks; no network.\n",checks);
}
