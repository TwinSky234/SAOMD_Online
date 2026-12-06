#include "../native/NativeSectionResources.hpp"
#include <cassert>
#include <cstring>
#include <array>
#include <iostream>
struct DarwinString {
 alignas(8)std::array<unsigned char,24> bytes{};
 std::string value;
 explicit DarwinString(std::string text):value(std::move(text)){
  if(value.size()<23){std::memcpy(bytes.data(),value.data(),value.size());bytes[23]=value.size();}
  else{std::uint64_t data[]={reinterpret_cast<std::uintptr_t>(value.data()),value.size(),(std::uint64_t(1)<<63)|(value.size()+1)};std::memcpy(bytes.data(),data,24);}
 }
};
int main(){
 alignas(8)std::array<unsigned char,0x550> layer{};
 DarwinString background("en/images/background/2002/sky.png"),portrait("en/images/unit/icon_11001.png");
 alignas(8)std::array<unsigned char,48> textures{};
 std::memcpy(textures.data(),background.bytes.data(),24);std::memcpy(textures.data()+24,portrait.bytes.data(),24);
 std::uintptr_t vector[]={reinterpret_cast<std::uintptr_t>(textures.data()),reinterpret_cast<std::uintptr_t>(textures.data()+48),reinterpret_cast<std::uintptr_t>(textures.data()+48)};
 std::memcpy(layer.data()+0x3b0,vector,sizeof(vector));
 DarwinString ssbp("kirito.ssbp"),directory("en/ss/unit/kirito"),sound("en/sound/voice/kirito.ogg");
 alignas(8)std::array<unsigned char,64> model{},voice{};
 std::memcpy(model.data()+16,ssbp.bytes.data(),24);std::memcpy(model.data()+40,directory.bytes.data(),24);
 std::memcpy(voice.data()+16,sound.bytes.data(),24);
 auto queue=[&](unsigned offset,void *node){auto p=reinterpret_cast<std::uintptr_t>(node);std::uint64_t count=1;std::memcpy(layer.data()+offset+16,&p,8);std::memcpy(layer.data()+offset+24,&count,8);};
 queue(0x338,model.data());queue(0x4f0,voice.data());
 auto before=layer;auto paths=saomd::nativeSectionResources(layer.data());
 std::set<std::string> found(paths.begin(),paths.end());
 assert(found.count(background.value)&&found.count(portrait.value)&&found.count(sound.value));
 assert(found.count("en/ss/unit/kirito/kirito.ssbp"));
 assert(layer==before); // Only resource queues are read; no account or party writes.
 auto first=saomd::nativeSectionResources(layer.data());assert(paths==first);
 std::uint64_t oversized=20001;std::memcpy(layer.data()+0x508,&oversized,8);
 try{saomd::nativeSectionResources(layer.data());assert(false);}catch(const std::invalid_argument &){}
 layer=before;std::uint64_t count=2;std::memcpy(layer.data()+0x508,&count,8);
 auto self=reinterpret_cast<std::uintptr_t>(voice.data());std::memcpy(voice.data(),&self,8);
 try{saomd::nativeSectionResources(layer.data());assert(false);}catch(const std::invalid_argument &){}
 std::cout<<"PASS: original section queues, models, textures, sounds, replay, read-only extraction and malformed-queue rejection\n";
}
