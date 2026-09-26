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


def build_normal(source_id, art, title, pilot, free):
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
        "pool": [{"character_id": int(x["id"]), "weight": int(x["weight"])} for x in pilot["pool"]],
        "free": free,
    }


def build_step(source_id, art, title, pilot, free):
    rules = json.loads(json.dumps(pilot["step_rules"]))
    rules["provenance"] = "personal_standard_fallback"
    rules["sources"] = [
        "Personal restoration standard fallback.",
        "Mechanics copied from device-tested v3.3.1 personal Step-Up pilot; not a historical rate claim.",
    ]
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
        "pool": [{"character_id": int(x["id"]), "weight": int(x["weight"])} for x in pilot["pool"]],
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
    p.add_argument("--pilot", type=Path, default=ROOT/"catalog"/"step_up_pilot"/"promised_sword_21181_personal_v2.json")
    p.add_argument("--output-dir", type=Path, default=ROOT/"generated"/"automatic_scout_contracts")
    p.add_argument("--sql", type=Path, default=ROOT/"generated"/"automatic_scout_population.sql")
    args = p.parse_args(argv)

    verified = verified_identities(args.verified)
    aliases, primary, titles, research_variants = research_aliases(args.research)
    pilot = load(args.pilot)
    mode_overrides = load_mode_overrides(args.mode_overrides)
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
        contract = build_step(sid, art, title, pilot, free) if step else build_normal(sid, art, title, pilot, free)
        contracts.append(contract)
        path = args.output_dir / f"{sid}.json"
        path.write_text(json.dumps(contract, indent=2, ensure_ascii=False)+"\n", encoding="utf-8")
        report.append({
            "source_target_id":sid,"art_file":art,"status":"automatic_standard_generated",
            "mode":contract["mode"],"free":free,"backend_banner_id":contract["id"],
            "classification_source":"override" if override else ("research_evidence" if evidence else "default_normal"),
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
