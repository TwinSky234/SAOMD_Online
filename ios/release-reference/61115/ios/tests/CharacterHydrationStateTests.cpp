#include "../native/CharacterHydrationState.hpp"
#include <array>
#include <cstdio>
#include <cstdlib>
static unsigned checks;static void require(bool b){if(!b)std::abort();++checks;}
template<class T>static void put(void *p,std::size_t n,T v){std::memcpy(static_cast<unsigned char *>(p)+n,&v,sizeof(v));}
static void vector(void *object,std::size_t offset,void *begin,std::size_t bytes){
  put(object,offset,reinterpret_cast<std::uintptr_t>(begin));put(object,offset+8,reinterpret_cast<std::uintptr_t>(begin)+bytes);put(object,offset+16,reinterpret_cast<std::uintptr_t>(begin)+bytes);
}
static std::uint32_t getter(const void *p){return saomd::scoutRead<std::uint32_t>(p,0);}
int main(){
  alignas(8) std::array<unsigned char,0x830> object{};alignas(8)std::array<unsigned char,0x78> color{};
  auto empty=saomd::readCharacterHydrationState(object.data(),getter);
  require(empty.colors.empty()&&empty.slots.empty()&&empty.evolutionGroups.empty()&&empty.sorties.empty());
  std::array<std::uint32_t,2> groups{11,12};std::array<std::uint32_t,4> slots{1,70001,4,6};std::array<std::uint32_t,4> sorties{7,2,1,600};
  std::array<void *,2> colors{color.data(),nullptr};put(color.data(),0x10,std::uint32_t(3));
  vector(object.data(),0x798,groups.data(),sizeof(groups));vector(object.data(),0x778,slots.data(),sizeof(slots));
  vector(object.data(),0x7b0,colors.data(),sizeof(colors));vector(object.data(),0x818,sorties.data(),sizeof(sorties));
  put(object.data(),0x2bc,std::uint32_t(123));put(object.data(),0x2c0,std::int32_t(4));put(object.data(),0x2c4,std::int32_t(1));put(object.data(),0x2c8,std::int32_t(900));
  const auto original=object;auto state=saomd::readCharacterHydrationState(object.data(),getter);
  require(state.evolutionGroups==std::vector<std::uint32_t>({11,12}));require(state.colors==std::vector<std::uint32_t>({3}));
  require(state.slots.size()==1&&state.slots[0].slot==1&&state.slots[0].master==70001&&state.slots[0].level==4&&state.slots[0].maxLevel==6);
  require(state.dungeon.quest==123&&state.dungeon.used==4&&state.dungeon.dead==1&&state.dungeon.limit==900);
  require(state.sorties.size()==1&&state.sorties[0].quest==7&&state.sorties[0].used==2&&state.sorties[0].limit==600);
  require(object==original);
  auto payload=saomd::characterHydrationOverlay(state);
  require(payload.size()==5&&!payload.count("id")&&!payload.count("level")&&!payload.count("party"));
  const auto &slot=payload.at("slot_skill").asVector()[0].asMap();
  require(saomd::scoutRead<std::uint32_t>(&slot.at("master_slot_skill_id"),0)==70001);
  require(saomd::scoutRead<std::int32_t>(&slot.at("max_level"),0)==6);
  const auto &dungeon=payload.at("dungeon_status").asMap();require(saomd::scoutRead<std::int32_t>(&dungeon.at("limit_sortie_time"),0)==900);
  require(state==saomd::readCharacterHydrationState(object.data(),getter));
  auto changed=state;changed.colors={4};require(!(changed==state));
  put(object.data(),0x780,reinterpret_cast<std::uintptr_t>(slots.data())+15);
  bool stopped=false;try{saomd::readCharacterHydrationState(object.data(),getter);}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  object=original;colors[0]=nullptr;stopped=false;try{saomd::readCharacterHydrationState(object.data(),getter);}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  std::printf("PASS: %u original character metadata snapshot/overlay and identity preservation assertions.\n",checks);
}
