import copy
import unittest

from tools.r5_registered_scout_contract import (
    STARTER, ScoutAcquisitionError, owned, prepare_registered_acquisition as reconcile
)

CODE = "SAO-" + "A1" * 10
PLAYER = "00000000-0000-4000-8000-000000000111"

def row(master, backend_id, copies=1, level=1, rarity=4):
    return dict(character_id=master, backend_owned_id=backend_id,
        name="Character " + str(master), rarity=rarity, sprite_image="x",
        level=level, copies=copies)

def profile(entries=None, diamonds=100, player=PLAYER):
    if entries is None:
        entries=[row(STARTER, 5, level=1, rarity=1)]
    return dict(version=1, build=555, scope="registered-owned-profile",
        complete=True, formation_revision=1,
        player=dict(id=player, player_code=CODE, diamonds=diamonds,
                    display_name="Test", rank=1, rank_exp=0),
        favorite_character_id=STARTER,
        party=[dict(slot=1, character_id=STARTER, backend_owned_id=5)],
        inventory=copy.deepcopy(entries))

def receipt(slots, balance=75, cost=25):
    return dict(draw_id="a-test-draw-uuid", banner_id="personal-client555",
        balance=balance, cost=cost, results=slots)

def slot(master, copies, is_new, rarity=4, item=0, amount=0):
    return dict(character_id=master, rarity=rarity, copies=copies,
        is_new=is_new, replace_item_id=item, replace_item_amount=amount)

def plan(a, b, draw, count=1):
    return reconcile(a, b, draw, banner_id="personal-client555",
                     count=count, request_key="scout_abcdefgh12345678")

class ScoutFirstContractTests(unittest.TestCase):
    def test_new_owned_asuna_is_dynamically_mapped_without_local_offline_roster(self):
        a=profile()
        b=profile([row(STARTER,5,level=1,rarity=1),
                   row(12001,9,level=70,rarity=4)],75)
        result=plan(a,b,receipt([slot(12001,1,True)]))
        self.assertEqual((result["beforeOwnedCount"],result["afterOwnedCount"]),(1,2))
        self.assertEqual(result["newMasterIds"],[12001])
        i=result["nativeResponse"]["data"]["items"][0]
        self.assertEqual((i["id"],i["user_data_id"],i["master_character_id"],i["level"]),
                         (2,2,12001,70))
        self.assertEqual(result["nativeOwnedPlan"],[
            dict(masterId=STARTER,localId=1,backendOwnedId=5,backendLevel=1,copies=1),
            dict(masterId=12001,localId=2,backendOwnedId=9,backendLevel=70,copies=1)
        ])
        self.assertEqual(result["originalKiritoNativeLevelPolicy"],
                         "retain-existing-k1-level70-baseline")
        self.assertFalse(result["nativeRosterActuallyHydrated"])
        self.assertFalse(result["offlineDummyDriverMergeUsed"])

    def test_duplicate_kirito_retains_original_local_one_not_server_id(self):
        a=profile()
        b=profile([row(STARTER,5,copies=2,level=1,rarity=1)],75)
        result=plan(a,b,receipt([slot(STARTER,2,False,rarity=1,
                                    item=2003,amount=1)]))
        i=result["nativeResponse"]["data"]["items"][0]
        self.assertEqual((i["user_data_id"],i["master_data_id"]),(1,STARTER))
        self.assertEqual(result["newMasterIds"],[])
        self.assertEqual(result["beforeOwnedCount"],result["afterOwnedCount"])

    def test_eleven_draw_with_new_twice_and_existing_duplicates(self):
        a=profile([row(STARTER,5,level=1,rarity=1),
                   row(13001,6,copies=2,level=80,rarity=5)],1000)
        rows=[slot(12001,1,True)]
        rows += [slot(12001,i,False,item=2003,amount=50) for i in range(2,5)]
        rows += [slot(13001,i,False,rarity=5,item=2003,amount=100)
                 for i in range(3,10)]
        self.assertEqual(len(rows),11)
        b=profile([row(STARTER,5,level=1,rarity=1),
                   row(13001,6,copies=9,level=80,rarity=5),
                   row(12001,9,copies=4,level=1,rarity=4)],725)
        result=plan(a,b,receipt(rows,balance=725,cost=275),count=11)
        self.assertEqual(result["newMasterIds"],[12001])
        self.assertEqual(len(result["nativeResponse"]["data"]["items"]),11)
        self.assertTrue(result["nativeResponse"]["data"]["items"][0]["is_new"])
        self.assertFalse(result["nativeResponse"]["data"]["items"][1]["is_new"])
        self.assertEqual(result["afterOwnedCount"],3)

    def test_rejects_old_952_offline_capture(self):
        p=dict(version=1,build=555,scope="client-character-identities-and-levels",
               complete=True,count=952,characters=[])
        with self.assertRaisesRegex(ScoutAcquisitionError,"offline roster"):
            owned(p)

    def test_rejects_cross_account_and_wallet(self):
        a,b=profile(),profile([row(STARTER,5,rarity=1),
                                 row(12001,9)],75)
        wrong=copy.deepcopy(b)
        wrong["player"]["id"]="00000000-0000-4000-8000-000000000999"
        with self.assertRaisesRegex(ScoutAcquisitionError,"crossed registered"):
            plan(a,wrong,receipt([slot(12001,1,True)]))
        wrong=copy.deepcopy(b)
        wrong["player"]["diamonds"]=74
        with self.assertRaisesRegex(ScoutAcquisitionError,"wallet"):
            plan(a,wrong,receipt([slot(12001,1,True)]))

    def test_rejects_missing_or_extra_owned_master(self):
        a=profile()
        b=profile([row(STARTER,5,rarity=1),row(12001,9),row(13001,10)],75)
        with self.assertRaisesRegex(ScoutAcquisitionError,"unrelated"):
            plan(a,b,receipt([slot(12001,1,True)]))
        b=profile([row(STARTER,5,rarity=1)],75)
        with self.assertRaisesRegex(ScoutAcquisitionError,"missing"):
            plan(a,b,receipt([slot(12001,1,True)]))

    def test_rejects_false_newness_or_wrong_copy_sequence(self):
        a=profile()
        b=profile([row(STARTER,5,rarity=1),row(12001,9)],75)
        with self.assertRaisesRegex(ScoutAcquisitionError,"newness"):
            plan(a,b,receipt([slot(12001,1,False)]))
        with self.assertRaisesRegex(ScoutAcquisitionError,"newness"):
            plan(a,b,receipt([slot(12001,2,True)]))

    def test_backend_identity_namespace_never_becomes_native_local_identity(self):
        a=profile()
        b=profile([row(STARTER,5,rarity=1),row(12001,1)],75)
        result=plan(a,b,receipt([slot(12001,1,True)]))
        acquired=next(r for r in result["nativeOwnedPlan"] if r["masterId"]==12001)
        self.assertEqual(acquired["backendOwnedId"],1)
        self.assertEqual(acquired["localId"],2)
        self.assertEqual(result["nativeResponse"]["data"]["items"][0]["user_data_id"],2)

    def test_existing_kirito_alice_keep_1_2_and_next_new_owner_becomes_3(self):
        a=profile([row(STARTER,5,level=1,rarity=1),
                   row(524019,9,level=100,rarity=5)],100)
        b=profile([row(STARTER,5,level=1,rarity=1),
                   row(524019,9,level=100,rarity=5),
                   row(12001,10,level=70,rarity=4)],75)
        result=plan(a,b,receipt([slot(12001,1,True)]))
        self.assertEqual(
            [(r["masterId"],r["localId"]) for r in result["nativeOwnedPlan"]],
            [(STARTER,1),(524019,2),(12001,3)])
        self.assertEqual(result["nativeResponse"]["data"]["items"][0]["user_data_id"],3)
        self.assertEqual(result["newMasterIds"],[12001])

    def test_rejects_interleaved_formation_edit_and_stale_level(self):
        a=profile()
        b=profile([row(STARTER,5,rarity=1),row(12001,9)],75)
        b["formation_revision"]=2
        with self.assertRaisesRegex(ScoutAcquisitionError,"Party/Favourite"):
            plan(a,b,receipt([slot(12001,1,True)]))
        a=profile([row(STARTER,5,rarity=1),
                   row(13001,6,copies=1,level=70,rarity=5)])
        b=profile([row(STARTER,5,rarity=1),
                   row(13001,6,copies=1,level=71,rarity=5),
                   row(12001,9)],75)
        with self.assertRaisesRegex(ScoutAcquisitionError,"level changed"):
            plan(a,b,receipt([slot(12001,1,True)]))

    def test_rejects_forged_result_fields_and_receipt_count(self):
        a=profile()
        b=profile([row(STARTER,5,rarity=1),row(12001,9)],75)
        with self.assertRaisesRegex(ScoutAcquisitionError,"Scout draw receipt"):
            plan(a,b,receipt([slot(12001,1,True)]),count=11)
        bad=slot(12001,1,True,item=2003,amount=50)
        with self.assertRaisesRegex(ScoutAcquisitionError,"replacement"):
            plan(a,b,receipt([bad]))

if __name__ == "__main__":
    unittest.main()
