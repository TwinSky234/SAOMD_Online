#!/usr/bin/env python3
"""Automatically prepare every recovered SAOMD Scout banner for bulk population.

The pipeline is deliberately evidence-gated:
- canonical contracts under catalog/historical_verified are accepted after validation;
- research variants are auto-promoted only when the repository contains every field
  needed to build an exact contract without guessing;
- everything else is reported with a machine-readable reason.

Outputs:
- generated/historical_population_report.json
- generated/historical_population_report.csv
- generated/historical_population_queue.json
- generated/historical_verified_population.sql
- generated/historical_auto_contracts/*.json (when research can be promoted safely)
"""
from __future__ import annotations

import argparse
import csv
import io
import json
import shutil
import sys
from pathlib import Path

try:
    from tools.build_historical_population_queue import build_queue, load_json
    from tools.compile_historical_population import ContractError, compile_sql, normalize, roster_check
except ModuleNotFoundError:  # direct: python tools/auto_historical_population.py
    from build_historical_population_queue import build_queue, load_json
    from compile_historical_population import ContractError, compile_sql, normalize, roster_check

ROOT = Path(__file__).resolve().parents[1]


def rel(path: Path) -> str:
    try:
        path = path.relative_to(ROOT)
    except ValueError:
        pass
    return str(path).replace("\\", "/")


def source_strings(raw_sources):
    out = []
    for item in raw_sources or []:
        if isinstance(item, str) and item.strip():
            out.append(item.strip())
        elif isinstance(item, dict):
            bits = []
            if item.get("kind"):
                bits.append(str(item["kind"]))
            if item.get("detail"):
                bits.append(str(item["detail"]))
            if item.get("url"):
                bits.append(str(item["url"]))
            if bits:
                out.append(" | ".join(bits))
    return out


def research_variants(directory: Path):
    exact = {}
    for path in sorted(directory.glob("*.json")):
        raw = load_json(path)
        family = raw.get("family")
        sources = source_strings(raw.get("sources"))
        for variant in raw.get("variants", []):
            source = variant.get("source_target_id")
            art = variant.get("art_file")
            if not isinstance(source, int) or not isinstance(art, str):
                continue
            item = {
                "file": path,
                "family": family,
                "sources": sources,
                "family_status": raw.get("status"),
                "variant": variant,
            }
            exact[(source, art)] = item
            for alt in variant.get("alternate_art_files", []):
                if isinstance(alt, str):
                    exact[(source, alt)] = item
    return exact


def canonical_contracts(directory: Path):
    out = {}
    for path in sorted(directory.glob("*.json")):
        raw = load_json(path)
        key = (int(raw["source_target_id"]), raw["art_file"])
        out[key] = (path, raw)
    return out


def missing_normal_fields(item):
    v = item["variant"]
    missing = []
    if not v.get("playable"):
        missing.append("playable_not_verified")
    if not v.get("backend_banner_id"):
        missing.append("backend_banner_id")
    if not v.get("title"):
        missing.append("title")
    pool = v.get("pool")
    if not isinstance(pool, dict) or not pool.get("character_ids"):
        missing.append("complete_pool")
    prices = v.get("prices")
    if not isinstance(prices, dict) or "single" not in prices or "eleven" not in prices:
        missing.append("exact_prices")
    rates = v.get("rates")
    if not isinstance(rates, dict):
        missing.append("exact_rates")
    elif not (
        isinstance(rates.get("weight_by_character"), dict)
        or isinstance(rates.get("integer_weights"), dict)
    ):
        missing.append("exact_integer_weights")
    if not item["sources"]:
        missing.append("sources")
    return missing


def derive_weight_map(pool, rates):
    direct = rates.get("weight_by_character")
    if isinstance(direct, dict):
        result = {int(k): int(v) for k, v in direct.items()}
    else:
        groups = [
            ("new_four_star_ids", "each_new_four_star"),
            ("existing_four_star_ids", "each_existing_four_star"),
            ("three_star_ids", "each_three_star"),
            ("two_star_ids", "each_two_star"),
            ("new_five_star_ids", "each_new_five_star"),
            ("existing_five_star_ids", "each_existing_five_star"),
            ("new_six_star_ids", "each_new_six_star"),
            ("existing_six_star_ids", "each_existing_six_star"),
        ]
        iw = rates.get("integer_weights") or {}
        result = {}
        for ids_key, weight_key in groups:
            ids = pool.get(ids_key)
            if ids:
                if weight_key not in iw:
                    raise ValueError(f"missing {weight_key}")
                for cid in ids:
                    cid = int(cid)
                    if cid in result:
                        raise ValueError(f"character {cid} appears in multiple rate groups")
                    result[cid] = int(iw[weight_key])
    expected = {int(x) for x in pool.get("character_ids", [])}
    actual = set(result)
    if expected != actual:
        missing = sorted(expected - actual)
        extra = sorted(actual - expected)
        raise ValueError(f"weight coverage mismatch missing={missing[:12]} extra={extra[:12]}")
    if any(type(w) is not int or w <= 0 for w in result.values()):
        raise ValueError("all derived weights must be positive integers")
    return result


def build_normal_contract(item, art_file):
    v = item["variant"]
    missing = missing_normal_fields(item)
    if missing:
        raise ValueError("missing " + ", ".join(missing))
    pool = v["pool"]
    weights = derive_weight_map(pool, v["rates"])
    sources = item["sources"]
    status = v.get("status") or item.get("family_status") or "source-backed research"
    note = f"Automatically promoted from {rel(item['file'])}; research status: {status}. No missing rules inferred."
    return {
        "schema_version": 1,
        "id": v["backend_banner_id"],
        "name": v["title"],
        "source_target_id": int(v["source_target_id"]),
        "art_file": art_file,
        "rules_note": note,
        "active": True,
        "mode": "normal",
        "sources": sources,
        "pool": [
            {"character_id": cid, "weight": weights[cid]}
            for cid in sorted(weights)
        ],
        "draw_options": {
            "revision": int(v.get("rules_revision", 1)),
            "options": [
                {"count": 1, "cost": int(v["prices"]["single"])},
                {"count": 11, "cost": int(v["prices"]["eleven"])},
            ],
        },
    }


def build_explicit_step_contract(item, art_file):
    v = item["variant"]
    missing = []
    for k in ("backend_banner_id", "title", "pool", "step_rules"):
        if not v.get(k):
            missing.append(k)
    if not v.get("playable"):
        missing.append("playable_not_verified")
    if not item["sources"]:
        missing.append("sources")
    pool = v.get("pool")
    if not isinstance(pool, dict) or not isinstance(pool.get("weight_by_character"), dict):
        missing.append("explicit_pool_weights")
    if missing:
        raise ValueError("missing " + ", ".join(missing))
    weights = {int(k): int(w) for k, w in pool["weight_by_character"].items()}
    members = {int(x) for x in pool.get("character_ids", weights)}
    if set(weights) != members:
        raise ValueError("explicit pool weights do not cover exact pool membership")
    note = f"Automatically promoted explicit Step-Up contract from {rel(item['file'])}; no rules inferred."
    return {
        "schema_version": 1,
        "id": v["backend_banner_id"],
        "name": v["title"],
        "source_target_id": int(v["source_target_id"]),
        "art_file": art_file,
        "rules_note": note,
        "active": True,
        "mode": "step_up",
        "sources": item["sources"],
        "pool": [{"character_id": cid, "weight": weights[cid]} for cid in sorted(weights)],
        "step_rules": v["step_rules"],
    }


def attempt_auto_contract(item, art_file):
    v = item["variant"]
    mode = v.get("mode")
    if mode == "step_up" or "step_rules" in v:
        return build_explicit_step_contract(item, art_file)
    return build_normal_contract(item, art_file)


def write_csv(path: Path, entries):
    fields = [
        "source_target_id", "art_file", "status", "stage", "mode", "banner_id",
        "family", "contract_source", "reason", "research_file", "contract_file",
    ]
    buf = io.StringIO()
    writer = csv.DictWriter(buf, fieldnames=fields, extrasaction="ignore")
    writer.writeheader()
    for row in entries:
        writer.writerow({k: row.get(k, "") for k in fields})
    path.write_text(buf.getvalue(), encoding="utf-8")


def run(args):
    queue = build_queue(args.art_index, args.research, args.verified)
    args.output_dir.mkdir(parents=True, exist_ok=True)
    queue_path = args.output_dir / "historical_population_queue.json"
    queue_path.write_text(json.dumps(queue, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    roster = args.roster
    research = research_variants(args.research)
    canonical = canonical_contracts(args.verified)

    auto_dir = args.output_dir / "historical_auto_contracts"
    if auto_dir.exists():
        shutil.rmtree(auto_dir)
    auto_dir.mkdir(parents=True)

    report = []
    successful_contracts = []
    seen_contract_ids = set()
    seen_identities = set()

    for entry in queue["entries"]:
        source = int(entry["source_target_id"])
        art = entry["art_file"]
        key = (source, art)
        row = {
            "source_target_id": source,
            "art_file": art,
            "family": entry.get("family"),
            "research_file": entry.get("research_file"),
            "status": "failed",
            "stage": "discovery",
            "reason": "",
        }
        try:
            research_item = research.get(key)
            if (
                key not in canonical
                and research_item
                and art != research_item["variant"].get("art_file")
                and art in research_item["variant"].get("alternate_art_files", [])
            ):
                row.update({
                    "status": "skipped_alias",
                    "stage": "identity_alias",
                    "contract_source": "research_alias",
                    "research_file": rel(research_item["file"]),
                    "family": research_item.get("family"),
                    "reason": f"alternate artwork for {research_item['variant'].get('art_file')}; no separate draw contract required",
                })
                report.append(row)
                continue
            if key in canonical:
                path, raw = canonical[key]
                contract = normalize(raw, path)
                row["contract_source"] = "canonical"
                row["contract_file"] = rel(path)
            elif key in research:
                item = research[key]
                contract_raw = attempt_auto_contract(item, art)
                auto_path = auto_dir / f"{source}-{art.replace('.png','')}.json"
                auto_path.write_text(json.dumps(contract_raw, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
                contract = normalize(contract_raw, auto_path)
                row["contract_source"] = "auto_research"
                row["contract_file"] = rel(auto_path)
                row["research_file"] = rel(item["file"])
                row["family"] = item.get("family")
            else:
                raise ValueError("no research contract evidence found")

            ident = (contract["source_target_id"], contract["art_file"])
            if contract["id"] in seen_contract_ids:
                raise ValueError(f"duplicate banner id {contract['id']}")
            if ident in seen_identities:
                raise ValueError(f"duplicate historical identity {ident}")
            roster_check([contract], roster)
            seen_contract_ids.add(contract["id"])
            seen_identities.add(ident)
            successful_contracts.append(contract)
            row.update({
                "status": "succeeded",
                "stage": "validated",
                "mode": contract["mode"],
                "banner_id": contract["id"],
                "reason": "exact contract validated against build-555 roster",
            })
        except (ContractError, ValueError, KeyError, TypeError) as exc:
            row["reason"] = str(exc)
            if key in research:
                row["stage"] = "evidence_gate"
            elif key in canonical:
                row["stage"] = "validation"
            else:
                row["stage"] = "research_missing"
        report.append(row)

    sql_path = args.output_dir / "historical_verified_population.sql"
    if successful_contracts:
        sql_path.write_text(compile_sql(successful_contracts), encoding="utf-8")
    else:
        sql_path.write_text("-- No verified historical Scout contracts were eligible.\n", encoding="utf-8")

    succeeded = sum(r["status"] == "succeeded" for r in report)
    aliases = sum(r["status"] == "skipped_alias" for r in report)
    failed = len(report) - succeeded - aliases
    summary = {
        "total_recovered_art_identities": len(report),
        "succeeded": succeeded,
        "not_succeeded": failed,
        "skipped_alias_art": aliases,
        "canonical_succeeded": sum(r.get("contract_source") == "canonical" and r["status"] == "succeeded" for r in report),
        "auto_research_succeeded": sum(r.get("contract_source") == "auto_research" and r["status"] == "succeeded" for r in report),
        "generated_sql_contracts": len(successful_contracts),
        "outputs": {
            "queue": rel(queue_path),
            "report_json": rel(args.output_dir / "historical_population_report.json"),
            "report_csv": rel(args.output_dir / "historical_population_report.csv"),
            "sql": rel(sql_path),
            "auto_contracts": rel(auto_dir),
        },
    }
    payload = {
        "schema_version": 1,
        "purpose": "Automatic historical Scout population/test report.",
        "safety_rule": "A failed evidence gate is never filled with guessed historical rules.",
        "summary": summary,
        "entries": report,
    }
    report_json = args.output_dir / "historical_population_report.json"
    report_csv = args.output_dir / "historical_population_report.csv"
    report_json.write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    write_csv(report_csv, report)
    print(json.dumps(summary, indent=2))
    return 0


def main(argv=None):
    p = argparse.ArgumentParser()
    p.add_argument("--art-index", type=Path, default=ROOT / "catalog" / "extracted_art_index.json")
    p.add_argument("--research", type=Path, default=ROOT / "catalog" / "historical_research")
    p.add_argument("--verified", type=Path, default=ROOT / "catalog" / "historical_verified")
    p.add_argument("--roster", type=Path, default=ROOT / "client" / "client555_roster.json")
    p.add_argument("--output-dir", type=Path, default=ROOT / "generated")
    args = p.parse_args(argv)
    try:
        return run(args)
    except (OSError, json.JSONDecodeError, ValueError, KeyError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
