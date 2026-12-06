#pragma once
#include "PhotonIncomingPacket.hpp"
#include <cstring>
namespace saomd {
struct PhotonRoomKey {alignas(8) unsigned char bytes[48];};
struct PhotonRoomFunctions {
 PhotonRoomKey (*key)(const char *);
 void (*destroyKey)(void *);
 void *(*construct)(void *,const void *,std::uint8_t,std::uint8_t,unsigned,const int *,bool);
 void (*destroyValue)(void *);
 void (*put)(void *,const void *,const void *);
 const void *(*find)(const void *,const char *const *);
 const std::uint64_t *(*scalar)(const void *);
 bool valid()const{return key&&destroyKey&&construct&&destroyValue&&put&&find&&scalar;}
};
// Owns a private SDK table through the original synchronous property callback.
// Original u1..u6 fields are scalar longs, not actor numbers or HTTP slots.
// Only this account's alias changes; zero remains an empty slot. No native
// account/formation field is written and no room/slot event is synthesized.
class PhotonRoomProperties final {
 struct Table {
  alignas(8) unsigned char bytes[72]{};PhotonTableFunctions f;
  Table(PhotonTableFunctions functions,const void *source):f(functions){if(!source||!f.copy||!f.destroy)throw std::invalid_argument("Room table unavailable");f.copy(bytes,source);}
  ~Table(){f.destroy(bytes);}
 } table_;
public:
 enum class Direction {Incoming,Outgoing};
 enum class Decision {Block=-1,PassThrough=0,Translated=1,AlreadyTranslated=2};
private:
 Decision decision_=Decision::Block;unsigned slot_=0;
 Decision translate(PhotonRoomFunctions f,std::uint64_t local,std::uint32_t wire,Direction direction){
  if(!f.valid()||!local||wire<100000000||wire>INT32_MAX||(local!=wire&&local>=100000000&&local<=INT32_MAX))return Decision::Block;
  const char *names[]={"u1","u2","u3","u4","u5","u6"};
  auto from=direction==Direction::Incoming?std::uint64_t(wire):local;
  auto to=direction==Direction::Incoming?local:std::uint64_t(wire);
  unsigned fromCount=0,toCount=0,fromSlot=0,toSlot=0;
  // Validate every present slot before any write. A malformed or duplicate
  // self identity cannot partially rewrite the table or become an admission.
  for(unsigned i=0;i<6;++i){auto key=names[i];auto field=f.find(table_.bytes,&key);if(!field)continue;
   auto value=f.scalar(field);if(!value)return Decision::Block;std::uint64_t id;std::memcpy(&id,value,8);
   if(id==from){++fromCount;fromSlot=i+1;}if(id==to){++toCount;toSlot=i+1;}
  }
  if(fromCount>1||toCount>1||(from!=to&&fromCount&&toCount))return Decision::Block;
  if(from==to){slot_=fromSlot;return fromCount?Decision::AlreadyTranslated:Decision::PassThrough;}
  // Incoming SDK tables must carry authenticated wire IDs. A pre-existing
  // low local ID there is ambiguous, even if a previous private copy used it.
  if(toCount){if(direction==Direction::Incoming)return Decision::Block;slot_=toSlot;return Decision::AlreadyTranslated;}
  if(!fromCount)return Decision::PassThrough;
  struct Key {PhotonRoomKey object;PhotonRoomFunctions f;Key(PhotonRoomFunctions functions,const char *name):object(functions.key(name)),f(functions){}~Key(){f.destroyKey(object.bytes);}} key(f,names[fromSlot-1]);
  struct Value {alignas(8) unsigned char bytes[48]{};PhotonRoomFunctions f;
   Value(PhotonRoomFunctions functions,std::uint64_t n):f(functions){const int size=1;f.construct(bytes,&n,0x6c,0,0,&size,true);}~Value(){f.destroyValue(bytes);}} value(f,to);
  f.put(table_.bytes,key.object.bytes,value.bytes);auto name=names[fromSlot-1];auto result=f.find(table_.bytes,&name);
  auto scalar=result?f.scalar(result):nullptr;std::uint64_t observed=0;if(scalar)std::memcpy(&observed,scalar,8);
  if(!scalar||observed!=to)return Decision::Block;slot_=fromSlot;return Decision::Translated;
 }
public:
 PhotonRoomProperties(PhotonTableFunctions tables,PhotonRoomFunctions functions,const void *original,std::uint64_t local,std::uint32_t wire,Direction direction):
  table_(tables,original){decision_=translate(functions,local,wire,direction);}
 PhotonRoomProperties(const PhotonRoomProperties&)=delete;PhotonRoomProperties&operator=(const PhotonRoomProperties&)=delete;
 const void *data()const{return table_.bytes;}Decision decision()const{return decision_;}unsigned ownSlot()const{return slot_;}
};
}
