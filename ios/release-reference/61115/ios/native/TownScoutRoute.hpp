#pragma once
#include <array>
#include <cstdint>
#include <cstring>
#include <stdexcept>
namespace saomd {
// Private scalar-only FlatBuffer for the original banner-click reader. No
// strings, vectors or pointers into the game's shared master database.
struct TownScoutBanner {
 std::array<unsigned char,32> bytes{};
 TownScoutBanner(std::uint32_t id,std::uint32_t target,std::uint8_t type=1){
  if(!id||!target||(type!=1&&type!=2))throw std::invalid_argument("Invalid Town Scout route");
  auto put=[&](unsigned at,auto value){std::memcpy(bytes.data()+at,&value,sizeof(value));};
  put(0,std::uint16_t(14));put(2,std::uint16_t(16));put(4,std::uint16_t(4));
  put(10,std::uint16_t(8));put(12,std::uint16_t(12));put(16,std::int32_t(16));
  put(20,id);bytes[24]=type;put(28,target);
 }
 const void *table()const{return bytes.data()+16;}
};
inline bool originalTownScoutBanner(const void *table,std::uint32_t id,std::uint32_t target,std::uint8_t expectedType=1){
 if(!table||!id||!target)return false;
 auto read=[](const void *p,auto *out){std::memcpy(out,p,sizeof(*out));};
 auto p=static_cast<const unsigned char *>(table);std::int32_t back=0;read(p,&back);
 if(back<-65536||back>65536||!back)return false;auto vt=p-back;
 std::uint16_t size=0,objectSize=0;read(vt,&size);read(vt+2,&objectSize);
 if(size<14||size>128||objectSize<8||objectSize>1024)return false;
 auto scalar=[&](unsigned slot,unsigned width,void *value){std::uint16_t offset=0;read(vt+slot,&offset);
  if(offset<4||unsigned(offset)+width>objectSize)return false;std::memcpy(value,p+offset,width);return true;};
 std::uint32_t observedID=0,observedTarget=0;std::uint8_t type=0;
 return scalar(4,4,&observedID)&&scalar(10,1,&type)&&scalar(12,4,&observedTarget)&&observedID==id&&type==expectedType&&observedTarget==target;
}
}
