#!/usr/bin/env python3
"""Build a deterministic queue for bulk historical Scout restoration.

This inventories every recovered scout_top image, joins any partial research,
and marks only canonical historical_verified contracts as executable.
No rates, pools, prices, guarantees, or Step-Up rules are inferred here.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TOP = re.compile(r"^(\d+)_scout_top(?:_s)?\.png$")


def load_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def load_verified(directory: Path):
    out = {}
    for path in sorted(directory.glob("*.json")):
        if path.name == "README.md":
            continue
        raw = load_json(path)
        key = (int(raw["source_target_id"]), raw["art_file"])
        if key in out:
            raise ValueError(f"duplicate verified identity: {key}")
        out[key] = {
            "contract_file": str(path.relative_to(ROOT)).replace("\\", "/"),
            "banner_id": raw["id"],
            "mode": raw["mode"],
            "active": bool(raw.get("active", True)),
        }
    return out


def load_research(directory: Path):
    exact = {}
    by_source = {}
    for path in sorted(directory.glob("*.json")):
        raw = load_json(path)
        family = raw.get("family")
        for variant in raw.get("variants", []):
            source = variant.get("source_target_id")
            art = variant.get("art_file")
            if not isinstance(source, int) or not isinstance(art, str):
                continue
            meta = {
                "research_file": str(path.relative_to(ROOT)).replace("\\", "/"),
                "family": family,
                "title": variant.get("title"),
                "research_status": variant.get("status") or raw.get("status"),
                "playable_claim": bool(variant.get("playable", False)),
            }
            exact[(source, art)] = meta
            by_source.setdefault(source, []).append(meta)
            for alt in variant.get("alternate_art_files", []):
                if isinstance(alt, str):
                    exact[(source, alt)] = meta
    return exact, by_source


def build_queue(art_index: Path, research_dir: Path, verified_dir: Path):
    research, research_by_source = load_research(research_dir)
    verified = load_verified(verified_dir)
    arts = {}
    for row in load_json(art_index):
        if row.get("kind") != "scout_top":
            continue
        name = row.get("name")
        if not isinstance(name, str):
            continue
        match = TOP.fullmatch(name)
        if not match:
            continue
        source = int(match.group(1))
        key = (source, name)
        arts.setdefault(
            key,
            {
                "source_target_id": source,
                "art_file": name,
                "art_sha256": row.get("sha256"),
                "archive": row.get("archive"),
                "entry": row.get("entry"),
            },
        )

    missing_art = sorted(set(verified) - set(arts))
    if missing_art:
        raise ValueError(f"verified contracts missing recovered art: {missing_art[:20]}")

    entries = []
    counts = {"verified": 0, "researched_incomplete": 0, "unresearched": 0}
    for key in sorted(arts):
        base = dict(arts[key])
        if key in verified:
            base.update(verified[key])
            base.update(research.get(key, {}))
            base["population_status"] = "verified"
            base["next_action"] = "compile_and_populate"
        elif key in research:
            base.update(research[key])
            base["population_status"] = "researched_incomplete"
            base["next_action"] = "recover_missing_contract_fields"
        elif key[0] in research_by_source:
            base["population_status"] = "researched_incomplete"
            base["research_status"] = "source_target_researched_art_variant_not_verified"
            base["next_action"] = "verify_art_variant_identity_and_contract"
        else:
            base["population_status"] = "unresearched"
            base["next_action"] = "research_identity_pool_rates_prices_and_rules"
        counts[base["population_status"]] += 1
        entries.append(base)

    return {
        "schema_version": 1,
        "purpose": "Bulk historical Scout restoration queue. Only population_status=verified is executable.",
        "safety_rule": "Never infer missing rates, pools, prices, guarantees, rate-up normalization, or Step-Up repeat rules.",
        "summary": {
            "scout_art_identities": len(entries),
            **counts,
            "verified_contract_files": len(verified),
        },
        "entries": entries,
    }


def main(argv=None):
    p = argparse.ArgumentParser()
    p.add_argument("--art-index", type=Path, default=ROOT / "catalog" / "extracted_art_index.json")
    p.add_argument("--research", type=Path, default=ROOT / "catalog" / "historical_research")
    p.add_argument("--verified", type=Path, default=ROOT / "catalog" / "historical_verified")
    p.add_argument("--output", type=Path, default=ROOT / "generated" / "historical_population_queue.json")
    p.add_argument("--check", action="store_true")
    args = p.parse_args(argv)
    try:
        result = build_queue(args.art_index, args.research, args.verified)
        args.output.parent.mkdir(parents=True, exist_ok=True)
        encoded = json.dumps(result, indent=2, ensure_ascii=False) + "\n"
        if args.check and args.output.exists() and args.output.read_text(encoding="utf-8") != encoded:
            print(f"ERROR: stale generated queue: {args.output}", file=sys.stderr)
            return 2
        args.output.write_text(encoded, encoding="utf-8")
        print(json.dumps(result["summary"], indent=2))
        return 0
    except (ValueError, KeyError, json.JSONDecodeError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
