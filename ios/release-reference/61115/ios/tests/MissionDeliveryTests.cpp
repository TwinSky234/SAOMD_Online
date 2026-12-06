#include "../native/MissionDelivery.hpp"
#include <functional>
#include <cstdio>
#include <cstdlib>
#include <cstring>

static int setters, callbacks;
static void require(bool value) { if (!value) std::abort(); }
static void set_id(saomd::NativeMission *record, std::uint32_t id) {
  ++setters; record->id = id;
  record->description = "Long synthetic mission description requiring owned string storage";
  record->master_type = record->daily ? 4 : 10;
  record->master_condition = 1;
}
int main() {
  std::string short_text = "probe";
  const auto *bytes = reinterpret_cast<const unsigned char *>(&short_text);
  require(bytes[23] == 5 && std::memcmp(bytes, "probe", 5) == 0);
  using V = saomd::MissionVector;
  V received_normal, received_daily;
  std::function<void(V *, V *, V *, V *, bool)> callback = [&](V *normal, V *daily, V *challenge, V *guild, bool ok) {
    ++callbacks; require(ok); require(challenge->empty() && guild->empty());
    received_normal = *normal; received_daily = *daily;
  };
  void *callable; std::memcpy(&callable, reinterpret_cast<const char *>(&callback) + 24, 8);
  saomd::MissionDelivery delivery(&callback, *static_cast<void **>(callable), set_id);
  delivery.deliver({{101,1,1,1,1,-1}}, {{3,0,2,2,3,1800000000}});
  require(setters == 2 && callbacks == 1);
  require(received_normal.size() == 1 && received_daily.size() == 1);
  require(!received_normal[0]->daily && received_normal[0]->master_type == 10);
  require(received_daily[0]->daily && received_daily[0]->master_type == 4);
  require(received_normal[0]->status == 1 && received_normal[0]->expires == -1);
  require(received_daily[0]->progress == 2 && received_daily[0]->target_value == 3);
  bool rejected = false;
  try { delivery.deliver({}, {}); } catch (const std::runtime_error &) { rejected = true; }
  require(rejected);
  for (auto *r : received_normal) delete r;
  for (auto *r : received_daily) delete r;
  std::puts("PASS: native mission layout, current Darwin string ABI, ownership transfer and callback delivery.");
}
