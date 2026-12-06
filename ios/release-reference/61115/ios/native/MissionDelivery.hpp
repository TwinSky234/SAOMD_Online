// Pinned build609 Mission layout and original GameApi list callback.
#pragma once
#include "NativeCallback.hpp"
#include <cstddef>
#include <cstdint>
#include <memory>
#include <string>
#include <vector>

namespace saomd {
struct NativeMission {
  std::uint32_t id = 0;
  std::int32_t status = 0, progress = 0, padding0 = 0;
  std::string description;
  std::int32_t master_type = 0, master_condition = 0;
  bool daily = false;
  unsigned char padding1[3]{};
  std::int32_t current_value = 0, target_value = 0, expires = -1;
  bool guild = false;
  unsigned char padding2[7]{};
};
static_assert(sizeof(NativeMission) == 72);
static_assert(offsetof(NativeMission, description) == 0x10);
static_assert(offsetof(NativeMission, daily) == 0x30);
static_assert(offsetof(NativeMission, current_value) == 0x34);
static_assert(offsetof(NativeMission, target_value) == 0x38);
static_assert(offsetof(NativeMission, expires) == 0x3c);
static_assert(offsetof(NativeMission, guild) == 0x40);

struct MissionRow {
  std::uint32_t id;
  std::int32_t status, progress, current_value, target_value, expires;
};
using MissionSetter = void (*)(NativeMission *, std::uint32_t);
using MissionVector = std::vector<NativeMission *>;

struct NativeGuildMission {
  std::uint32_t group = 0, position = 0, master_id = 0;
  std::int32_t starts = 0, expires = -1, guild_expires = -1;
  std::uint64_t contributor = 0;
  std::int32_t contributor_rank = 0, padding = 0;
  std::string contributor_name;
  std::int32_t progress = 0, current = 0, target = 0, status = 0, bingo = 0;
};
static_assert(sizeof(NativeGuildMission) == 0x58);
static_assert(offsetof(NativeGuildMission, contributor_name) == 0x28);
static_assert(offsetof(NativeGuildMission, progress) == 0x40);
static_assert(offsetof(NativeGuildMission, bingo) == 0x50);
using GuildMissionVector = std::vector<NativeGuildMission *>;
using GuildMissionOwners = std::vector<std::unique_ptr<NativeGuildMission>>;

class MissionDelivery final {
  NativeCallback callback_;
  MissionSetter setter_;
  bool consumed_ = false;
  static void append(const std::vector<MissionRow> &rows, bool daily, MissionSetter setter,
                     std::vector<std::unique_ptr<NativeMission>> &ownership, MissionVector &pointers) {
    if (rows.size() > 512) throw std::invalid_argument("Mission count exceeds native limit");
    for (const auto &row : rows) {
      if (!row.id || row.status < 0 || row.status > 2 || row.progress < 0 ||
          row.current_value < 0 || row.target_value < 1 || row.expires < -1)
        throw std::invalid_argument("Invalid native mission record");
      for (const auto &previous : pointers)
        if (previous->id == row.id) throw std::invalid_argument("Duplicate native mission ID");
      auto record = std::make_unique<NativeMission>();
      record->daily = daily; // Original setter selects the matching master table.
      setter(record.get(), row.id);
      if (record->id != row.id) throw std::runtime_error("Original mission setter rejected ID");
      record->status = row.status; record->progress = row.progress;
      record->current_value = row.current_value; record->target_value = row.target_value; record->expires = row.expires;
      pointers.push_back(record.get()); ownership.push_back(std::move(record));
    }
  }
public:
  MissionDelivery(const void *container, const void *vtable, MissionSetter setter)
    : callback_(container, vtable), setter_(setter) {
    if (!setter_) throw std::invalid_argument("Missing original mission setter");
  }
  void deliver(const std::vector<MissionRow> &normal_rows, const std::vector<MissionRow> &daily_rows,
               GuildMissionOwners guild_rows = {}) {
    if (consumed_) throw std::runtime_error("Original mission callback already consumed");
    std::vector<std::unique_ptr<NativeMission>> ownership;
    MissionVector normal, daily, challenge;
    GuildMissionVector guild;
    append(normal_rows, false, setter_, ownership, normal);
    append(daily_rows, true, setter_, ownership, daily);
    guild.reserve(guild_rows.size());
    for (const auto &record : guild_rows) guild.push_back(record.get());
    consumed_ = true;
    // The original GameApi clears its old records and takes these pointers.
    // Temporary vector storage stays owned here and is released after the call.
    for (auto &record : ownership) record.release();
    for (auto &record : guild_rows) record.release();
    callback_.invoke<MissionVector *, MissionVector *, MissionVector *, GuildMissionVector *, bool>(
      &normal, &daily, &challenge, &guild, true);
  }
  void fail() {
    if (consumed_) return;
    consumed_ = true;
    MissionVector empty;
    GuildMissionVector guild;
    callback_.invoke<MissionVector *, MissionVector *, MissionVector *, GuildMissionVector *, bool>(
      &empty, &empty, &empty, &guild, false);
  }
};
}
