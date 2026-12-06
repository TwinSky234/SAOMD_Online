#include "../native/PhotonTownSnapshot.hpp"
#include <map>
#include <cstdio>
#include <cstdlib>
#include <new>
using namespace saomd;
static unsigned checks,live;static bool dropWrite;
static void require(bool x){if(!x)std::abort();++checks;}
struct Value {unsigned type=0,dimensions=0;std::uint64_t data=0;};
using Packet=std::map<unsigned,Value>;
static void *construct(void *p,const void *value,std::uint8_t type,std::uint8_t custom,unsigned dimensions,const int *size,bool copy){
 require(value&&!custom&&!dimensions&&size&&*size==1&&copy);auto v=new(p)Value{type,0,0};std::memcpy(&v->data,value,type==0x62?1:type==0x69?4:8);++live;return p;
}
static void destroy(void *p){static_cast<Value *>(p)->~Value();--live;}
static void put(void *packet,const void *key,const void *value){if(!dropWrite)(*static_cast<Packet *>(packet))[static_cast<const Value *>(key)->data]=*static_cast<const Value *>(value);}
static const void *find(const void *p,const std::uint8_t *key){auto &packet=*static_cast<const Packet *>(p);auto at=packet.find(*key);return at==packet.end()?nullptr:&at->second;}
static unsigned type(const void *p){return static_cast<const Value *>(p)->type;}
static unsigned dimensions(const void *p){return static_cast<const Value *>(p)->dimensions;}
static const void *data(const void *p){return &static_cast<const Value *>(p)->data;}
static std::uint64_t sender(const void *view){return (*static_cast<Packet *const *>(view))->at(2).data;}
template<class T>static void store(void *p,unsigned offset,T value){std::memcpy(static_cast<unsigned char *>(p)+offset,&value,sizeof(value));}
int main(){
 PhotonPacketFunctions f{construct,destroy,put,find,type,dimensions,sender};PhotonTownPacket codec(f,data);
 Packet packet{{1,{0x62,0,4}},{2,{0x6c,0,123456789}},{4,{0x69,0,1}},{5,{0x69,0,77}},{0x20,{0x69,0,760826560}}};PhotonTownSnapshot own{123456789,1,11001,1,0,4001},observed;
 require(!codec.read(&packet,observed)&&codec.character(&packet)==1);
 require(codec.publish(&packet,own)&&live==0&&codec.read(&packet,observed));
 require(observed.owner==own.owner&&observed.character==1&&observed.master==11001&&observed.level==1&&packet.at(5).data==77);
 require(observed.nameChecksum==760826560&&packet.at(0x20).data==760826560);
 require(observed.title==4001&&packet.at(0xc3).type==0x69);
 packet.erase(0xc3);require(codec.read(&packet,observed)&&observed.title==0);
 packet.erase(0x20);require(codec.read(&packet,observed)&&!observed.nameChecksum);
 require(packet.at(0xc0).type==0x69&&packet.at(0xc1).type==0x69&&packet.at(0xc2).type==0x69);
 auto other=own;other.owner++;require(!codec.publish(&packet,other));other=own;other.character=2;require(!codec.publish(&packet,other));
 packet[0xc0].data=2;require(!codec.read(&packet,observed));packet[0xc0].data=1;
 packet[0xc1].type=0x6c;require(!codec.read(&packet,observed));packet[0xc1].type=0x69;
 packet[0xc2].dimensions=1;require(!codec.read(&packet,observed));packet[0xc2].dimensions=0;
 packet[1].data=3;require(!codec.character(&packet)&&!codec.publish(&packet,own));packet[1].data=4;
 packet.erase(0xc2);dropWrite=true;require(!codec.publish(&packet,own)&&live==0);dropWrite=false;
 alignas(8) unsigned char network[0x330]{};std::uint64_t actors[]={123456789,1,987654321,2};
 store(network,0x298,std::uint8_t(5));store(network,0x2d0,reinterpret_cast<std::uintptr_t>(actors));store(network,0x2d8,reinterpret_cast<std::uintptr_t>(actors+4));store(network,0x2e0,reinterpret_cast<std::uintptr_t>(actors+4));
 unsigned char before[sizeof(network)];std::memcpy(before,network,sizeof(network));require(photonRoomPeerActor(network,987654321,123456789)==2&&!photonRoomPeerActor(network,123456789,123456789));require(!std::memcmp(before,network,sizeof(network)));
 actors[3]=1;require(!photonRoomPeerActor(network,987654321,123456789));actors[3]=2;actors[2]=123456789;require(!photonRoomPeerActor(network,987654321,123456789));
 std::printf("PASS: %u Town type4 metadata, original scalar types, actor membership and read-only assertions.\n",checks);
}
