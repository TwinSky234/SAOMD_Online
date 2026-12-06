// Original build609 UserReward, decoded at0x5bc1cc and freed at0x401358.
#pragma once
#include "NativeCallback.hpp"
#include <cstddef>
#include <memory>
#include <string>
#include <unordered_set>
#include <vector>

namespace saomd {
struct NativeGift {
  std::uint32_t id = 0, reserved0 = 0;
  std::uint8_t type = 0;
  std::uint8_t padding[3]{};
  std::uint32_t item_id = 0, reason_id = 0, reserved1 = 0;
  std::string description;
  std::int32_t level = 0, amount = 0, reserved2 = 0, expires = -1;
};
static_assert(sizeof(NativeGift) == 64);
static_assert(offsetof(NativeGift,type) == 8);
static_assert(offsetof(NativeGift,item_id) == 12);
static_assert(offsetof(NativeGift,reason_id) == 16);
static_assert(offsetof(NativeGift,description) == 24);
static_assert(offsetof(NativeGift,level) == 48);
static_assert(offsetof(NativeGift,amount) == 52);
static_assert(offsetof(NativeGift,expires) == 60);
struct GiftRow {
  std::uint32_t id, item_id, reason_id;
  std::uint8_t type;
  std::int32_t level, amount, expires;
};
using GiftVector = std::vector<NativeGift *>;
class GiftDelivery final {
  NativeCallback callback_;
  bool consumed_ = false;
public:
  GiftDelivery(const void *container, const void *expected) : callback_(container,expected) {}
  void fail() {
    if (consumed_) return;
    consumed_ = true;
    const std::string message;
    callback_.invoke<GiftVector *,std::int32_t,bool,const std::string &,std::int32_t>(nullptr,0,false,message,-1);
  }
  void deliver(const std::vector<GiftRow> &rows, std::int32_t total) {
    if (consumed_) throw std::runtime_error("Gift callback already consumed");
    if (rows.size() > 100 || total < 0 || static_cast<std::size_t>(total) < rows.size())
      throw std::invalid_argument("Invalid Gift page size/count");
    std::unordered_set<std::uint32_t> seen;
    std::vector<std::unique_ptr<NativeGift>> ownership;
    GiftVector pointers;
    for (const auto &row : rows) {
      if (!row.id || !row.reason_id || !row.type || row.amount < 1 || row.level < 0 || row.expires < -1 || !seen.insert(row.id).second)
        throw std::invalid_argument("Invalid Gift row");
      auto gift = std::make_unique<NativeGift>();
      gift->id=row.id; gift->item_id=row.item_id; gift->reason_id=row.reason_id; gift->type=row.type;
      gift->level=row.level; gift->amount=row.amount; gift->expires=row.expires;
      // Original decoder leaves description empty; the game localizes reason_id.
      pointers.push_back(gift.get()); ownership.push_back(std::move(gift));
    }
    const std::string message;
    consumed_=true;
    callback_.invoke<GiftVector *,std::int32_t,bool,const std::string &,std::int32_t>(&pointers,total,true,message,200);
    // The original non-count-only GameApi callback copies pointers into its
    // owned vector. Its clear function destroys the string and each64B record.
    for (auto &gift : ownership) gift.release();
  }
};
}
