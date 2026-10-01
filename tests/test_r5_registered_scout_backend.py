import copy
import json
import hashlib
import tempfile
import unittest
from pathlib import Path

from tools.r5_registered_scout_contract import ScoutAcquisitionError
from tools.r5_registered_scout_backend import RegisteredScoutBackend
from tools.scout_draw_journal import DrawJournal

CODE="SAO-" + "B2"*10
PLAYER="00000000-0000-4000-8000-000000000222"
TOKEN="this-is-a-test-only-private-backend-token-12345"
BANNER="personal-client555"
ROOT=Path(__file__).resolve().parents[1]
ROSTER=json.loads((ROOT/"client/client555_roster.json").read_text())
ACQUIRED=next(x for x in ROSTER["pool"] if x!=11001)

def starter():
    return dict(character_id=11001,backend_owned_id=5,name="Kirito",
                rarity=1,sprite_image="1_kirito_11001",copies=1,level=1)

def registered():
    return dict(version=1,build=555,scope="registered-owned-profile",complete=True,
                formation_revision=1,
                player=dict(id=PLAYER,player_code=CODE,display_name="Scout test",
                            diamonds=1000,rank=1,rank_exp=0),
                party=[dict(slot=1,character_id=11001,backend_owned_id=5)],
                favorite_character_id=11001,inventory=[starter()])

class FakeServer:
    def __init__(self):
        self.state=registered()
        self.requests=[]
        self.charges={}
        self.post_count=0
        self.fail_after_charge_once=False
        self.invalid_pool=False
        self.price=25
        self.draws_enabled=True  # deliberately enabled mock only, live migration defaults FALSE
        self.display_name="Default Character Scout"
        self.current_pool=list(ROSTER["pool"])

    def catalog_digest(self):
        # The real Edge computes SHA-256 over the canonical catalogue.
        # In this fake, only the monotonic CHANGE property is necessary.
        payload=(self.display_name+"|"+str(self.price)+"|"+
                 str(self.draws_enabled)+"|"+
                 ",".join(str(x) for x in self.current_pool))
        return hashlib.sha256(payload.encode()).hexdigest()

    def __call__(self,path,payload=None):
        self.requests.append((path,copy.deepcopy(payload)))
        if path=="/v1/owned-profile":
            if self.fail_after_charge_once and self.post_count:
                self.fail_after_charge_once=False
                raise TimeoutError("temporary post-draw read failure")
            return copy.deepcopy(self.state)
        if path=="/v1/scout/catalog":
            ids=list(self.current_pool)
            if self.invalid_pool:
                ids[0]=123456789
            pool=[dict(characterId=n,weight=1,rarity=4) for n in ids]
            price=self.price
            return dict(version=1,build=555,
                scope="registered-live-scout-catalog",
                refresh="on-every-scout-open",cachePolicy="no-store",
                defaultBannerId=BANNER,defaultClientId=555001,
                catalogDigest=self.catalog_digest(),drawsEnabled=self.draws_enabled,
                banners=[dict(clientId=555001,backendBannerId=BANNER,displayOrder=0,
                   isDefault=True,mode="normal",name=self.display_name,
                   drawsEnabled=self.draws_enabled,
                   description="Permanent personal character Scout",
                   art={"kind":"bundled-default","key":"dream_stage_default.jpg"},
                   prices=[dict(count=1,cost=price),dict(count=11,cost=11*price)],
                   poolCount=len(pool),totalWeight=len(pool))],
                pool=pool)
        if path=="/v1/gacha/draw":
            assert payload is not None
            k=payload["request_key"]
            if k in self.charges:
                return copy.deepcopy(self.charges[k])
            if payload.get("expected_catalog_digest")!=self.catalog_digest():
                raise ScoutAcquisitionError("Scout catalogue changed; reopen before draw")
            if not self.draws_enabled:
                raise ScoutAcquisitionError("Registered in-game draws not enabled")
            self.post_count+=1
            count=payload["count"]
            assert count in (1,11)
            assert payload["banner_id"]==BANNER
            cost=count*self.price
            self.state["player"]["diamonds"]-=cost
            chosen=next((x for x in self.state["inventory"]
                         if x["character_id"]==ACQUIRED),None)
            before_copies=chosen["copies"] if chosen else 0
            if chosen is None:
                chosen=dict(character_id=ACQUIRED,backend_owned_id=9,
                            name="Acquired",rarity=4,sprite_image="original-sprite",
                            copies=0,level=70)
                self.state["inventory"].append(chosen)
            results=[]
            for i in range(count):
                chosen["copies"]+=1
                results.append(dict(character_id=ACQUIRED,name="Acquired",
                    copies=chosen["copies"],rarity=4,
                    is_new=(before_copies==0 and i==0),
                    replace_item_id=2003 if chosen["copies"]>1 else 0,
                    replace_item_amount=50 if chosen["copies"]>1 else 0))
            outcome=dict(draw_id="test-"+str(self.post_count),
                         banner_id=BANNER,cost=cost,
                         balance=self.state["player"]["diamonds"],results=results,
                         expected_catalog_digest=payload["expected_catalog_digest"])
            self.charges[k]=copy.deepcopy(outcome)
            return outcome
        raise AssertionError("unexpected server request: "+path)

class RegisteredScoutHostTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.db=Path(self.tmp.name)/"scout-registered.sqlite"
        self.server=FakeServer()
        self.host=RegisteredScoutBackend(TOKEN,self.db,"127.0.0.1:5595",
                                        request=self.server)
    def tearDown(self):
        self.host.close()
        self.tmp.cleanup()

    def test_preview_never_merges_offline_952_or_submits_charged_draw(self):
        preview=self.host.preview()
        self.assertEqual(preview["registeredOwnedCount"],1)
        self.assertEqual(preview["availableMasterCount"],len(ROSTER["pool"]))
        self.assertEqual(preview["bannerEntries"][0]["clientId"],555001)
        self.assertEqual(preview["bannerEntries"][0]["name"],"Default Character Scout")
        self.assertRegex(preview["catalogDigest"],r"^[0-9a-f]{64}$")
        self.assertEqual(preview["singleCost"],25)
        self.assertTrue(preview["drawsEnabled"])
        self.assertEqual(preview["elevenCost"],275)
        self.assertFalse(preview["offlineRosterMerged"])
        self.assertFalse(preview["drawSubmitted"])
        self.assertEqual(self.server.post_count,0)
        self.assertFalse(any("merge-local" in x for x,_ in self.server.requests))
        with self.assertRaisesRegex(ScoutAcquisitionError,"confirmation"):
            self.host.prepare_draw(1)
        self.assertEqual(self.server.post_count,0)

    def test_one_confirmed_draw_new_owner_and_durable_pending_no_double_charge(self):
        self.host.preview()
        result=self.host.prepare_draw(1,confirm=True)
        self.assertEqual(self.server.post_count,1)
        self.assertEqual(result["newMasterIds"],[ACQUIRED])
        self.assertEqual(result["afterOwnedCount"],2)
        self.assertEqual(result["nativeResponse"]["data"]["items"][0]["user_data_id"],2)
        self.assertEqual(result["nativeOwnedPlan"][0]["localId"],1)
        self.assertFalse(result["nativeRosterActuallyHydrated"])
        row=self.host.journal.read(result["requestKey"],PLAYER,"127.0.0.1:5595")
        self.assertIsNotNone(row["response"])
        self.assertIsNotNone(row["prepared"])
        self.assertFalse(row["acknowledged"])
        retried=self.host.prepare_draw(1,confirm=True)
        self.assertTrue(retried["replayed"])
        self.assertEqual(self.server.post_count,1)
        self.assertEqual(retried["drawId"],result["drawId"])
        with self.assertRaisesRegex(ScoutAcquisitionError,"Native original"):
            self.host.acknowledge_native_readback(result["requestKey"],{})
        self.assertFalse(self.host.journal.read(result["requestKey"],PLAYER,"127.0.0.1:5595")["acknowledged"])

    def test_saved_before_profile_reused_after_host_restart(self):
        self.host.preview()
        result=self.host.prepare_draw(1,confirm=True)
        self.host.close()
        self.host=RegisteredScoutBackend(TOKEN,self.db,"127.0.0.1:5595",
                                        request=self.server)
        preview=self.host.preview()
        self.assertEqual(preview["registeredOwnedCount"],2)
        retried=self.host.prepare_draw(1,confirm=True)
        self.assertTrue(retried["replayed"])
        self.assertEqual(retried["drawId"],result["drawId"])
        self.assertEqual(self.server.post_count,1)

    def test_failure_after_server_commit_recovers_existing_receipt_not_extra_charge(self):
        self.host.preview()
        self.server.fail_after_charge_once=True
        with self.assertRaises(TimeoutError):
            self.host.prepare_draw(1,confirm=True)
        self.assertEqual(self.server.post_count,1)
        row=self.host.journal.db.execute("select response,prepared,acknowledged from intents").fetchone()
        self.assertIsNotNone(row[0])
        self.assertIsNone(row[1])
        self.assertEqual(row[2],0)
        recovered=self.host.prepare_draw(1,confirm=True)
        self.assertTrue(recovered["replayed"])
        self.assertEqual(self.server.post_count,1)
        self.assertEqual(recovered["newMasterIds"],[ACQUIRED])

    def test_ack_is_reserved_for_original_native_owned_readback_not_scout_animation(self):
        self.host.preview()
        result=self.host.prepare_draw(1,confirm=True)
        receipt=dict(requestKey=result["requestKey"],nativeOwnedCount=2,
                     authenticatedOwnedCount=2,newMasterIds=[ACQUIRED],
                     sameRegisteredAccount=True,allNativeIdentitiesVerified=True)
        response=self.host.acknowledge_native_readback(result["requestKey"],receipt)
        self.assertTrue(response["acknowledged"])
        self.assertTrue(self.host.journal.read(result["requestKey"],PLAYER,"127.0.0.1:5595")["acknowledged"])
        # After a proven native receipt a NEW player confirmation may charge
        # for a new draw; acquired duplicate keeps backend owned ID9.
        self.host.preview()
        again=self.host.prepare_draw(1,confirm=True)
        self.assertEqual(self.server.post_count,2)
        self.assertEqual(again["newMasterIds"],[])
        self.assertEqual(again["nativeResponse"]["data"]["items"][0]["user_data_id"],2)

    def test_eleven_draw_creates_one_owner_and_ten_backend_copy_increments(self):
        self.host.preview()
        result=self.host.prepare_draw(11,confirm=True)
        self.assertEqual(self.server.post_count,1)
        self.assertEqual(len(result["nativeResponse"]["data"]["items"]),11)
        self.assertEqual(result["newMasterIds"],[ACQUIRED])
        self.assertEqual(result["afterOwnedCount"],2)
        self.assertEqual(result["nativeResponse"]["data"]["items"][-1]["total"],11)
        self.assertEqual(self.server.state["player"]["diamonds"],725)

    def test_reject_wrong_pool_before_charge(self):
        self.server.invalid_pool=True
        with self.assertRaisesRegex(ScoutAcquisitionError,"unsupported game-native master"):
            self.host.preview()
        self.assertEqual(self.server.post_count,0)

    def test_default_banner_visible_before_admin_enables_real_in_game_draws(self):
        self.server.draws_enabled=False
        before=self.host.preview()
        self.assertEqual(before["bannerEntries"][0]["clientId"],555001)
        self.assertFalse(before["drawsEnabled"])
        with self.assertRaisesRegex(ScoutAcquisitionError,"rollout disabled"):
            self.host.prepare_draw(1,confirm=True)
        self.assertEqual(self.server.post_count,0)
        self.assertIsNone(self.host.journal.pending(PLAYER,"127.0.0.1:5595"))
        self.server.draws_enabled=True
        # THIS takes effect merely by opening Scout again, NOT a new APK.
        after=self.host.preview()
        self.assertTrue(after["drawsEnabled"])
        self.assertEqual(self.server.post_count,0)
        result=self.host.prepare_draw(1,confirm=True)
        self.assertEqual(result["afterOwnedCount"],2)
        self.assertEqual(self.server.post_count,1)

    def test_pending_same_key_survives_server_draws_disabled_after_committed_response(self):
        self.host.preview()
        delivered=self.host.prepare_draw(1,confirm=True)
        self.assertEqual(self.server.post_count,1)
        self.server.draws_enabled=False
        readonly=self.host.preview()
        self.assertFalse(readonly["drawsEnabled"])
        recovered=self.host.prepare_draw(1,confirm=True)
        self.assertTrue(recovered["replayed"])
        self.assertEqual(recovered["requestKey"],delivered["requestKey"])
        self.assertEqual(self.server.post_count,1)

    def test_server_banner_updates_on_next_in_game_preview_without_updating_apk(self):
        a=self.host.preview()
        self.assertEqual(a["bannerEntries"][0]["name"],"Default Character Scout")
        self.server.display_name="Updated Server Scout"
        self.server.price=20
        # Live pool edits are allowed only for ORIGINAL catalogue master IDs.
        self.server.current_pool=self.server.current_pool[:30]
        b=self.host.preview()
        self.assertNotEqual(a["catalogDigest"],b["catalogDigest"])
        self.assertEqual(b["bannerEntries"][0]["name"],"Updated Server Scout")
        self.assertEqual((b["singleCost"],b["elevenCost"]),(20,220))
        self.assertEqual(b["availableMasterCount"],30)
        self.assertEqual(self.server.post_count,0)
        result=self.host.prepare_draw(1,confirm=True)
        self.assertEqual(result["cost"],20)
        self.assertEqual(self.server.state["player"]["diamonds"],980)
        draw_calls=[body for path,body in self.server.requests
                    if path=="/v1/gacha/draw"]
        self.assertEqual(draw_calls[0]["expected_catalog_digest"],b["catalogDigest"])

    def test_server_catalog_update_after_confirmation_fails_before_charge(self):
        a=self.host.preview()
        self.server.display_name="Changed after menu opened"
        with self.assertRaisesRegex(ScoutAcquisitionError,"catalogue changed"):
            self.host.prepare_draw(1,confirm=True)
        self.assertEqual(self.server.post_count,0)
        self.assertEqual(self.server.state["player"]["diamonds"],1000)
        self.assertEqual(self.host.journal.db.execute(
            "select count(*) from intents where acknowledged=0").fetchone()[0],1)
        # Unknown outcomes must NOT clear durable key and silently retry-charge.
        b=self.host.preview()
        self.assertNotEqual(a["catalogDigest"],b["catalogDigest"])
        with self.assertRaisesRegex(ScoutAcquisitionError,"catalogue changed"):
            self.host.prepare_draw(1,confirm=True)
        self.assertEqual(self.server.post_count,0)

    def test_button_protocol_rejects_legacy_capture_and_unverified_ack(self):
        with self.assertRaisesRegex(ScoutAcquisitionError,"offline roster"):
            self.host.handle(dict(action="init",capture=dict(count=952)))
        self.assertEqual(self.server.post_count,0)
        preview=self.host.handle(dict(action="init"))
        self.assertEqual(preview["registeredOwnedCount"],1)
        with self.assertRaisesRegex(ScoutAcquisitionError,"scoped original"):
            self.host.handle(dict(action="draw",count=1,bannerId=BANNER))
        with self.assertRaisesRegex(ScoutAcquisitionError,"acknowledgement is separate"):
            self.host.handle(dict(action="ack-native",requestKey="faked"))
        self.assertEqual(self.server.post_count,0)
        result=self.host.handle(dict(action="draw",count=1,bannerId=BANNER,
                                     catalogDigest=preview["catalogDigest"],
                                     source="original-native-character-scout-confirmed"))
        self.assertEqual(result["afterOwnedCount"],2)
        self.assertEqual(self.server.post_count,1)

if __name__=="__main__":
    unittest.main()
