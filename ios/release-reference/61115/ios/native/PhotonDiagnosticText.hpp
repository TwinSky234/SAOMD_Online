#pragma once
#include <cstdint>
#include <cstring>
#include <string>
namespace saomd {
// Borrow the original connectReturn(error, JString) text synchronously. Keep it
// in local device diagnostics only; never retain the SDK's temporary string.
inline std::string originalPhotonErrorText(const void *object){
 if(!object)return {};
 const char32_t *text;std::uint32_t length,capacity;
 auto bytes=static_cast<const unsigned char *>(object);
 std::memcpy(&text,bytes+8,8);std::memcpy(&capacity,bytes+16,4);std::memcpy(&length,bytes+20,4);
 if(!text||length>capacity||capacity>65536||length>512)return {};
 std::string result;result.reserve(length);
 for(unsigned i=0;i<length;++i){auto c=text[i];result.push_back(c>=32&&c<127?static_cast<char>(c):' ');}
 return result;
}
}
