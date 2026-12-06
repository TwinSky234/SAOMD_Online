"""Build reconstructed normal Scout contracts from pinned featured art and early draw pools."""
from fractions import Fraction
from math import lcm
from pathlib import Path
import argparse
import json

ROOT = Path(__file__).resolve().parents[1] / 'catalog'
FAMILIES = {
    'start_dash_variants': (20011, {20012: 1, 20013: 4, 20014: 7}),
    'alo_reborn_variants': (20023, {20021: 2, 20022: 5}),
    'refreshing_wind_variants': (20033, {20034: 0, 20031: 3, 20035: 6, 20032: 9,
                                         20036: 12, 20037: 15, 20038: 18}),
    'vr_halloween_party_variants': (20033, {20043: 8, 20041: 11, 20042: 14}),
}


def load_catalog(name):
    return json.loads((ROOT / name).read_text(encoding='utf-8'))


def distribute(result, ids, total, featured):
    shares = {cid: 2 if cid in featured else 1 for cid in ids}
    scale = total / sum(shares.values())
    result.update({cid: scale * share for cid, share in shares.items()})


def recover_variants(base_pools, rarity_by_id):
    for filename, (base_id, weeks) in FAMILIES.items():
        reference = load_catalog(f'historical_research/{filename}.json')
        variants = {r['source_target_id']: r for r in reference['variants']}
        base = {cid: Fraction(w, sum(base_pools[base_id].values()))
                for cid, w in base_pools[base_id].items()}
        old_four = {cid for cid in base if rarity_by_id[cid] == 4}
        lower = {cid: p for cid, p in base.items() if cid not in old_four}
        if sum(lower.values()) != Fraction(24, 25):
            raise ValueError(f'Original rarity rates changed for {base_id}')
        base_variant = variants.get(base_id, {})
        family_new = set(base_variant.get('featured_four_star_ids')
                         or base_variant.get('pool', {}).get('new_four_star_ids', []))
        if filename == 'vr_halloween_party_variants':
            family_new = set(variants[20043]['featured_four_star_ids'])
        for source_id, week in weeks.items():
            variant = variants[source_id]
            featured = set(variant['featured_four_star_ids'])
            result = dict(lower)
            if base_id == 20011:
                if not featured.issubset(old_four):
                    raise ValueError(f'Featured character missing from {base_id}')
                distribute(result, old_four, Fraction(1, 25), featured)
                rule = 'Featured characters have double weight within the original 4-star pool.'
            else:
                if not featured.issubset(family_new) or not all(rarity_by_id.get(cid) == 4 for cid in family_new):
                    raise ValueError(f'Unknown featured character on {source_id}')
                existing = old_four - family_new
                distribute(result, existing, Fraction(3, 125), set())
                new_total = Fraction(2, 125)
                if 20034 <= source_id <= 20038:
                    if len(featured) != 1:
                        raise ValueError('Individual rate-up needs one featured character')
                    [cid] = featured
                    result[cid] = base[cid] * 4
                    distribute(result, family_new - featured, new_total - result[cid], set())
                    rule = 'The featured unit has four times its base chance (1.28% per draw).'
                else:
                    distribute(result, family_new, new_total, featured)
                    rule = ('Featured characters have double weight within the new 4-star group.'
                            if featured != family_new else 'All six featured characters have equal weight.')
            total = lcm(*(p.denominator for p in result.values()))
            if sum(result.values()) != 1 or any(p <= 0 for p in result.values()) or total > 2_147_483_647:
                raise ValueError(f'Invalid weights for {source_id}')
            if {r: sum(p for cid, p in result.items() if rarity_by_id[cid] == r)
                for r in (2, 3, 4)} != {2: Fraction(71, 100), 3: Fraction(1, 4), 4: Fraction(1, 25)}:
                raise ValueError(f'Rarity totals changed for {source_id}')
            yield dict(id=f'personal-standard-{source_id}-normal-v1', source_id=source_id,
                       week=week, name=variant['title'], art=variant['art_file'],
                       sha256=variant['art_sha256'], featured=sorted(featured), base=base_id,
                       note='Revive reconstruction. ' + rule + ' Draw Rates shows the full pool.',
                       pool=[[cid, int(result[cid] * total)] for cid in sorted(result)])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path, help='Snapshot of live base pools and featured master rarities')
    args = parser.parse_args()
    snapshot = json.loads(args.source.read_text(encoding='utf-8'))
    pools = {}
    for row in snapshot['pool']:
        pools.setdefault(row['source_id'], {})[row['character_id']] = row['weight']
    rarities = {row['id']: row['rarity'] for row in snapshot['characters']}
    rarities.update({row['character_id']: row['rarity'] for row in snapshot['pool']})
    print(json.dumps(list(recover_variants(pools, rarities)), ensure_ascii=True, separators=(',', ':')))


if __name__ == '__main__':
    main()
