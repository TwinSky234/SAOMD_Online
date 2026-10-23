"""Regression evidence against the actual bundled masters; no device/account writes."""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from audit_access_key_sources_v88 import audit


class AccessKeySources(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.value = audit()

    def test_daily_quest_has_actual_key_drop_links(self):
        rows = [r for r in self.value['enemy_drops'] if r['quest_id'] == 4001121]
        self.assertEqual({k['id'] for r in rows for k in r['keys']}, {50001, 50002, 50003})
        self.assertTrue(all(k['amount'] == 1 for r in rows for k in r['keys']))
        self.assertTrue(all('f001' in r['row'] and 'f004' in r['row'] for r in rows))

    def test_event_thresholds_are_distinct_claims_even_with_same_reward_group(self):
        rows = [r for r in self.value['event_points'] if r['event_id'] == 422601
                and any(k['id'] == 50001 for k in r['keys'])]
        self.assertEqual(sorted(r['points'] for r in rows), [24000, 38000])
        self.assertEqual(len({r['reward_group_id'] for r in rows}), 1)

    def test_mission_reward_is_not_a_free_or_unconditional_grant(self):
        row = next(r for r in self.value['missions'] if r['mission_id'] == 903807)
        self.assertEqual(row['mission_type_raw'], 65)
        self.assertEqual(row['keys'], [{'type': 1, 'id': 50004, 'amount': 1}])
        self.assertEqual(row['condition_source'], 'mission.bin:field4')
        self.assertFalse(self.value['eligibility_evaluator_verified'])

    def test_unlinked_key_not_claimed_earnable_and_no_guessed_rolls(self):
        self.assertEqual(self.value['keys_without_linked_earning_source'], [50005])
        self.assertFalse(self.value['rng_semantics_verified'])
        self.assertFalse(self.value['live_grants_enabled'])
        self.assertEqual(len({r['quest_id'] for r in self.value['enemy_drops']}), 20)


if __name__ == '__main__':
    unittest.main()
