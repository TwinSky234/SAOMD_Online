"""R5 registered Scout: pure server-authoritative acquisition receipt validator.

No network, no saved-game writes, no native injection. Its ONLY inventory source
is the same registered account's complete /v1/owned-profile BEFORE and AFTER a
single idempotent Supabase /v1/gacha/draw response. The old DummyDriver 952
character capture/merge and legacy hardcoded account are NEVER inputs.
"""
from collections import Counter
import re

class ScoutAcquisitionError(ValueError):
    pass

STARTER = 11001
MAX_ID = 2_147_483_647
REQUIRED_SCOPE = "registered-owned-profile"

def check(condition, why):
    if not condition:
        raise ScoutAcquisitionError(why)

def integer(n, low, high):
    return type(n) is int and low <= n <= high

def owned(profile):
    check(type(profile) is dict and profile.get("version") == 1 and
          profile.get("build") == 555 and profile.get("scope") == REQUIRED_SCOPE and
          profile.get("complete") is True,
          "Complete registered original profile required; refuse offline roster")
    player = profile.get("player")
    check(type(player) is dict and type(player.get("id")) is str and
          re.fullmatch(r"[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}",
                       player["id"]) is not None and
          type(player.get("player_code")) is str and
          re.fullmatch(r"SAO-[0-9A-F]{20}",player["player_code"]) is not None and
          integer(player.get("diamonds"), 0, MAX_ID),
          "Incomplete registered player identity/wallet")
    check(integer(profile.get("formation_revision"), 1, 9_007_199_254_740_990),
          "Invalid formation revision")
    rows = profile.get("inventory")
    check(type(rows) is list and 1 <= len(rows) <= 4096,
          "Registered owned inventory is incomplete")
    result, ids = {}, set()
    for row in rows:
        check(type(row) is dict and integer(row.get("character_id"), 1, 0xffffffff)
              and integer(row.get("backend_owned_id"), 1, MAX_ID)
              and integer(row.get("copies"), 1, 2**53 - 1)
              and integer(row.get("level"), 1, 1000)
              and integer(row.get("rarity"), 1, 6)
              and type(row.get("name")) is str and bool(row["name"])
              and type(row.get("sprite_image")) is str,
              "Invalid owned character row")
        master, backend_id = row["character_id"], row["backend_owned_id"]
        check(master not in result and backend_id not in ids,
              "Duplicate master/backend identity")
        result[master] = row
        ids.add(backend_id)
    check(STARTER in result and result[STARTER]["rarity"] == 1,
          "Starter ownership must remain present (not necessarily in Party)")
    party = profile.get("party")
    check(type(party) is list and 1 <= len(party) <= 3,
          "Authenticated owned Party missing")
    slots, members = set(), set()
    for member in party:
        check(type(member) is dict and integer(member.get("slot"), 1, 3)
              and member["slot"] not in slots
              and integer(member.get("character_id"), 1, 0xffffffff)
              and member["character_id"] in result and
              member["character_id"] not in members
              and member.get("backend_owned_id") ==
              result[member["character_id"]]["backend_owned_id"],
              "Party must reference distinct authenticated owned characters")
        slots.add(member["slot"])
        members.add(member["character_id"])
    check(1 in slots, "Party leader missing")
    favourite = profile.get("favorite_character_id")
    check(favourite is None or (integer(favourite, 1, 0xffffffff)
          and favourite in result), "Unowned favourite")
    return result

def compact_local_ids(rows):
    """Canonical native local IDs: starter=1, other owners by acquisition ID."""
    check(type(rows) is dict and STARTER in rows and 1 <= len(rows) <= 4096,
          "Cannot derive compact native identity from incomplete ownership")
    ordered = sorted(
        (row["backend_owned_id"], master)
        for master, row in rows.items() if master != STARTER
    )
    result = {STARTER: 1}
    for index, (_, master) in enumerate(ordered, start=2):
        result[master] = index
    check(len(result) == len(rows) and
          set(result) == set(rows) and
          set(result.values()) == set(range(1, len(rows) + 1)),
          "Compact native identity derivation failed")
    return result

def prepare_registered_acquisition(before, after, draw, *,
                                   banner_id, count, request_key):
    """Reconcile a CHARGED response with two same-account authenticated snapshots.

    Returns native result records, and a precise N-owner delta. This output is
    not an approval to mutate original Android objects until the native bridge
    independently verifies the freshly authenticated profile.
    """
    a, b = owned(before), owned(after)
    compact_before, compact_after = compact_local_ids(a), compact_local_ids(b)
    p, q = before["player"], after["player"]
    check(p["id"] == q["id"] and p["player_code"] == q["player_code"],
          "Draw crossed registered accounts")
    check(type(request_key) is str and 8 <= len(request_key) <= 100 and
          type(banner_id) is str and bool(banner_id) and count in (1, 11),
          "Invalid idempotent single/eleven intent")
    check(type(draw) is dict and draw.get("banner_id") == banner_id
          and type(draw.get("draw_id")) is str and bool(draw["draw_id"])
          and integer(draw.get("cost"), 0, MAX_ID)
          and integer(draw.get("balance"), 0, MAX_ID)
          and p["diamonds"] >= draw["cost"]
          and q["diamonds"] == draw["balance"] == p["diamonds"] - draw["cost"],
          "Server wallet and draw receipt mismatch")
    check(before["formation_revision"] == after["formation_revision"]
          and before["party"] == after["party"]
          and before["favorite_character_id"] == after["favorite_character_id"],
          "Concurrent Party/Favourite edit; reconcile before delivery")
    check(p.get("rank") == q.get("rank")
          and p.get("rank_exp") == q.get("rank_exp"),
          "Concurrent unrelated player-state update")
    results = draw.get("results")
    check(type(results) is list and len(results) == count,
          "Incomplete Scout draw receipt")
    acquired = Counter()
    native = []
    seen = {master: row["copies"] for master, row in a.items()}
    for result in results:
        check(type(result) is dict and integer(result.get("character_id"), 1, 0xffffffff)
              and type(result.get("is_new")) is bool and
              integer(result.get("copies"), 1, 2**53 - 1) and
              integer(result.get("rarity"), 1, 6),
              "Invalid Scout slot")
        master = result["character_id"]
        check(master in b, "Draw master missing from complete post-draw ownership")
        post = b[master]
        previous_copies = seen.get(master, 0)
        check(result["copies"] == previous_copies + 1
              and result["is_new"] is (previous_copies == 0)
              and result["rarity"] == post["rarity"],
              "Draw newness/copies/rarity conflicts with inventory")
        seen[master] = previous_copies + 1
        acquired[master] += 1
        item_id = result.get("replace_item_id", 0)
        item_amount = result.get("replace_item_amount", 0)
        check(integer(item_id, 0, MAX_ID) and integer(item_amount, 0, MAX_ID)
              and (result["is_new"] is False or (item_id == 0 and item_amount == 0))
              and (item_id == 0) is (item_amount == 0),
              "Duplicate replacement-item fields invalid")
        local_id = compact_after[master]
        native.append({
            "master_data_id": master, "user_data_id": local_id,
            "id": local_id, "master_character_id": master,
            "level": post["level"], "character_replace_item_id": item_id,
            "item_type": 1, "amount": 1, "total": result["copies"],
            "animation_rarity": result["rarity"],
            "replace_item_amount": item_amount,
            "is_new": result["is_new"], "is_evolution": False
        })
    check(set(b) == set(a) | set(acquired),
          "Post-Scout inventory contains missing or unrelated character changes")
    for master, row in b.items():
        old = a.get(master)
        expected_copies = (old["copies"] if old else 0) + acquired[master]
        check(row["copies"] == expected_copies,
              "Post-Scout owned copy count mismatches receipt")
        if old:
            check(row["backend_owned_id"] == old["backend_owned_id"]
                  and row["level"] == old["level"]
                  and row["rarity"] == old["rarity"],
                  "Existing owned identity or level changed during Scout")
        else:
            check(acquired[master] >= 1, "Unexpected newly owned character")
    for master in a:
        check(compact_after.get(master) == compact_before[master],
              "Existing compact native identity changed during Scout")
    newly_owned = sorted(set(b) - set(a))
    return {
        "version": 1, "build": 555,
        "scope": "registered-scout-acquisition-reconciled",
        "drawId": draw["draw_id"], "bannerId": banner_id, "requestKey": request_key,
        "beforeOwnedCount": len(a), "afterOwnedCount": len(b),
        "newMasterIds": newly_owned,
        "nativeResponse": {"data": {"items": native, "remain_resource": draw["balance"]}},
        "nativeOwnedPlan": [
            {"masterId": master,
             "localId": compact_after[master],
             "backendOwnedId": row["backend_owned_id"],
             "backendLevel": row["level"], "copies": row["copies"]}
            for master, row in sorted(b.items(), key=lambda t:t[1]["backend_owned_id"])
        ],
        "originalKiritoNativeLevelPolicy": "retain-existing-k1-level70-baseline",
        "nativeRosterActuallyHydrated": False,
        "nativeDrawDeliveryAcknowledged": False,
        "offlineDummyDriverMergeUsed": False
    }
