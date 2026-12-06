#pragma once
#include "PhotonPacketIdentity.hpp"
namespace saomd {
struct PhotonTableFunctions {
  void *(*copy)(void *,const void *);
  void (*destroy)(void *);
};
class PhotonIncomingPacket final {
  struct Table {
    alignas(8) unsigned char bytes[72]{};PhotonTableFunctions f;
    Table(PhotonTableFunctions functions,const void *original):f(functions){
      if(!original||!f.copy||!f.destroy)throw std::invalid_argument("Original Photon table unavailable");
      f.copy(bytes,original);
    }
    ~Table(){f.destroy(bytes);}
  } table_;
  PhotonPacketIdentity::Decision decision_;
public:
  PhotonIncomingPacket(PhotonTableFunctions tables,PhotonPacketFunctions objects,const void *original,std::uint64_t local,std::uint32_t wire):
    table_(tables,original),decision_(PhotonPacketIdentity(objects).translateIncomingSender(table_.bytes,local,wire)){}
  PhotonIncomingPacket(const PhotonIncomingPacket&)=delete;PhotonIncomingPacket&operator=(const PhotonIncomingPacket&)=delete;
  const void *data()const{return table_.bytes;}
  PhotonPacketIdentity::Decision decision()const{return decision_;}
};
}
