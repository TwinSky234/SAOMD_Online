// Borrowed build609 cocos2d::Value wire view. The bridge owns all allocations;
// original decoders may READ it, but must never destroy/move/retain these Values.
// Map/hash compatibility requires the original ARM64 lookup regression to pass.
#pragma once
#include <cstdint>
#include <cstddef>
#include <cstring>
#include <string>
#include <unordered_map>
#include <vector>
#include <stdexcept>
#include <utility>

namespace saomd {
class NativeValue;
using NativeValueMap=std::unordered_map<std::string,NativeValue>;
using NativeValueVector=std::vector<NativeValue>;
class NativeValue {
  union Data { std::int32_t integer; std::uint32_t unsigned_integer; double real; void *pointer; std::uint64_t bits; Data():bits(0){} } data_;
  std::int32_t type_=0;
  std::int32_t padding_=0;
  explicit NativeValue(std::int32_t tag,void *p):type_(tag) { data_.pointer=p; }
  void clear() noexcept {
    if (type_==9) delete static_cast<std::string *>(data_.pointer);
    else if (type_==10) delete static_cast<NativeValueVector *>(data_.pointer);
    else if (type_==11) delete static_cast<NativeValueMap *>(data_.pointer);
    type_=0; data_.bits=0;
  }
public:
  NativeValue()=default;
  static NativeValue signedInteger(std::int32_t n) { NativeValue v;v.type_=2;v.data_.integer=n;return v; }
  static NativeValue unsignedInteger(std::uint32_t n) { NativeValue v;v.type_=3;v.data_.unsigned_integer=n;return v; }
  static NativeValue signedInteger64(std::int64_t n) { NativeValue v;v.type_=4;std::memcpy(&v.data_.bits,&n,8);return v; }
  static NativeValue unsignedInteger64(std::uint64_t n) { NativeValue v;v.type_=5;v.data_.bits=n;return v; }
  static NativeValue real(double n) { NativeValue v;v.type_=7;v.data_.real=n;return v; }
  static NativeValue boolean(bool n) { NativeValue v;v.type_=8;v.data_.bits=n;return v; }
  static NativeValue string(std::string n) { return NativeValue(9,new std::string(std::move(n))); }
  static NativeValue vector(NativeValueVector n) { return NativeValue(10,new NativeValueVector(std::move(n))); }
  static NativeValue map(NativeValueMap n) { return NativeValue(11,new NativeValueMap(std::move(n))); }
  NativeValue(const NativeValue &other):type_(other.type_) {
    if(type_==9) data_.pointer=new std::string(*static_cast<std::string *>(other.data_.pointer));
    else if(type_==10) data_.pointer=new NativeValueVector(*static_cast<NativeValueVector *>(other.data_.pointer));
    else if(type_==11) data_.pointer=new NativeValueMap(*static_cast<NativeValueMap *>(other.data_.pointer));
    else data_.bits=other.data_.bits;
  }
  NativeValue(NativeValue &&other) noexcept:type_(std::exchange(other.type_,0)) {data_.bits=std::exchange(other.data_.bits,0);}
  NativeValue &operator=(NativeValue other) noexcept { std::swap(data_.bits,other.data_.bits);std::swap(type_,other.type_);return *this; }
  ~NativeValue(){clear();}
  std::int32_t tag() const noexcept{return type_;}
  const void *data() const noexcept{return data_.pointer;}
  const NativeValueMap &asMap() const {if(type_!=11)throw std::invalid_argument("Value is not a map");return *static_cast<NativeValueMap *>(data_.pointer);}
  const NativeValueVector &asVector() const {if(type_!=10)throw std::invalid_argument("Value is not a vector");return *static_cast<NativeValueVector *>(data_.pointer);}
};
static_assert(sizeof(NativeValue)==16);
static_assert(alignof(NativeValue)==8);
static_assert(sizeof(std::string)==24);
static_assert(sizeof(NativeValueVector)==24);
static_assert(sizeof(NativeValueMap)==40);
}
