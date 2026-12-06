#pragma once
#include "StartupProfileDelivery.hpp"
#include <array>
#include <cstring>
#include <cstdint>
#include <utility>
namespace saomd {
// Borrowed readback only, never an adoptable GameApi/model container. The
// backend wire-ID helper returns uint32_t; GameApi stores uint64_t at+80.
// Convert BY VALUE before copying sizeof(nativeOwner), so adjacent stack bytes
// cannot become the high half of the synthetic ownership-validation context.
inline std::array<unsigned char,0x630> startupProfileReadbackView(
 const StartupUserAllView &data,std::uint64_t nativeOwner,std::int32_t wallet=0){
 if(!data.user||!nativeOwner||nativeOwner>INT32_MAX||wallet<0)
  throw std::invalid_argument("Invalid profile readback identity");
 std::array<unsigned char,0x630> out{};
 std::memcpy(out.data()+0x60,&data.user,sizeof(data.user));
 std::memcpy(out.data()+0x80,&nativeOwner,sizeof(nativeOwner));
 for(auto spec:{std::pair<std::size_t,const std::uintptr_t *>{0xc8,data.items},
   {0xe0,data.characters},{0xf8,data.parties},{0x110,data.extraParties},
   {0x188,data.equipment},{0x1a8,data.titles}})
  std::memcpy(out.data()+spec.first,spec.second,sizeof(data.items));
 std::memcpy(out.data()+0x620,&wallet,sizeof(wallet));return out;
}
}
