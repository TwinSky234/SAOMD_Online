#pragma once
#include "NativeUserInfo.hpp"
#include <set>
namespace saomd {
// Original LoadLayer queues, verified at6be2f8/6be5fc/6be860/6be9c0.
// Borrowed Darwin strings are copied before asynchronous work begins.
inline std::vector<std::string> nativeSectionResources(const void *layer){
 if(!layer)throw std::invalid_argument("Section loader unavailable");
 std::set<std::string> paths;
 auto add=[&](const void *text){auto path=readNativeDarwinString(text);
  if(path.find('\0')!=std::string::npos)throw std::invalid_argument("Invalid section path");
  if(!path.empty())paths.insert(std::move(path));
 };
 for(unsigned offset:{0x3b0u,0x3c8u}){
  auto base=static_cast<const unsigned char *>(layer)+offset;
  auto first=scoutRead<std::uintptr_t>(base,0),last=scoutRead<std::uintptr_t>(base,8),capacity=scoutRead<std::uintptr_t>(base,16);
  if((!first&&(last||capacity))||last<first||capacity<last||(last-first)%24||(last-first)/24>20000)
   throw std::invalid_argument("Invalid section texture queue");
  for(auto p=first;p<last;p+=24)add(reinterpret_cast<const void *>(p));
 }
 for(unsigned offset:{0x338u,0x360u,0x4f0u}){
  auto base=static_cast<const unsigned char *>(layer)+offset;
  auto node=scoutRead<std::uintptr_t>(base,16);
  auto count=scoutRead<std::uint64_t>(base,24);
  if(count>20000)throw std::invalid_argument("Oversized section resource queue");
  std::set<std::uintptr_t> seen;
  for(std::uint64_t i=0;i<count;++i){
   if(!node||node%8||!seen.insert(node).second)throw std::invalid_argument("Invalid section resource node");
   auto p=reinterpret_cast<const unsigned char *>(node);add(p+16);
   if(offset!=0x4f0){
    add(p+40);
    auto file=readNativeDarwinString(p+16),directory=readNativeDarwinString(p+40);
    if(!file.empty()&&!directory.empty()&&file.front()!='/'){
     auto joined=directory+(directory.back()=='/'?"":"/")+file;
     paths.insert(joined);
     // Older SSBP queues can retain a model key without its extension.
     // Only candidates actually present in the pinned inventory are fetched.
     if(file.find('.')==std::string::npos){paths.insert(file+".ssbp");paths.insert(joined+".ssbp");}
    }
   }
   node=scoutRead<std::uintptr_t>(p,0);
  }
 }
 return {paths.begin(),paths.end()};
}
}
