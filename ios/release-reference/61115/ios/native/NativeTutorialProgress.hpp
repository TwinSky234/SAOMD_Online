#pragma once
#include "ScoutRoster.hpp"
#include <functional>
#include <limits>
namespace saomd {
struct NativeTutorialRow {std::uint32_t type,version,step;bool cleared;};
// build609: singleton554060 reads image+139d758, and only creates a manager
// when null. The preservation reader never calls that constructor/getter.
// Decoder5565d0 owns a map<uint32,UserTutorial*> at manager+28; absence is
// not completion. These are cached tutorial rows, not a full quest export.
inline std::vector<NativeTutorialRow> readNativeTutorialProgress(const void *manager){
 if(!manager)throw std::invalid_argument("Tutorial manager unavailable");
 const auto sentinel=reinterpret_cast<std::uintptr_t>(manager)+0x30;
 auto begin=scoutRead<std::uintptr_t>(manager,0x28),root=scoutRead<std::uintptr_t>(manager,0x30);
 auto count=scoutRead<std::uint64_t>(manager,0x38);
 if(count>4096||(!count&&(root||begin!=sentinel))||(count&&(!root||root%8)))throw std::invalid_argument("Invalid tutorial tree");
 std::vector<NativeTutorialRow> rows;std::unordered_set<std::uintptr_t> seen,objects;std::uintptr_t first=0;
 std::function<void(std::uintptr_t,std::uintptr_t,std::uint64_t,std::uint64_t,unsigned)> visit;
 visit=[&](auto node,auto parent,auto low,auto high,unsigned depth){
  if(!node)return;
  if(node==sentinel||node%8||depth>64||seen.size()>=count||!seen.insert(node).second)throw std::invalid_argument("Invalid tutorial node");
  auto p=reinterpret_cast<const void *>(node);
  if(scoutRead<std::uintptr_t>(p,0x10)!=parent)throw std::invalid_argument("Invalid tutorial parent");
  auto key=scoutRead<std::uint32_t>(p,0x20);auto object=scoutRead<std::uintptr_t>(p,0x28);
  if(key<low||key>=high||!object||object%4||!objects.insert(object).second)throw std::invalid_argument("Invalid tutorial identity");
  visit(scoutRead<std::uintptr_t>(p,0),node,low,key,depth+1);
  if(!first)first=node;
  auto record=reinterpret_cast<const void *>(object);auto cleared=scoutRead<std::uint8_t>(record,0xc);
  if(scoutRead<std::uint32_t>(record,0)!=key||cleared>1)throw std::invalid_argument("Invalid tutorial record");
  rows.push_back({key,scoutRead<std::uint32_t>(record,4),scoutRead<std::uint32_t>(record,8),cleared!=0});
  visit(scoutRead<std::uintptr_t>(p,8),node,std::uint64_t(key)+1,high,depth+1);
 };
 visit(root,sentinel,0,std::uint64_t(UINT32_MAX)+1,0);
 if(rows.size()!=count||(count&&begin!=first)||root!=scoutRead<std::uintptr_t>(manager,0x30)||count!=scoutRead<std::uint64_t>(manager,0x38))throw std::invalid_argument("Tutorial tree changed");
 return rows;
}
}
