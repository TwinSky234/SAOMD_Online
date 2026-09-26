#!/usr/bin/env python3
"""Push the automatically generated Scout contracts straight into the configured Supabase/Postgres backend.

This is intentionally a database writer. Credentials come only from DATABASE_URL
or SUPABASE_DB_URL in the local environment; no database secret is stored in Git.
"""
from __future__ import annotations

import argparse
import json
import os
import sys
from pathlib import Path

import psycopg
from psycopg.rows import dict_row

ROOT = Path(__file__).resolve().parents[1]


def load_contracts(directory: Path):
    out = []
    for path in sorted(directory.glob("*.json")):
        raw = json.loads(path.read_text(encoding="utf-8"))
        if raw.get("provenance") != "personal_standard_fallback":
            raise ValueError(f"{path}: unsupported provenance")
        if raw.get("mode") not in ("normal", "step_up"):
            raise ValueError(f"{path}: unsupported mode")
        out.append((path, raw))
    return out


def _dotenv_value(path: Path, names):
    if not path.exists():
        return None
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        if key.strip() not in names:
            continue
        value = value.strip()
        if len(value) >= 2 and value[0] == value[-1] and value[0] in ("'", '"'):
            value = value[1:-1]
        return value
    return None


def db_url(explicit=None):
    return (
        explicit
        or os.environ.get("DATABASE_URL")
        or os.environ.get("SUPABASE_DB_URL")
        or _dotenv_value(ROOT/".env.local", {"DATABASE_URL","SUPABASE_DB_URL"})
    )


def main(argv=None):
    p = argparse.ArgumentParser()
    p.add_argument("--contracts", type=Path, default=ROOT/"generated"/"automatic_scout_contracts")
    p.add_argument("--database-url", default=None, help="Optional override. Prefer DATABASE_URL/SUPABASE_DB_URL env vars.")
    p.add_argument("--report", type=Path, default=ROOT/"generated"/"automatic_scout_database_push.json")
    args = p.parse_args(argv)

    dsn = db_url(args.database_url)
    if not dsn:
        print("ERROR: Set DATABASE_URL/SUPABASE_DB_URL, or save it in the git-ignored .env.local file.", file=sys.stderr)
        return 2

    contracts = load_contracts(args.contracts)
    if not contracts:
        print(f"ERROR: no automatic Scout contracts found in {args.contracts}", file=sys.stderr)
        return 2

    applied = []
    with psycopg.connect(dsn, row_factory=dict_row, prepare_threshold=None, connect_timeout=15) as conn:
        conn.execute("SET statement_timeout='120s'")
        conn.execute("SET lock_timeout='15s'")
        with conn.transaction():
            # Fail early if this backend has not received the fallback schema migration.
            allowed = conn.execute("""
                select pg_get_constraintdef(oid) as definition
                from pg_constraint
                where conrelid='saomd.banners'::regclass
                  and conname='banners_provenance_check'
            """).fetchone()
            if not allowed or "personal_standard_fallback" not in allowed["definition"]:
                raise RuntimeError("Backend schema is not ready for personal_standard_fallback banners")

            for path, c in contracts:
                bid = c["id"]
                sid = int(c["source_target_id"])
                art = c["art_file"]

                conflict = conn.execute("""
                    select id,provenance from saomd.banners
                    where historical_source_id=%s and historical_art_file=%s and id<>%s
                """, (sid, art, bid)).fetchone()
                if conflict:
                    if conflict["provenance"] == "historical_verified":
                        applied.append({
                            "id": bid, "source_target_id": sid, "art_file": art,
                            "status": "skipped_historical_verified",
                            "existing_id": conflict["id"],
                        })
                        continue
                    if conflict["provenance"] == "personal_standard_fallback":
                        # Classification can improve over time (for example normal
                        # -> Step-Up). Replace the older automatic fallback
                        # atomically instead of treating it as a hard conflict.
                        old_id = conflict["id"]
                        conn.execute("delete from saomd.banner_pool where banner_id=%s", (old_id,))
                        conn.execute("delete from saomd.banners where id=%s", (old_id,))
                    else:
                        raise RuntimeError(
                            f"{sid}/{art}: identity already belongs to {conflict['id']} ({conflict['provenance']})"
                        )

                draw = c.get("draw_options")
                step = c.get("step_rules")
                conn.execute("""
                    insert into saomd.banners(
                        id,name,cost,active,rules_note,step_rules,provenance,
                        historical_source_id,historical_art_file,draw_options
                    ) values (%s,%s,%s,true,%s,%s::jsonb,%s,%s,%s,%s::jsonb)
                    on conflict(id) do update set
                        name=excluded.name,
                        cost=excluded.cost,
                        active=true,
                        rules_note=excluded.rules_note,
                        step_rules=excluded.step_rules,
                        provenance=excluded.provenance,
                        historical_source_id=excluded.historical_source_id,
                        historical_art_file=excluded.historical_art_file,
                        draw_options=excluded.draw_options
                """, (
                    bid, c["name"], int(c["cost"]),
                    "Automatic personal standard Scout; not a historical verification.",
                    None if step is None else json.dumps(step, separators=(",",":")),
                    "personal_standard_fallback", sid, art,
                    None if draw is None else json.dumps(draw, separators=(",",":")),
                ))

                conn.execute("delete from saomd.banner_pool where banner_id=%s", (bid,))
                pool = c.get("pool") or []
                if not pool:
                    raise ValueError(f"{path}: empty pool")
                with conn.cursor() as cur:
                    cur.executemany("""
                        insert into saomd.banner_pool(banner_id,character_id,weight)
                        values (%s,%s,%s)
                    """, [(bid, int(x["character_id"]), int(x["weight"])) for x in pool])

                # Verify the exact number of rows persisted before committing.
                count = conn.execute(
                    "select count(*) as n from saomd.banner_pool where banner_id=%s", (bid,)
                ).fetchone()["n"]
                if int(count) != len(pool):
                    raise RuntimeError(f"{bid}: pool verification failed")

                applied.append({
                    "id": bid, "source_target_id": sid, "art_file": art,
                    "mode": c["mode"], "free": bool(c.get("free")),
                    "status": "saved_to_database", "pool_rows": len(pool),
                })

    args.report.parent.mkdir(parents=True, exist_ok=True)
    payload = {
        "schema_version": 1,
        "database_write": True,
        "contracts_seen": len(contracts),
        "saved_to_database": sum(x["status"]=="saved_to_database" for x in applied),
        "skipped_historical_verified": sum(x["status"]=="skipped_historical_verified" for x in applied),
        "entries": applied,
    }
    args.report.write_text(json.dumps(payload, indent=2)+"\n", encoding="utf-8")
    print(json.dumps({k:v for k,v in payload.items() if k!="entries"}, indent=2))
    print(f"Report: {args.report}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
