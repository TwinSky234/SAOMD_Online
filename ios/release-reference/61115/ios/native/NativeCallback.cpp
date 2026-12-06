#include "NativeCallback.hpp"
#include <functional>
#include <string>
#include <vector>

static_assert(sizeof(void *) == 8);
static_assert(sizeof(std::string) == 24, "Unexpected libc++ string ABI");
static_assert(sizeof(std::vector<void *>) == 24, "Unexpected native vector ABI");
static_assert(sizeof(std::function<void()>) == 32, "Unexpected callback container ABI");

// These C entry points never cross an exception into a Gum listener.
extern "C" void *sao_native_clone_callback(const void *container, const void *expected_vtable) noexcept {
  try { return new saomd::NativeCallback(container, expected_vtable); }
  catch (...) { return nullptr; }
}
extern "C" void sao_native_destroy_callback(void *callback) noexcept {
  delete static_cast<saomd::NativeCallback *>(callback);
}
