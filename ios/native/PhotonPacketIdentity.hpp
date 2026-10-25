#pragma once
#include <cstdint>
#include <stdexcept>
namespace saomd {
struct PhotonPacketFunctions {
  void *(*construct)(void *,const void *,std::uint8_t,std::uint8_t,unsigned,const int *,bool);
  void (*destroy)(void *);
  void (*put)(void *,const void *,const void *);
  const void *(*find)(const void *,const std::uint8_t *);
  unsigned (*type)(const void *);
  unsigned (*dimensions)(const void *);
  std::uint64_t (*sender)(const void *); // ORIGINAL message-view getter (table **)
  bool valid()const{return construct&&destroy&&put&&find&&type&&dimensions&&sender;}
};
class PhotonPacketIdentity final {
  PhotonPacketFunctions f;
  struct Object {
    alignas(8) unsigned char storage[48]{};PhotonPacketFunctions f;bool live=false;
    Object(PhotonPacketFunctions functions,const void *value,std::uint8_t type):f(functions){
      const int size=1;f.construct(storage,value,type,0,0,&size,true);live=true;
    }
    ~Object(){if(live)f.destroy(storage);}
    Object(const Object&)=delete;Object&operator=(const Object&)=delete;
  };
public:
  enum class Decision {Block=-1,PassThrough=0,Translated=1,AlreadyTranslated=2};
  explicit PhotonPacketIdentity(PhotonPacketFunctions functions):f(functions){if(!f.valid())throw std::invalid_argument("Original packet functions unavailable");}
  Decision translateOwnedSender(void *packet,std::uint64_t local,std::uint32_t wire){
    if(!packet||wire<100000000||wire>INT32_MAX)return Decision::Block;
    const std::uint8_t key=2;const void *field=f.find(packet,&key);
    // A missing/wrongly typed field must not become a synthetic sender0.
    if(!field||f.type(field)!=0x6c||f.dimensions(field)!=0)return Decision::Block;
    void *view=packet;const auto before=f.sender(&view);
    if(before==wire)return Decision::AlreadyTranslated;
    if(before!=local)return Decision::PassThrough;
    const std::uint64_t uid=wire;
    Object nativeKey(f,&key,0x62),nativeValue(f,&uid,0x6c);
    f.put(packet,nativeKey.storage,nativeValue.storage);
    field=f.find(packet,&key);
    if(!field||f.type(field)!=0x6c||f.dimensions(field)!=0||f.sender(&view)!=wire)return Decision::Block;
    return Decision::Translated;
  }
};
}
