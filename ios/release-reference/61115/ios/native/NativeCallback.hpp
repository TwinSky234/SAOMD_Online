// Build609 libc++ __value_func callback ownership, not a general C++ ABI shim.
// RTTI/vtable fingerprints must be verified by the feature adapter before use.
#pragma once
#include <cstdint>
#include <cstring>
#include <stdexcept>
#include <utility>

namespace saomd {
class NativeCallback final {
  void *callable_ = nullptr;
public:
  NativeCallback(const void *container, const void *expected_vtable) {
    if (!container || !expected_vtable) throw std::invalid_argument("Missing native callback identity");
    void *original = nullptr;
    // Darwin build609 uses a 24-byte inline buffer and a pointer at+0x18.
    // Android's 48-byte container/pointer at+0x20 must never be reused here.
    std::memcpy(&original, static_cast<const unsigned char *>(container) + 24, 8);
    if (!original || *static_cast<void **>(original) != expected_vtable)
      throw std::invalid_argument("Unexpected native callback type");
    auto table = *static_cast<void ***>(original);
    using Clone = void *(*)(const void *);
    callable_ = reinterpret_cast<Clone>(table[2])(original);
    if (!callable_) throw std::runtime_error("Original callback clone failed");
    if (*static_cast<void **>(callable_) != expected_vtable) {
      auto clone_table = *static_cast<void ***>(callable_);
      reinterpret_cast<void (*)(void *)>(clone_table[5])(callable_);
      callable_ = nullptr;
      throw std::runtime_error("Native clone changed callback type");
    }
  }
  NativeCallback(const NativeCallback &) = delete;
  NativeCallback &operator=(const NativeCallback &) = delete;
  NativeCallback(NativeCallback &&other) noexcept : callable_(std::exchange(other.callable_, nullptr)) {}
  ~NativeCallback() {
    if (callable_) {
      auto table = *static_cast<void ***>(callable_);
      reinterpret_cast<void (*)(void *)>(table[5])(callable_);
    }
  }
  // SignatureArgs must be the verified original std::function signature.
  // libc++'s virtual call forwards value parameters as rvalue references.
  template<class... SignatureArgs> void invoke(SignatureArgs... args) const {
    if (!callable_) throw std::runtime_error("Native callback already moved");
    auto table = *static_cast<void ***>(callable_);
    using Invoke = void (*)(void *, SignatureArgs &&...);
    reinterpret_cast<Invoke>(table[6])(callable_, std::forward<SignatureArgs>(args)...);
  }
};
}
