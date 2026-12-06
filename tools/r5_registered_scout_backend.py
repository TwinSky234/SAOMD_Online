"""R5 Scout-first host contract: draw -> Supabase -> registered N-owned receipt.

THIS IS NOT YET AN INSTALLED ANDROID BRIDGE. A single explicit confirmed Scout
action may call prepare_draw(confirm=True). preview() only performs GETs.
The durable SQLite journal is stored BEFORE POST, and a saved result is not
acknowledged until independently verified native dynamic-roster readback.

Unlike legacy LiveScoutBackend this NEVER captures, imports or merges the 952
DummyDriver objects; account derives from the authenticated REGISTERED profile,
not a hardcoded historical UUID.
"""
import copy
import json
import re
import threading
from pathlib import Path
from urllib.request import Request, build_opener
from tools.check_scout_backend import BASE, NoRedirect
from tools.scout_draw_journal import DrawJournal
from tools.r5_registered_scout_contract import (
    ScoutAcquisitionError, check, integer, owned, prepare_registered_acquisition
)

PERSONAL_BANNER = "personal-client555"

class RegisteredScoutBackend:
    def __init__(self, token, journal_path, device, request=None,
                 banner_id=PERSONAL_BANNER):
        if not isinstance(token,str) or not 32<=len(token)<=256 or (
            any(ord(c)<33 or ord(c)>126 for c in token)
        ):
            raise ValueError("Invalid private player token")
        if not isinstance(device,str) or not device:
            raise ValueError("Device identity required")
        if banner_id != PERSONAL_BANNER:
            raise ValueError("Only the reviewed personal-client555 banner is piloted")
        self.token=token               # NEVER send this to the Frida script or SQLite.
        self.device=device
        self.banner_id=banner_id
        self.journal=DrawJournal(journal_path)
        self.lock=threading.Lock()
        self.opener=build_opener(NoRedirect())
        self.request=request or self.http
        self.before=None
        self.player_id=None
        self.catalog_digest=None
        self.catalog_prices=None
        self.active_pool=None
        self.draws_enabled=False
        roster=json.loads((Path(__file__).resolve().parents[1]/
                          "client/client555_roster.json").read_text(encoding="utf-8"))
        check(roster.get("build")==555 and
              isinstance(roster.get("masters"),list) and
              isinstance(roster.get("pool"),list), "Invalid pinned original master roster")
        self.original_masters=frozenset(roster["masters"])
        self.personal_pool=frozenset(roster["pool"])

    def http(self, path, payload=None):
        body=None if payload is None else json.dumps(payload,separators=(",",":")).encode()
        headers={"Authorization":"Bearer "+self.token,
                 "Content-Type":"application/json"}
        req=Request(BASE+path, data=body, headers=headers,
                    method="GET" if body is None else "POST")
        with self.opener.open(req,timeout=20) as result:
            data=result.read(4*1024*1024+1)
        check(len(data)<=4*1024*1024,"Oversized backend response")
        return json.loads(data)

    def preview(self):
        """Read-only. A fresh registered one-Kirito account is VALID here."""
        with self.lock:
            current=self.request("/v1/owned-profile")
            current_rows=owned(current)
            # One authenticated in-game GET on EVERY Scout open. The server
            # reads the active default's current name/price/pool directly from
            # Supabase; routine content updates need no new Android APK.
            catalog=self.request("/v1/scout/catalog")
            check(type(catalog) is dict and catalog.get("version")==1 and
                  catalog.get("build")==555 and
                  catalog.get("scope")=="registered-live-scout-catalog" and
                  catalog.get("refresh")=="on-every-scout-open" and
                  catalog.get("defaultBannerId")==self.banner_id and
                  catalog.get("defaultClientId")==555001 and
                  type(catalog.get("drawsEnabled")) is bool and
                  type(catalog.get("catalogDigest")) is str and
                  re.fullmatch(r"[0-9a-f]{64}",catalog["catalogDigest"]) is not None,
                  "Invalid authenticated default Scout catalogue")
            banners=catalog.get("banners")
            check(type(banners) is list and len(banners)==1,
                  "Only the reviewed default banner is enabled in first milestone")
            display=banners[0]
            check(type(display) is dict and
                  display.get("backendBannerId")==self.banner_id and
                  display.get("clientId")==555001 and
                  display.get("isDefault") is True and
                  display.get("displayOrder")==0 and
                  display.get("drawsEnabled") is catalog["drawsEnabled"] and
                  display.get("mode")=="normal" and
                  type(display.get("name")) is str and
                  0<len(display["name"])<=96 and
                  type(display.get("description")) is str and
                  len(display["description"])<=255 and
                  display.get("art")=={"kind":"bundled-default","key":"dream_stage_default.jpg"},
                  "Default Scout ordering/art identity unavailable")
            prices=display.get("prices")
            check(type(prices) is list and len(prices)==2 and
                  [v.get("count") for v in prices if type(v) is dict]==[1,11] and
                  all(integer(v.get("cost"),1,2_147_483_647) for v in prices) and
                  prices[1]["cost"]==11*prices[0]["cost"],
                  "Invalid server-quoted default Scout prices")
            pool=catalog.get("pool")
            check(type(pool) is list and 1<=len(pool)<=4096 and
                  display.get("poolCount")==len(pool),
                  "Missing server-configured original pool")
            masters=set()
            total_weight=0
            for entry in pool:
                check(type(entry) is dict and
                      integer(entry.get("characterId"),1,0xffffffff) and
                      integer(entry.get("weight"),1,2_147_483_647) and
                      integer(entry.get("rarity"),1,6) and
                      entry["characterId"] not in masters,
                      "Invalid/duplicated live original master")
                masters.add(entry["characterId"])
                total_weight+=entry["weight"]
            check(masters<=self.original_masters and
                  integer(total_weight,1,2_147_483_647) and
                  display.get("totalWeight")==total_weight,
                  "Scout contains unsupported game-native master/weights")
            self.catalog_digest=catalog["catalogDigest"]
            self.catalog_prices={v["count"]:v["cost"] for v in prices}
            self.active_pool=frozenset(masters)
            self.draws_enabled=catalog["drawsEnabled"]
            self.before=copy.deepcopy(current)
            self.player_id=current["player"]["id"]
            return {"scope":"registered-scout-readonly-preview",
                    "bannerId":self.banner_id,
                    "singleCost":self.catalog_prices[1],
                    "elevenCost":self.catalog_prices[11],
                    "catalogDigest":self.catalog_digest,
                    "drawsEnabled":self.draws_enabled,
                    # Expose only validated presentation metadata to the native
                    # client; the owner inventory never carries offline 952.
                    "bannerEntries":[copy.deepcopy(display)],
                    "registeredOwnedCount":len(current_rows),
                    "balance":current["player"]["diamonds"],
                    "availableMasterCount":len(masters),
                    "offlineRosterMerged":False,"drawSubmitted":False}

    def prepare_draw(self,count,*,confirm=False):
        """Explicit paid action only; preserve same request key on all retries."""
        if confirm is not True:
            raise ScoutAcquisitionError("Explicit player Scout confirmation required")
        if count not in (1,11) or type(count) is not int:
            raise ScoutAcquisitionError("Only a confirmed single or eleven Scout is enabled")
        with self.lock:
            check(self.before is not None and self.player_id is not None,
                  "Read-only registered Scout preview required first")
            # If the server paused NEW charged draws while an existing
            # transaction was uncertain, recover only its original key;
            # a never-confirmed menu must never create any draw intent.
            if not self.draws_enabled and self.journal.pending(self.player_id,self.device) is None:
                raise ScoutAcquisitionError(
                    "Default in-game Scout remains read-only; server rollout disabled")
            old_before=self.before
            owned(old_before)
            check(type(self.catalog_prices) is dict and
                  type(self.catalog_digest) is str and
                  type(self.active_pool) is frozenset,
                  "Authenticated live Scout catalogue must precede a draw")
            intent={"version":1,"scope":"r5-registered-scout-intent",
                    "before":old_before,"banner_cost":self.catalog_prices[1],
                    "catalog_digest":self.catalog_digest,
                    "pool_masters":sorted(self.active_pool),"count":count}
            key=self.journal.begin(self.player_id,self.device,self.banner_id,count,intent)
            saved=self.journal.read(key,self.player_id,self.device)
            stored=saved["request"]
            check(type(stored) is dict and stored.get("scope")=="r5-registered-scout-intent"
                  and stored.get("count")==count and
                  integer(stored.get("banner_cost"),1,195225786) and
                  type(stored.get("catalog_digest")) is str and
                  re.fullmatch(r"[0-9a-f]{64}",stored["catalog_digest"]) is not None and
                  type(stored.get("pool_masters")) is list and
                  1<=len(stored["pool_masters"])<=4096 and
                  all(integer(x,1,0xffffffff) for x in stored["pool_masters"]) and
                  len(stored["pool_masters"])==len(set(stored["pool_masters"])) and
                  set(stored["pool_masters"])<=self.original_masters,
                  "Pending journal is incompatible with registered Scout")
            before=stored["before"]
            owned(before)
            check(before["player"]["id"]==self.player_id,
                  "Pending Scout belongs to another registered player")

            if saved["prepared"] is not None:
                current=self.request("/v1/owned-profile")
                now=owned(current)
                result=saved["prepared"]
                check(current["player"]["id"]==self.player_id and
                      current["player"]["diamonds"]==
                      result["nativeResponse"]["data"]["remain_resource"] and
                      len(now)==result["afterOwnedCount"] and
                      set(result["newMasterIds"])<=set(now),
                      "Pending result requires account/wallet/native reconciliation")
                return dict(result,replayed=True)

            receipt=saved["response"]
            if receipt is None:
                # Backend transaction owns wallet, rows, draws and result in one
                # SQL commit; request_key idempotency makes timeout retry safe.
                receipt=self.request("/v1/gacha/draw",{
                    "banner_id":self.banner_id,"count":count,"request_key":key,
                    # If an administrator updates default pool/price while the
                    # Scout screen is open, the Edge transaction fails BEFORE
                    # wallet/inventory mutation. Recovery uses this exact quote.
                    "expected_catalog_digest":stored["catalog_digest"]})
                self.journal.record(key,self.player_id,self.device,"response",receipt)
            check(type(receipt) is dict and
                  receipt.get("expected_catalog_digest")==stored["catalog_digest"] and
                  type(receipt.get("results")) is list and
                  receipt.get("cost")==stored["banner_cost"]*count and
                  all(type(row) is dict and
                      row.get("character_id") in stored["pool_masters"]
                      for row in receipt["results"]),
                  "Server response disagrees with the confirmed durable Scout quote")
            after=self.request("/v1/owned-profile")
            result=prepare_registered_acquisition(
                before,after,receipt,banner_id=self.banner_id,
                count=count,request_key=key)
            result["cost"]=receipt["cost"]
            result["catalogDigest"]=stored["catalog_digest"]
            self.journal.record(key,self.player_id,self.device,"prepared",result)
            return dict(result,replayed=saved["response"] is not None)

    def acknowledge_native_readback(self,request_key,receipt):
        """Call ONLY from a later native verifier, not from result animation."""
        with self.lock:
            saved=self.journal.read(request_key,self.player_id,self.device)
            p=saved["prepared"]
            check(p is not None and type(receipt) is dict,
                  "Missing durable prepared acquisition/native receipt")
            check(receipt.get("requestKey")==request_key and
                  receipt.get("nativeOwnedCount")==p["afterOwnedCount"] and
                  receipt.get("authenticatedOwnedCount")==p["afterOwnedCount"] and
                  receipt.get("newMasterIds")==p["newMasterIds"] and
                  receipt.get("sameRegisteredAccount") is True and
                  receipt.get("allNativeIdentitiesVerified") is True,
                  "Native original roster reconciliation not proven")
            self.journal.acknowledge(request_key,self.player_id,self.device)
            return {"acknowledged":True,"drawId":p["drawId"],
                    "nativeOwnedCount":p["afterOwnedCount"]}

    def handle(self, event):
        """Protocol boundary for a FUTURE pinned character-Scout native button.

        Reject the old legacy packet containing a 952-character 'capture'.
        A result-screen animation is NOT evidence for 'ack-native'; that action
        is purposely not accepted over this untrusted generic script channel.
        """
        check(type(event) is dict and "capture" not in event and
              "characters" not in event, "Legacy offline roster packets forbidden")
        action=event.get("action")
        if action=="init":
            check(set(event)<=set(("action","event","id")),"Invalid Scout preview packet")
            return self.preview()
        if action=="draw":
            check(set(event)<=set(("action","event","id","bannerId","count","source","catalogDigest")) and
                  event.get("source")=="original-native-character-scout-confirmed" and
                  event.get("bannerId")==self.banner_id and
                  type(event.get("catalogDigest")) is str and
                  event["catalogDigest"]==self.catalog_digest,
                  "Draw requires scoped original character-Scout confirmation and fresh quote")
            return self.prepare_draw(event.get("count"),confirm=True)
        raise ScoutAcquisitionError("Only preview/draw permitted; native acknowledgement is separate")

    def close(self):
        self.journal.close()
