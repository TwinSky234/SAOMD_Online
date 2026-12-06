#include "../native/PhotonRoomProperties.hpp"
#include <map>
#include <string>
#include <cstdio>
#include <cstdlib>
#include <new>
static unsigned checks,liveObjects,liveTables;static bool dropWrite;
static void require(bool n){if(!n)std::abort();++checks;}
struct Object {std::uint64_t value=0;unsigned type=0x6c,dimensions=0;char key[16]{};};
struct Table {std::map<std::string,Object> *rows;};
static saomd::PhotonRoomKey key(const char *name){saomd::PhotonRoomKey out{};static_assert(sizeof(Object)<=sizeof(out));auto o=new(out.bytes)Object{};std::strcpy(o->key,name);++liveObjects;return out;}
static void destroy(void *p){static_cast<Object *>(p)->~Object();require(liveObjects>0);--liveObjects;}
static void *construct(void *p,const void *value,std::uint8_t type,std::uint8_t custom,unsigned dims,const int *size,bool copy){
 require(type==0x6c&&custom==0&&dims==0&&size&&*size==1&&copy);auto o=new(p)Object{};std::memcpy(&o->value,value,8);++liveObjects;return p;
}
static void put(void *table,const void *key,const void *value){if(!dropWrite)(*static_cast<Table *>(table)->rows)[static_cast<const Object *>(key)->key]=*static_cast<const Object *>(value);}
static const void *find(const void *table,const char *const *key){auto rows=static_cast<const Table *>(table)->rows;auto i=rows->find(*key);return i==rows->end()?nullptr:&i->second;}
static const std::uint64_t *scalar(const void *field){auto o=static_cast<const Object *>(field);return o->type==0x6c&&!o->dimensions?&o->value:nullptr;}
static void *copy(void *p,const void *table){auto o=new(p)Table{new std::map<std::string,Object>(*static_cast<const Table *>(table)->rows)};++liveTables;return o;}
static void destroyTable(void *p){auto o=static_cast<Table *>(p);delete o->rows;o->~Table();require(liveTables>0);--liveTables;}
int main(){using Room=saomd::PhotonRoomProperties;using D=Room::Decision;using Way=Room::Direction;
 saomd::PhotonRoomFunctions f{key,destroy,construct,destroy,put,find,scalar};saomd::PhotonTableFunctions tables{copy,destroyTable};
 std::map<std::string,Object> rows;Table original{&rows};auto set=[&](std::string name,std::uint64_t id){rows[name]=Object{};rows[name].value=id;};
 for(auto local:{std::uint64_t(1),std::uint64_t(4294967297),UINT64_MAX}){
  rows.clear();set("u1",987654321);set("u2",123456789);set("u3",0);set("si",777);
  {Room r(tables,f,&original,local,123456789,Way::Incoming);require(r.decision()==D::Translated&&r.ownSlot()==2);
   auto out=static_cast<const Table *>(r.data())->rows;require(out->at("u2").value==local&&out->at("u1").value==987654321&&out->at("u3").value==0&&out->at("si").value==777);
   require(rows.at("u2").value==123456789&&liveObjects==0&&liveTables==1);}
  require(liveTables==0&&liveObjects==0);
 }
 rows.clear();set("u2",1);set("u3",0);
 {Room r(tables,f,&original,1,123456789,Way::Outgoing);require(r.decision()==D::Translated&&r.ownSlot()==2&&static_cast<const Table *>(r.data())->rows->at("u2").value==123456789&&rows.at("u2").value==1);}
 set("u2",123456789);{Room r(tables,f,&original,1,123456789,Way::Outgoing);require(r.decision()==D::AlreadyTranslated&&r.ownSlot()==2);}
 {Room r(tables,f,&original,123456789,123456789,Way::Incoming);require(r.decision()==D::AlreadyTranslated&&r.ownSlot()==2);}
 set("u1",123456789);{Room r(tables,f,&original,1,123456789,Way::Incoming);require(r.decision()==D::Block&&r.ownSlot()==0);}
 set("u1",1);{Room r(tables,f,&original,1,123456789,Way::Incoming);require(r.decision()==D::Block&&r.ownSlot()==0);}
 rows.clear();set("u1",1);{Room r(tables,f,&original,1,123456789,Way::Incoming);require(r.decision()==D::Block);}
 rows.clear();set("u1",987654321);set("u3",0);{Room r(tables,f,&original,1,123456789,Way::Incoming);require(r.decision()==D::PassThrough&&r.ownSlot()==0);}
 for(auto local:{std::uint64_t(0),std::uint64_t(999999999)}){Room r(tables,f,&original,local,123456789,Way::Incoming);require(r.decision()==D::Block&&r.ownSlot()==0);}
 for(auto wire:{std::uint32_t(0),std::uint32_t(99999999),UINT32_MAX}){Room r(tables,f,&original,1,wire,Way::Incoming);require(r.decision()==D::Block);}
 set("u6",123456789);{Room r(tables,f,&original,1,123456789,Way::Incoming);require(r.decision()==D::Translated&&r.ownSlot()==6);}
 rows.at("u3").type=0x69;{Room r(tables,f,&original,1,123456789,Way::Incoming);require(r.decision()==D::Block);}rows.at("u3").type=0x6c;
 rows.at("u3").dimensions=1;{Room r(tables,f,&original,1,123456789,Way::Incoming);require(r.decision()==D::Block);}rows.at("u3").dimensions=0;
 dropWrite=true;{Room r(tables,f,&original,1,123456789,Way::Incoming);require(r.decision()==D::Block&&r.ownSlot()==0);}dropWrite=false;
 auto incomplete=f;incomplete.key=nullptr;{Room r(tables,incomplete,&original,1,123456789,Way::Incoming);require(r.decision()==D::Block);}
 require(liveTables==0&&liveObjects==0&&rows.at("u6").value==123456789);
 printf("PASS: %u private Photon room identity, real slot fields, vacancies, duplicate rejection and ownership assertions.\n",checks);
}
