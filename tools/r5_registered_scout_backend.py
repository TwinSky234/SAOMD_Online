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
            banners=self.request("/v1/banners")
            check(type(banners) is list,"Invalid available banner collection")
            banner=next((x for x in banners if type(x) is dict and
                         x.get("id")==self.banner_id and x.get("active") is True),None)
            check(banner is not None and banner.get("cost")==25,
                  "Personal Scout quoted cost changed; refuse to charge")
            rates=self.request("/v1/banners/"+self.banner_id+"/rates")
            check(type(rates) is dict and rates.get("banner_id")==self.banner_id and
                  type(rates.get("items")) is list and len(rates["items"])>0,
                  "Personal Scout rates unavailable")
            masters=set()
            for entry in rates["items"]:
                check(type(entry) is dict and
                      integer(entry.get("character_id"),1,0xffffffff) and
                      integer(entry.get("weight"),1,2_147_483_647) and
                      entry["character_id"] not in masters,
                      "Invalid/duplicated pool member")
                masters.add(entry["character_id"])
            # The recoverable ORIGINAL game catalogue must contain the entire
            # draw pool. Requiring an unowned master in the player's inventory
            # would recreate the historical "merge 952 offline" bug.
            check(masters==self.personal_pool and masters<=self.original_masters,
                  "Scout pool differs from pinned original game catalogue")
            self.before=copy.deepcopy(current)
            self.player_id=current["player"]["id"]
            return {"scope":"registered-scout-readonly-preview",
                    "bannerId":self.banner_id,"singleCost":banner["cost"],
                    "elevenCost":11*banner["cost"],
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
            old_before=self.before
            owned(old_before)
            intent={"version":1,"scope":"r5-registered-scout-intent",
                    "before":old_before,"banner_cost":25,"count":count}
            key=self.journal.begin(self.player_id,self.device,self.banner_id,count,intent)
            saved=self.journal.read(key,self.player_id,self.device)
            stored=saved["request"]
            check(type(stored) is dict and stored.get("scope")=="r5-registered-scout-intent"
                  and stored.get("count")==count and
                  stored.get("banner_cost")==25,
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
                    "banner_id":self.banner_id,"count":count,"request_key":key})
                self.journal.record(key,self.player_id,self.device,"response",receipt)
            check(type(receipt) is dict and
                  type(receipt.get("results")) is list and
                  all(type(row) is dict and
                      row.get("character_id") in self.personal_pool
                      for row in receipt["results"]),
                  "Unverified server result outside the original personal Scout pool")
            after=self.request("/v1/owned-profile")
            result=prepare_registered_acquisition(
                before,after,receipt,banner_id=self.banner_id,
                count=count,request_key=key)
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
            check(set(event)<=set(("action","event","id","bannerId","count","source")) and
                  event.get("source")=="original-native-character-scout-confirmed" and
                  event.get("bannerId")==self.banner_id,
                  "Draw requires scoped original character-Scout confirmation")
            return self.prepare_draw(event.get("count"),confirm=True)
        raise ScoutAcquisitionError("Only preview/draw permitted; native acknowledgement is separate")

    def close(self):
        self.journal.close()
