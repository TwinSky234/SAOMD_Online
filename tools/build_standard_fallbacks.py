#!/usr/bin/env python3
"""Build personal-standard fallback Scout contracts for every recovered banner not historically verified.

Fallback policy requested for the personal restoration:
- verified historical contracts always win;
- detected Step-Up banners reuse the device-tested v3.3.1 Step-Up mechanics;
- other banners use the tested broad normal fallback pool/rates;
- banners with explicit free-Scout evidence use zero cost;
- every generated row is provenance=personal_standard_fallback, never historical_verified.
"""
from __future__ import annotations

import argparse
import json
import re
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TOP = re.compile(r"^(\d+)_scout_top(?:_s)?\.png$")


def load(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def sqlq(value):
    return "'" + str(value).replace("'", "''") + "'"


def jsonb(value):
    return sqlq(json.dumps(value, separators=(",", ":"), ensure_ascii=False)) + "::jsonb"


def verified_identities(directory: Path):
    out = set()
    for path in directory.glob("*.json"):
        raw = load(path)
        out.add((int(raw["source_target_id"]), raw["art_file"]))
    return out


def research_aliases(directory: Path):
    aliases = set()
    primary = {}
    titles = {}
    variants = {}
    for path in directory.glob("*.json"):
        raw = load(path)
        family = raw.get("family")
        for v in raw.get("variants", []):
            sid = v.get("source_target_id")
            art = v.get("art_file")
            if not isinstance(sid, int) or not isinstance(art, str):
                continue
            primary[sid] = art
            titles[sid] = v.get("title") or family or f"Scout {sid}"
            variants[sid] = v
            for alt in v.get("alternate_art_files", []):
                if isinstance(alt, str):
                    aliases.add((sid, alt))
    return aliases, primary, titles, variants


def evidence_for(directory: Path, source_id: int):
    path = directory / f"{source_id}.json"
    if not path.exists():
        return {}
    return load(path)


def load_mode_overrides(path: Path):
    if not path.exists():
        return {}
    raw = load(path)
    return raw.get("entries") or {}


def load_pool_overrides(path: Path):
    if not path.exists():
        return {}
    raw = load(path)
    return raw.get("entries") or {}


def load_pool_draft(path: Path):
    if not path.exists():
        return {"base_pools": {}, "entries": {}}
    raw = load(path)
    return {
        "base_pools": raw.get("base_pools") or {},
        "entries": raw.get("entries") or {},
    }


def completed_draft_pool(draft: dict, source_id: int):
    entry = (draft.get("entries") or {}).get(str(source_id))
    if not isinstance(entry, dict) or entry.get("complete") is not True:
        return None

    base_name = entry.get("base_pool")
    base = (draft.get("base_pools") or {}).get(base_name)
    if not isinstance(base, list) or not base:
        raise ValueError(f"Scout {source_id}: complete draft references missing/empty base_pool {base_name!r}")

    # extra_pool is additive. If a character is already in the shared base,
    # its extra weight is added to the base weight (e.g. rate-up characters).
    merged = {}
    order = []
    for section, rows in (("base_pool", base), ("extra_pool", entry.get("extra_pool") or [])):
        if not isinstance(rows, list):
            raise ValueError(f"Scout {source_id}: {section} must be a list")
        for row in rows:
            if not isinstance(row, dict):
                raise ValueError(f"Scout {source_id}: {section} rows must be objects")
            cid = row.get("character_id")
            weight = row.get("weight")
            if not isinstance(cid, int) or cid <= 0 or not isinstance(weight, int) or weight <= 0:
                raise ValueError(f"Scout {source_id}: {section} requires positive character_id and weight")
            if cid not in merged:
                merged[cid] = 0
                order.append(cid)
            merged[cid] += weight

    return [{"character_id": cid, "weight": merged[cid]} for cid in order]


def featured_ids_from_variant(variant: dict):
    ids = []
    for key, value in variant.items():
        if key.startswith("featured_") and key.endswith("_ids") and isinstance(value, list):
            ids.extend(x for x in value if isinstance(x, int) and x > 0)
    return sorted(set(ids))


def reconstructed_featured_pool(pilot: dict, featured_ids: list[int]):
    """Personal reconstruction: keep the tested base pool, but boost known featured IDs.

    This is deliberately not labelled historical verification. It only improves
    banner relevance when recovered research identifies featured characters.
    """
    base = [dict(x) for x in pilot["pool"]]
    if not featured_ids:
        return [{"character_id": int(x["id"]), "weight": int(x["weight"])} for x in base]

    by_id = {int(x["id"]): x for x in base}
    featured = [cid for cid in featured_ids if cid in by_id]
    if not featured:
        return [{"character_id": int(x["id"]), "weight": int(x["weight"])} for x in base]

    # Preserve each rarity's total probability mass from the tested fallback.
    by_rarity = {}
    for row in base:
        by_rarity.setdefault(int(row["rarity"]), []).append(row)

    out = []
    for rarity, rows in by_rarity.items():
        total = sum(int(x["weight"]) for x in rows)
        featured_rows = [x for x in rows if int(x["id"]) in featured]
        others = [x for x in rows if int(x["id"]) not in featured]
        if not featured_rows:
            out.extend({"character_id": int(x["id"]), "weight": int(x["weight"])} for x in rows)
            continue

        # Allocate 40% of that rarity's mass to known featured characters and
        # 60% to the rest. This mirrors the early verified new-vs-existing split
        # used in this restoration, but remains a personal fallback rule.
        featured_mass = max(len(featured_rows), round(total * 0.40))
        other_mass = max(len(others), total - featured_mass) if others else 0
        if others and featured_mass + other_mass != total:
            other_mass = total - featured_mass

        fw = max(1, featured_mass // len(featured_rows))
        ow = max(1, other_mass // len(others)) if others else 0
        used = 0
        for i, row in enumerate(featured_rows):
            weight = fw if i < len(featured_rows) - 1 else featured_mass - used
            used += weight
            out.append({"character_id": int(row["id"]), "weight": int(weight)})
        if others:
            used = 0
            for i, row in enumerate(others):
                weight = ow if i < len(others) - 1 else other_mass - used
                used += weight
                out.append({"character_id": int(row["id"]), "weight": int(weight)})
    return out


def choose_pool(pilot: dict, variant: dict, override: dict):
    custom = override.get("pool") if override else None
    if isinstance(custom, list) and custom:
        rows = []
        for row in custom:
            if not isinstance(row, dict):
                raise ValueError("Custom Scout pool rows must be objects")
            cid = row.get("character_id")
            weight = row.get("weight")
            if not isinstance(cid, int) or cid <= 0 or not isinstance(weight, int) or weight <= 0:
                raise ValueError("Custom Scout pool requires positive character_id and weight")
            rows.append({"character_id": cid, "weight": weight})
        return rows, "manual_override"

    featured = featured_ids_from_variant(variant or {})
    if featured:
        return reconstructed_featured_pool(pilot, featured), "recovered_featured_reconstruction"

    return ([{"character_id": int(x["id"]), "weight": int(x["weight"])} for x in pilot["pool"]],
            "broad_fallback")


def detect_step_up(evidence: dict, title: str, art_file: str, override: dict | None = None, variant: dict | None = None):
    if override and override.get("mode") == "step_up":
        return True
    if variant and (variant.get("mode") == "step_up" or variant.get("step_rules")):
        return True
    merged = evidence.get("merged_candidates") or {}
    if merged.get("step_cost_candidates"):
        return True
    hay = " ".join([
        title or "",
        art_file or "",
        " ".join(x.get("title_hint", "") for x in evidence.get("pages", []) if isinstance(x, dict)),
    ]).lower()
    return "step-up" in hay or "step up" in hay or "stepup" in hay


def detect_free(evidence: dict, override: dict | None = None, variant: dict | None = None):
    if override and override.get("mode") == "free":
        return True
    if variant:
        prices = variant.get("prices") or {}
        if prices.get("single") == 0 or prices.get("eleven") == 0:
            return True
    merged = evidence.get("merged_candidates") or {}
    if merged.get("free_scout_candidates"):
        return True
    prices = merged.get("price_candidates") or {}
    return 0 in prices.get("single", []) or 0 in prices.get("eleven", [])


def art_entries(art_index: Path):
    out = []
    seen = set()
    for row in load(art_index):
        if row.get("kind") != "scout_top":
            continue
        name = row.get("name")
        if not isinstance(name, str):
            continue
        m = TOP.fullmatch(name)
        if not m:
            continue
        key = (int(m.group(1)), name)
        if key in seen:
            continue
        seen.add(key)
        out.append({"source_target_id": key[0], "art_file": name})
    return sorted(out, key=lambda x: (x["source_target_id"], x["art_file"]))


def build_normal(source_id, art, title, pilot, free, pool=None):
    if pool is None:
        pool = [{"character_id": int(x["id"]), "weight": int(x["weight"])} for x in pilot["pool"]]
    options = [{"count": 1, "cost": 0 if free else 25}, {"count": 11, "cost": 0 if free else 250}]
    return {
        "id": f"personal-standard-{source_id}-normal-v1",
        "name": title,
        "source_target_id": source_id,
        "art_file": art,
        "mode": "normal",
        "provenance": "personal_standard_fallback",
        "cost": options[0]["cost"],
        "draw_options": {
            "revision": 1,
            "provenance": "personal_standard_fallback",
            "sources": ["Personal restoration standard fallback; not a historical rate claim."],
            "options": options,
        },
        "step_rules": None,
        "pool": pool,
        "free": free,
    }


def build_step(source_id, art, title, pilot, free, pool=None):
    if pool is None:
        pool = [{"character_id": int(x["id"]), "weight": int(x["weight"])} for x in pilot["pool"]]
    rules = json.loads(json.dumps(pilot["step_rules"]))
    rules["provenance"] = "personal_standard_fallback"
    rules["sources"] = [
        "Personal restoration standard fallback.",
        "Step sequence/cost layout copied from the device-tested v3.3.1 personal Step-Up pilot.",
        "Per-banner pool weights come from the completed draft; this is not a historical rate claim.",
    ]

    # The pilot's step_rules embed its own full character-weight map. Reusing
    # that map with a different banner_pool makes the hosted step validator
    # reject the banner (weights reference characters absent from that pool).
    # Rebind every step to this banner's completed pool. Keep a pilot guarantee
    # only when every guaranteed ID is actually present in this banner.
    selected = {int(row["character_id"]): int(row["weight"]) for row in pool}
    if not selected:
        raise ValueError(f"Scout {source_id}: Step-Up pool cannot be empty")
    rebound = {str(cid): weight for cid, weight in selected.items()}
    for step in rules["steps"]:
        step["weights"] = dict(rebound)
        guarantee = step.get("guarantee")
        if guarantee is not None:
            ids = guarantee.get("ids") if isinstance(guarantee, dict) else None
            if not isinstance(ids, list) or not ids or any(cid not in selected for cid in ids):
                step["guarantee"] = None

    if free:
        for step in rules["steps"]:
            step["cost"] = 0
        for side in rules.get("side_options", []):
            side["cost"] = 0
    return {
        "id": f"personal-standard-{source_id}-stepup-v1",
        "name": title,
        "source_target_id": source_id,
        "art_file": art,
        "mode": "step_up",
        "provenance": "personal_standard_fallback",
        "cost": int(rules["steps"][0]["cost"]),
        "draw_options": None,
        "step_rules": rules,
        "pool": pool,
        "free": free,
    }


def compile_sql(contracts):
    lines = ["BEGIN;"]
    for c in contracts:
        lines.append(f"-- {c['id']} ({c['mode']})")
        lines.append(
            "INSERT INTO saomd.banners(id,name,cost,active,rules_note,step_rules,provenance,historical_source_id,historical_art_file,draw_options) VALUES ("
            + ",".join([
                sqlq(c["id"]), sqlq(c["name"]), str(c["cost"]), "TRUE",
                sqlq("Personal standard fallback for restored Scout; not historical verification."),
                "NULL" if c["step_rules"] is None else jsonb(c["step_rules"]),
                sqlq("personal_standard_fallback"), str(c["source_target_id"]), sqlq(c["art_file"]),
                "NULL" if c["draw_options"] is None else jsonb(c["draw_options"]),
            ])
            + ") ON CONFLICT(id) DO UPDATE SET "
              "name=EXCLUDED.name,cost=EXCLUDED.cost,active=TRUE,rules_note=EXCLUDED.rules_note,"
              "step_rules=EXCLUDED.step_rules,provenance=EXCLUDED.provenance,"
              "historical_source_id=EXCLUDED.historical_source_id,historical_art_file=EXCLUDED.historical_art_file,"
              "draw_options=EXCLUDED.draw_options;"
        )
        lines.append(f"DELETE FROM saomd.banner_pool WHERE banner_id={sqlq(c['id'])};")
        values = ",".join(
            f"({sqlq(c['id'])},{p['character_id']},{p['weight']})" for p in c["pool"]
        )
        lines.append("INSERT INTO saomd.banner_pool(banner_id,character_id,weight) VALUES " + values + ";")
    lines.append("COMMIT;")
    return "\n".join(lines) + "\n"


def main(argv=None):
    p = argparse.ArgumentParser()
    p.add_argument("--art-index", type=Path, default=ROOT/"catalog"/"extracted_art_index.json")
    p.add_argument("--verified", type=Path, default=ROOT/"catalog"/"historical_verified")
    p.add_argument("--research", type=Path, default=ROOT/"catalog"/"historical_research")
    p.add_argument("--evidence", type=Path, default=ROOT/"generated"/"historical_research_evidence")
    p.add_argument("--mode-overrides", type=Path, default=ROOT/"catalog"/"scout_mode_overrides.json")
    p.add_argument("--pool-overrides", type=Path, default=ROOT/"catalog"/"scout_pool_overrides.json")
    p.add_argument("--pool-draft", type=Path, default=ROOT/"catalog"/"scout_pool_overrides_1to4_draft.json")
    p.add_argument("--pilot", type=Path, default=ROOT/"catalog"/"step_up_pilot"/"promised_sword_21181_personal_v2.json")
    p.add_argument("--output-dir", type=Path, default=ROOT/"generated"/"automatic_scout_contracts")
    p.add_argument("--sql", type=Path, default=ROOT/"generated"/"automatic_scout_population.sql")
    args = p.parse_args(argv)

    verified = verified_identities(args.verified)
    aliases, primary, titles, research_variants = research_aliases(args.research)
    pilot = load(args.pilot)
    mode_overrides = load_mode_overrides(args.mode_overrides)
    pool_overrides = load_pool_overrides(args.pool_overrides)
    pool_draft = load_pool_draft(args.pool_draft)
    if args.output_dir.exists():
        shutil.rmtree(args.output_dir)
    args.output_dir.mkdir(parents=True, exist_ok=True)

    contracts = []
    report = []
    for row in art_entries(args.art_index):
        sid, art = row["source_target_id"], row["art_file"]
        if (sid, art) in verified:
            report.append({"source_target_id":sid,"art_file":art,"status":"historical_verified","action":"skip_fallback"})
            continue
        if (sid, art) in aliases and primary.get(sid) != art:
            report.append({"source_target_id":sid,"art_file":art,"status":"alias","action":"skip_duplicate_contract"})
            continue
        evidence = evidence_for(args.evidence, sid)
        title = titles.get(sid) or f"Restored Scout {sid}"
        override = mode_overrides.get(str(sid)) or {}
        variant = research_variants.get(sid) or {}
        free = detect_free(evidence, override, variant)
        step = detect_step_up(evidence, title, art, override, variant)
        draft_pool = completed_draft_pool(pool_draft, sid)
        if draft_pool is None:
            report.append({
                "source_target_id":sid,"art_file":art,"status":"draft_incomplete",
                "action":"skip_not_enabled",
            })
            continue
        # Completed worksheet rows are the activation gate and authoritative
        # personal pool for this restoration. extra_pool weights are additive
        # to matching base IDs, so manual rate-ups work exactly as entered.
        pool = draft_pool
        pool_source = "completed_draft"
        contract = build_step(sid, art, title, pilot, free, pool) if step else build_normal(sid, art, title, pilot, free, pool)
        contracts.append(contract)
        path = args.output_dir / f"{sid}.json"
        path.write_text(json.dumps(contract, indent=2, ensure_ascii=False)+"\n", encoding="utf-8")
        report.append({
            "source_target_id":sid,"art_file":art,"status":"automatic_standard_generated",
            "mode":contract["mode"],"free":free,"backend_banner_id":contract["id"],
            "classification_source":"override" if override else ("research_evidence" if evidence else "default_normal"),
            "pool_source":pool_source,
            "action":"ready_to_populate_and_test",
        })

    args.sql.parent.mkdir(parents=True, exist_ok=True)
    args.sql.write_text(compile_sql(contracts), encoding="utf-8")
    report_path = ROOT/"generated"/"automatic_scout_population_report.json"
    report_path.write_text(json.dumps({
        "schema_version":1,
        "policy":{
            "step_up":"device-tested v3.3.1 personal Step-Up template",
            "normal":"tested broad build-555 pool/rates; 1x=25 and 11x=250",
            "free":"all configured costs are zero when free-Scout evidence is detected",
            "historical_precedence":"historical_verified contracts always override fallback",
            "activation_gate":"only Scout draft entries with complete=true are generated as personal fallback banners",
            "completed_pool":"shared base_pool plus additive extra_pool, merged by character_id",
        },
        "summary":{
            "automatic_generated":len(contracts),
            "step_up":sum(c["mode"]=="step_up" for c in contracts),
            "normal":sum(c["mode"]=="normal" for c in contracts),
            "free":sum(bool(c["free"]) for c in contracts),
        },
        "entries":report,
    }, indent=2, ensure_ascii=False)+"\n", encoding="utf-8")
    print(json.dumps(load(report_path)["summary"], indent=2))
    print(f"SQL: {args.sql}")
    print(f"Report: {report_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
