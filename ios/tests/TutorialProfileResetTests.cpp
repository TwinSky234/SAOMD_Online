#include "../native/TutorialProfileReset.hpp"
#include <cassert>

int main(){
  using namespace saomd;
  for(auto caller:{0x721b4c,0x721e08}){
    assert(preserveTutorialProfileOnReset(caller,true,true,true));
    assert(!preserveTutorialProfileOnReset(caller,false,true,true));
    assert(!preserveTutorialProfileOnReset(caller,true,false,true));
    assert(!preserveTutorialProfileOnReset(caller,true,true,false));
  }
  assert(!preserveTutorialProfileOnReset(0x7234d0,true,true,true));
  assert(!preserveTutorialProfileOnReset(0x3fd138,true,true,true));

  using Vector = std::array<std::uintptr_t,3>;
  constexpr std::array<std::size_t,6> offsets{0xc8,0xe0,0xf8,0x110,0x188,0x1a8};
  std::array<unsigned char,0xc90> api{};
  std::uintptr_t user=0x1000,owner=100001234;
  std::memcpy(api.data()+0x60,&user,sizeof(user));
  std::memcpy(api.data()+0x80,&owner,sizeof(owner));
  for(auto offset:offsets){
    Vector data{offset+0x1000,offset+0x1008,offset+0x1010};
    std::memcpy(api.data()+offset,data.data(),sizeof(data));
  }
  api[0x644]=1;
  const auto previous=api;
  unsigned resets=0;
  {
    RetainedTutorialProfile retained(api.data());
    const std::uintptr_t emptyUser=0;
    const Vector emptyVector{};
    assert(!std::memcmp(api.data()+0x60,&emptyUser,sizeof(emptyUser)));
    assert(!std::memcmp(api.data()+0x80,&owner,sizeof(owner)));
    for(auto offset:offsets)
      assert(!std::memcmp(api.data()+offset,emptyVector.data(),sizeof(emptyVector)));
    // Run an unrelated part of the reset while the owned model cells are absent.
    api[0x644]=0;
    ++resets;
  }
  auto expected=previous;
  expected[0x644]=0;
  assert(resets==1&&api==expected);
}
