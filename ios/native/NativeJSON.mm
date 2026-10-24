#include "NativeJSON.hpp"
#include <cmath>

namespace saomd {
namespace {
struct Budget {std::size_t nodes=0,bytes=0;};
std::string text(NSString *input,Budget &budget,std::size_t limit) {
  NSData *data=[input dataUsingEncoding:NSUTF8StringEncoding allowLossyConversion:NO];
  if(!data || data.length>limit || data.length>262144-budget.bytes)
    throw std::invalid_argument("Native JSON string limit");
  budget.bytes+=data.length;
  // Embedded NUL keys/strings are rejected: original decoder helpers sometimes
  // use c_str() and would otherwise interpret a different field identity.
  if(data.length && std::memchr(data.bytes,0,data.length))throw std::invalid_argument("Native JSON embedded NUL");
  if(!data.length)return {};
  return std::string(static_cast<const char *>(data.bytes),data.length);
}
NativeValue convert(id input,Budget &budget,unsigned depth) {
  if(++budget.nodes>8192 || depth>32)throw std::invalid_argument("Native JSON nesting/node limit");
  if(input==NSNull.null)return {};
  if([input isKindOfClass:NSString.class])return NativeValue::string(text(input,budget,65536));
  if([input isKindOfClass:NSNumber.class]) {
    if(CFGetTypeID((__bridge CFTypeRef)input)==CFBooleanGetTypeID())return NativeValue::boolean([input boolValue]);
    double n=[input doubleValue];
    if(!std::isfinite(n))throw std::invalid_argument("Non-finite native JSON number");
    if(std::trunc(n)==n) {
      if(n>=INT32_MIN && n<=INT32_MAX)return NativeValue::signedInteger(static_cast<std::int32_t>(n));
      if(n>INT32_MAX && n<=UINT32_MAX)return NativeValue::unsignedInteger(static_cast<std::uint32_t>(n));
      throw std::invalid_argument("Unverified native64-bit integer tag");
    }
    return NativeValue::real(n);
  }
  if([input isKindOfClass:NSArray.class]) {
    if([input count]>8192)throw std::invalid_argument("Native JSON array limit");
    NativeValueVector items;items.reserve([input count]);
    for(id item in input)items.push_back(convert(item,budget,depth+1));
    return NativeValue::vector(std::move(items));
  }
  if([input isKindOfClass:NSDictionary.class]) {
    if([input count]>8192)throw std::invalid_argument("Native JSON map limit");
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
NativeValue nativeJSONMap(NSDictionary *input) {
  if(![input isKindOfClass:NSDictionary.class])throw std::invalid_argument("Native JSON root must be a map");
  Budget budget;
  return convert(input,budget,0);
}
}
