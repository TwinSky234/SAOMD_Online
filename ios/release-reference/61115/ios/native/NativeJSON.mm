#include "NativeJSON.hpp"
#include <cmath>

namespace saomd {
namespace {
struct Budget {std::size_t nodes=0,bytes=0;};
std::string text(NSString *input,Budget &budget,std::size_t limit) {
  NSData *data=[input dataUsingEncoding:NSUTF8StringEncoding allowLossyConversion:NO];
  if(!data || data.length>limit || data.length>4194304-budget.bytes)
    throw std::invalid_argument("Native JSON string limit");
  budget.bytes+=data.length;
  // Embedded NUL keys/strings are rejected: original decoder helpers sometimes
  // use c_str() and would otherwise interpret a different field identity.
  if(data.length && std::memchr(data.bytes,0,data.length))throw std::invalid_argument("Native JSON embedded NUL");
  if(!data.length)return {};
  return std::string(static_cast<const char *>(data.bytes),data.length);
}
NativeValue convert(id input,Budget &budget,unsigned depth) {
  if(++budget.nodes>131072 || depth>32)throw std::invalid_argument("Native JSON nesting/node limit");
  if(input==NSNull.null)return {};
  if([input isKindOfClass:NSString.class])return NativeValue::string(text(input,budget,65536));
  if([input isKindOfClass:NSNumber.class]) {
    if(CFGetTypeID((__bridge CFTypeRef)input)==CFBooleanGetTypeID())return NativeValue::boolean([input boolValue]);
    const char *kind=[input objCType];
    if(kind&&(*kind=='Q'||*kind=='q')){
      if(*kind=='Q'&&[input unsignedLongLongValue]>UINT32_MAX)return NativeValue::unsignedInteger64([input unsignedLongLongValue]);
      if(*kind=='q'&&([input longLongValue]<INT32_MIN||[input longLongValue]>UINT32_MAX))return NativeValue::signedInteger64([input longLongValue]);
    }
    double n=[input doubleValue];
    if(!std::isfinite(n))throw std::invalid_argument("Non-finite native JSON number");
    if(std::trunc(n)==n) {
      if(n>=INT32_MIN && n<=INT32_MAX)return NativeValue::signedInteger(static_cast<std::int32_t>(n));
      if(n>INT32_MAX && n<=UINT32_MAX)return NativeValue::unsignedInteger(static_cast<std::uint32_t>(n));
      throw std::invalid_argument("Integer outside supported native range");
    }
    return NativeValue::real(n);
  }
  if([input isKindOfClass:NSArray.class]) {
    if([input count]>10000)throw std::invalid_argument("Native JSON array limit");
    NativeValueVector items;items.reserve([input count]);
    for(id item in input)items.push_back(convert(item,budget,depth+1));
    return NativeValue::vector(std::move(items));
  }
  if([input isKindOfClass:NSDictionary.class]) {
    if([input count]>10000)throw std::invalid_argument("Native JSON map limit");
    NativeValueMap map;
    for(id key in input) {
      if(![key isKindOfClass:NSString.class])throw std::invalid_argument("Native JSON key must be a string");
      auto nativeKey=text(key,budget,1024);
      auto inserted=map.emplace(std::move(nativeKey),convert(input[key],budget,depth+1));
      if(!inserted.second)throw std::invalid_argument("Duplicate native JSON key");
    }
    return NativeValue::map(std::move(map));
  }
  throw std::invalid_argument("Unsupported native JSON object");
}
}
namespace {
id decode(const NativeValue &v,Budget &budget,unsigned depth){
 if(++budget.nodes>131072||depth>32)throw std::invalid_argument("Native map nesting/node limit");
 std::uint64_t bits=0;std::memcpy(&bits,&v,8);
 switch(v.tag()){
  case 0:return NSNull.null;
  case 1:return @((unsigned char)bits);
  case 2:return @((std::int32_t)bits);
  case 3:return @((std::uint32_t)bits);
  case 4:return @((std::int64_t)bits);
  case 5:return @(bits);
  case 6:{float f;std::memcpy(&f,&bits,4);if(!std::isfinite(f))throw std::invalid_argument("Native nonfinite float");return @(f);}
  case 7:{double d;std::memcpy(&d,&bits,8);if(!std::isfinite(d))throw std::invalid_argument("Native nonfinite double");return @(d);}
  case 8:if((bits&255)>1)throw std::invalid_argument("Native invalid boolean");return @((BOOL)(bits&255));
  case 9:{auto str=static_cast<const std::string *>(v.data());if(!str||str->size()>65536||str->size()>4194304-budget.bytes)throw std::invalid_argument("Native string limit");budget.bytes+=str->size();
    NSString *text=[[NSString alloc]initWithBytes:str->data() length:str->size() encoding:NSUTF8StringEncoding];if(!text||str->find('\0')!=std::string::npos)throw std::invalid_argument("Native string encoding");return text;}
  case 10:{const auto &a=v.asVector();if(a.size()>10000)throw std::invalid_argument("Native vector limit");NSMutableArray *out=[NSMutableArray array];for(const auto &e:a)[out addObject:decode(e,budget,depth+1)];return out;}
  case 11:{const auto &m=v.asMap();if(m.size()>10000)throw std::invalid_argument("Native map limit");NSMutableDictionary *out=[NSMutableDictionary dictionary];for(const auto &e:m){
    if(e.first.size()>1024||e.first.size()>4194304-budget.bytes)throw std::invalid_argument("Native key limit");budget.bytes+=e.first.size();NSString *key=[[NSString alloc]initWithBytes:e.first.data() length:e.first.size() encoding:NSUTF8StringEncoding];if(!key||e.first.find('\0')!=std::string::npos||out[key])throw std::invalid_argument("Native key encoding");out[key]=decode(e.second,budget,depth+1);}return out;}
  default:throw std::invalid_argument("Unsupported native tag");
 }
}
}
NSDictionary *nativeJSONDictionary(const NativeValueMap &input){
 // Make no NativeValue copy of a borrowed map: original cocos allocations stay owned by the engine.
 Budget budget;NSMutableDictionary *out=[NSMutableDictionary dictionary];
 if(input.size()>10000)throw std::invalid_argument("Native root map limit");
 for(const auto &e:input){if(e.first.size()>1024||e.first.size()>4194304-budget.bytes)throw std::invalid_argument("Native root key limit");budget.bytes+=e.first.size();NSString *key=[[NSString alloc]initWithBytes:e.first.data() length:e.first.size() encoding:NSUTF8StringEncoding];if(!key||e.first.find('\0')!=std::string::npos||out[key])throw std::invalid_argument("Native root key encoding");out[key]=decode(e.second,budget,1);}return out;
}
NativeValue nativeJSONMap(NSDictionary *input) {
  if(![input isKindOfClass:NSDictionary.class])throw std::invalid_argument("Native JSON root must be a map");
  Budget budget;
  return convert(input,budget,0);
}
}
