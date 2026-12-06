#pragma once
#include "CharacterHydrationState.hpp"
#include <array>
#include <algorithm>
namespace saomd {
using NativeFlagGetter=std::uint8_t(*)(const void *);
using NativeActiveSkillMasters=std::vector<std::uint32_t>(*)(const void *,std::uint32_t);
using NativePassiveSkillMasters=std::vector<std::uint32_t>(*)(const void *);
struct NativeCharacterSaveRecord {
  std::uint32_t id=0,master=0,level=0,evolution=0,conditionMain=0,conditionAssist=0;
  std::int32_t exp=0,maxExp=0,limitBreak=0,abilityRelease=0,illustration=0,color=0;
  bool restrictedItem=false;
  bool disableAcceleration=false;
  std::array<std::int32_t,10> abilities{};
  std::array<std::uint32_t,3> activeLevels{},passiveStatus{};
  std::vector<std::uint32_t> activeMasters,passiveMasters;
  CharacterHydrationState metadata;
};
struct NativeCharacterSaveState {std::uint64_t owner;std::vector<NativeCharacterSaveRecord> records;};
// Read-only build609 fields used by full decoder23216c. Active and passive
// skill storage uses distinct original protected-value types/getters.
inline NativeCharacterSaveState readNativeCharacterSave(const void *api,ScoutMasterGetter master,ScoutLevelGetter number,
    ScoutMasterGetter passive,NativeFlagGetter flag,NativeActiveSkillMasters activeMasters,NativePassiveSkillMasters passiveMasters){
  if(!passive||!flag||!activeMasters||!passiveMasters)throw std::invalid_argument("Native character save getters unavailable");
  auto roster=readScoutRoster(api,master,number);NativeCharacterSaveState state{scoutRead<std::uint64_t>(api,0x80),{}};
  for(const auto &row:roster){
    auto p=static_cast<const unsigned char *>(row.object);NativeCharacterSaveRecord record;
    record.id=row.id;record.master=row.master;record.level=row.level;
    record.exp=number(p+0x98);record.maxExp=scoutRead<std::int32_t>(p,0xc0);
    record.limitBreak=number(p+0x268);record.abilityRelease=number(p+0x290);
    record.illustration=scoutRead<std::int32_t>(p,0x2cc);record.color=scoutRead<std::int32_t>(p,0x7c8);
    record.evolution=scoutRead<std::uint32_t>(p,0x790);record.conditionMain=scoutRead<std::uint32_t>(p,0x7e8);
    record.conditionAssist=scoutRead<std::uint32_t>(p,0x7ec);
    auto used=flag(p+0x2d8);if(used>1)throw std::invalid_argument("Invalid native restricted-item flag");record.restrictedItem=used!=0;
    auto disabled=scoutRead<std::uint8_t>(p,0x2d0);if(disabled>1)throw std::invalid_argument("Invalid acceleration skill flag");record.disableAcceleration=disabled!=0;
    for(std::size_t i=0;i<10;++i)record.abilities[i]=number(p+0xc8+i*0x28);
    for(std::size_t i=0;i<3;++i){record.activeLevels[i]=master(p+0x330+i*0x28);record.passiveStatus[i]=passive(p+0x3a8+i*0x28);}
    record.metadata=readCharacterHydrationState(p,master);
    // These original accessors return owned temporary vectors of master IDs,
    // applying native slot-skill replacements. Darwin vector ABI is24 bytes.
    record.activeMasters=activeMasters(p,1);record.passiveMasters=passiveMasters(p);
    if(record.activeMasters.size()>3||record.passiveMasters.size()>3)throw std::invalid_argument("Unsupported native skill layout");
    if(record.exp<0||record.maxExp<0||record.limitBreak<0||record.abilityRelease<0||record.illustration<0||record.color<0)
      throw std::invalid_argument("Invalid native character progression fields");
    // Recheck identity after the getters; no native object can be silently
    // reassigned to another account while this snapshot is being assembled.
    if(scoutRead<std::uint32_t>(p,0x10)!=row.id||scoutRead<std::uint64_t>(p,0x68)!=state.owner||master(p+0x18)!=row.master||number(p+0x70)!=static_cast<std::int32_t>(row.level))
      throw std::invalid_argument("Native character changed during capture");
    state.records.push_back(std::move(record));
  }
  if(scoutRead<std::uint64_t>(api,0x80)!=state.owner)throw std::invalid_argument("Native roster owner changed during capture");
  std::sort(state.records.begin(),state.records.end(),[](const auto &a,const auto &b){return a.id<b.id;});return state;
}
}
