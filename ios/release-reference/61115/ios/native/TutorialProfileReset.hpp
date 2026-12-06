#pragma once
#include <array>
#include <cstddef>
#include <cstdint>
#include <cstring>

namespace saomd {
inline bool tutorialProfileResetCaller(std::uintptr_t caller) {
  return caller == 0x721b4c || caller == 0x721e08;
}

inline bool preserveTutorialProfileOnReset(std::uintptr_t caller, bool freshEnrollment,
    bool battlePending, bool verifiedProfile) {
  return tutorialProfileResetCaller(caller) && freshEnrollment &&
    battlePending && verifiedProfile;
}

class RetainedTutorialProfile final {
  // This reset normally destroys these objects. Hide only these owning cells
  // from it so it can still clear its other caches and request state.
  static constexpr std::array<std::size_t,6> ownedVectors{0xc8,0xe0,0xf8,0x110,0x188,0x1a8};
  using Vector = std::array<std::uintptr_t,3>;
  unsigned char *api_;
  void *user_;
  std::array<Vector,ownedVectors.size()> vectors_;
public:
  explicit RetainedTutorialProfile(void *api) noexcept : api_(static_cast<unsigned char *>(api)) {
    std::memcpy(&user_,api_+0x60,sizeof(user_));
    std::memset(api_+0x60,0,sizeof(user_));
    for(std::size_t i=0;i<ownedVectors.size();++i){
      std::memcpy(vectors_[i].data(),api_+ownedVectors[i],sizeof(Vector));
      std::memset(api_+ownedVectors[i],0,sizeof(Vector));
    }
  }
  RetainedTutorialProfile(const RetainedTutorialProfile &)=delete;
  RetainedTutorialProfile &operator=(const RetainedTutorialProfile &)=delete;
  ~RetainedTutorialProfile(){
    for(std::size_t i=0;i<ownedVectors.size();++i)
      std::memcpy(api_+ownedVectors[i],vectors_[i].data(),sizeof(Vector));
    std::memcpy(api_+0x60,&user_,sizeof(user_));
  }
};
}
