#!/usr/bin/env python3
"""Automatically research recovered SAOMD Scout banners from public historical pages.

This harvester is evidence-first. It may discover pages and extract candidate facts,
but it never marks a candidate fact as historically verified by itself.

Outputs:
- generated/historical_research_report.json
- generated/historical_research_report.csv
- generated/historical_research_evidence/<source_id>.json

Use --online to allow public-web discovery/fetching. Without --online the command
still inventories existing repository research and known source URLs deterministically.
"""
from __future__ import annotations

import argparse
import csv
import html
import io
import json
import re
import sys
import time
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import parse_qs, quote_plus, unquote, urlparse

ROOT = Path(__file__).resolve().parents[1]

try:
    import httpx
except ImportError:  # pragma: no cover
    httpx = None

UA = "SAOMD-Historical-Restoration/1.0 (+personal archival research)"
SEARCH_URL = "https://html.duckduckgo.com/html/?q={query}"

STAR_RATE_RE = re.compile(
    r"(?:(?:★|☆)\s*)?([23456])\s*(?:★|☆|star(?:s)?)?\s*"
    r"(?:rate|rarity|chance|probability|出現率|提供割合)?\s*[:：=\-]?\s*"
    r"(\d+(?:\.\d+)?)\s*%",
    re.I,
)
PRICE_PATTERNS = [
    # Keep the 1x matcher from matching the second digit inside "11x".
    ("single", re.compile(r"(?:(?:single|(?<!\d)1\s*x|(?<!\d)1x|(?<!\d)1\s*draw|(?<!\d)1\s*scout)[^\d]{0,30})(\d{1,4})\s*(?:md|diamond|memory\s*diamond)?", re.I)),
    ("eleven", re.compile(r"(?:(?:11\s*x|11x|11\s*draw|11\s*scout)[^\d]{0,30})(\d{1,4})\s*(?:md|diamond|memory\s*diamond)?", re.I)),
]
STEP_RE = re.compile(
    r"(?:step\s*([1-9]\d?))[^\n]{0,100}?(\d{1,4})\s*(?:md|diamond|memory\s*diamond)",
    re.I,
)
GUARANTEE_RE = re.compile(r"(?i)(guarantee(?:d)?|確定|guaranteed\s+(?:★|☆)?[456]|one\s+(?:★|☆)?[456])")
FREE_RE = re.compile(r"(?i)(?:free\s+(?:scout|draw|11x|10x)|(?:scout|draw|11x|10x)\s+free|無料(?:スカウト|ガチャ)|0\s*(?:MD|Memory\s*Diamonds?))")


class TextParser(HTMLParser):
    def __init__(self):
        super().__init__()
        self.parts = []
    def handle_data(self, data):
        if data.strip():
            self.parts.append(data.strip())
    def text(self):
        return "\n".join(self.parts)


class LinkParser(HTMLParser):
    def __init__(self):
        super().__init__()
        self.links = []
    def handle_starttag(self, tag, attrs):
        if tag != "a":
            return
        href = dict(attrs).get("href")
        if href:
            self.links.append(href)


def load_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def clean_text(raw_html: str) -> str:
    parser = TextParser()
    parser.feed(raw_html)
    text = html.unescape(parser.text())
    text = re.sub(r"[ \t]+", " ", text)
    text = re.sub(r"\n{3,}", "\n\n", text)
    return text


def source_urls_from_research(directory: Path):
    urls = {}
    titles = {}
    for path in sorted(directory.glob("*.json")):
        raw = load_json(path)
        family = raw.get("family")
        for variant in raw.get("variants", []):
            sid = variant.get("source_target_id")
            if isinstance(sid, int):
                titles.setdefault(sid, variant.get("title") or family)
        for source in raw.get("sources", []):
            if not isinstance(source, dict):
                continue
            url = source.get("url")
            if not isinstance(url, str) or not url.startswith(("http://", "https://")):
                continue
            # Family-level sources are useful for every variant in that family.
            for variant in raw.get("variants", []):
                sid = variant.get("source_target_id")
                if isinstance(sid, int):
                    urls.setdefault(sid, set()).add(url)
    return {k: sorted(v) for k, v in urls.items()}, titles


def targets_from_art(art_index: Path):
    out = {}
    for row in load_json(art_index):
        if row.get("kind") != "scout_top":
            continue
        name = row.get("name")
        if not isinstance(name, str):
            continue
        m = re.match(r"^(\d+)_scout_top(?:_s)?\.png$", name)
        if not m:
            continue
        sid = int(m.group(1))
        out.setdefault(sid, {"source_target_id": sid, "art_files": []})
        if name not in out[sid]["art_files"]:
            out[sid]["art_files"].append(name)
    for row in out.values():
        row["art_files"].sort()
    return [out[k] for k in sorted(out)]


def normalize_ddg_link(href: str):
    if href.startswith("//"):
        href = "https:" + href
    parsed = urlparse(href)
    if "duckduckgo.com" in parsed.netloc:
        qs = parse_qs(parsed.query)
        if "uddg" in qs and qs["uddg"]:
            return unquote(qs["uddg"][0])
        return None
    if parsed.scheme in ("http", "https"):
        return href
    return None


def search_web(client, query: str, max_results: int):
    url = SEARCH_URL.format(query=quote_plus(query))
    r = client.get(url)
    r.raise_for_status()
    parser = LinkParser()
    parser.feed(r.text)
    found = []
    seen = set()
    for href in parser.links:
        resolved = normalize_ddg_link(href)
        if not resolved or resolved in seen:
            continue
        host = urlparse(resolved).netloc.lower()
        if not host or "duckduckgo.com" in host:
            continue
        seen.add(resolved)
        found.append(resolved)
        if len(found) >= max_results:
            break
    return found


def extract_candidates(text: str):
    rarity = {}
    for star, pct in STAR_RATE_RE.findall(text):
        value = float(pct)
        if 0 < value <= 100:
            rarity.setdefault(f"{star}_star", []).append(value)

    prices = {}
    for label, pattern in PRICE_PATTERNS:
        values = []
        for m in pattern.finditer(text):
            value = int(m.group(1))
            if 0 < value <= 2000:
                values.append(value)
        if values:
            prices[label] = sorted(set(values))

    steps = {}
    for step, cost in STEP_RE.findall(text):
        s = int(step); c = int(cost)
        if 1 <= s <= 100 and 0 < c <= 2000:
            steps.setdefault(str(s), []).append(c)
    steps = {k: sorted(set(v)) for k, v in steps.items()}

    guarantee_hits = []
    for m in GUARANTEE_RE.finditer(text):
        lo = max(0, m.start() - 80); hi = min(len(text), m.end() + 140)
        snippet = re.sub(r"\s+", " ", text[lo:hi]).strip()
        if snippet and snippet not in guarantee_hits:
            guarantee_hits.append(snippet[:300])
        if len(guarantee_hits) >= 20:
            break

    free_hits = []
    for m in FREE_RE.finditer(text):
        lo = max(0, m.start() - 80); hi = min(len(text), m.end() + 120)
        snippet = re.sub(r"\s+", " ", text[lo:hi]).strip()
        if snippet and snippet not in free_hits:
            free_hits.append(snippet[:300])
        if len(free_hits) >= 20:
            break

    return {
        "rarity_rate_candidates": {k: sorted(set(v)) for k, v in rarity.items()},
        "price_candidates": prices,
        "step_cost_candidates": steps,
        "guarantee_text_candidates": guarantee_hits,
        "free_scout_candidates": free_hits,
    }


def merge_candidates(pages):
    merged = {
        "rarity_rate_candidates": {},
        "price_candidates": {},
        "step_cost_candidates": {},
        "guarantee_text_candidates": [],
        "free_scout_candidates": [],
    }
    for page in pages:
        c = page.get("candidates") or {}
        for group in ("rarity_rate_candidates", "price_candidates", "step_cost_candidates"):
            for k, values in (c.get(group) or {}).items():
                merged[group].setdefault(k, [])
                merged[group][k] = sorted(set(merged[group][k] + list(values)))
        for field in ("guarantee_text_candidates", "free_scout_candidates"):
            for text in c.get(field) or []:
                if text not in merged[field]:
                    merged[field].append(text)
    return merged


def completeness(merged):
    rarity = merged["rarity_rate_candidates"]
    prices = merged["price_candidates"]
    has_standard_rarity = all(k in rarity for k in ("2_star", "3_star", "4_star"))
    has_prices = "single" in prices and "eleven" in prices
    has_steps = bool(merged["step_cost_candidates"])
    has_guarantee = bool(merged["guarantee_text_candidates"])
    found = []
    missing = []
    for label, ok in [
        ("base_rarity_rates", has_standard_rarity),
        ("single_and_11x_prices", has_prices),
        ("step_cost_evidence", has_steps),
        ("guarantee_text_evidence", has_guarantee),
    ]:
        (found if ok else missing).append(label)
    return found, missing


def write_csv(path: Path, rows):
    fields = [
        "source_target_id", "title", "status", "pages_fetched", "search_results",
        "found", "missing", "evidence_file", "errors",
    ]
    buf = io.StringIO()
    w = csv.DictWriter(buf, fieldnames=fields, extrasaction="ignore")
    w.writeheader()
    for row in rows:
        cooked = dict(row)
        for k in ("found", "missing", "errors"):
            cooked[k] = "; ".join(cooked.get(k) or [])
        w.writerow(cooked)
    path.write_text(buf.getvalue(), encoding="utf-8")


def run(args):
    known_urls, titles = source_urls_from_research(args.research)
    targets = targets_from_art(args.art_index)
    args.output_dir.mkdir(parents=True, exist_ok=True)
    evidence_dir = args.output_dir / "historical_research_evidence"
    evidence_dir.mkdir(parents=True, exist_ok=True)

    if args.online and httpx is None:
        raise RuntimeError("httpx is required for --online mode")

    client = None
    if args.online:
        client = httpx.Client(
            headers={"User-Agent": UA, "Accept": "text/html,application/xhtml+xml"},
            follow_redirects=True,
            timeout=args.timeout,
        )

    rows = []
    try:
        for target in targets:
            sid = target["source_target_id"]
            title = titles.get(sid)
            urls = list(known_urls.get(sid, []))
            search_results = []
            errors = []

            if client is not None:
                queries = [
                    f'"Sword Art Online Memory Defrag" "{sid}" scout rates',
                    f'"SAO Memory Defrag" "{sid}" gacha rates',
                ]
                if title:
                    queries.insert(0, f'"Sword Art Online Memory Defrag" "{title}" rates')
                for q in queries[: args.max_queries]:
                    try:
                        for url in search_web(client, q, args.max_search_results):
                            if url not in urls and url not in search_results:
                                search_results.append(url)
                    except Exception as exc:
                        errors.append(f"search {q}: {type(exc).__name__}: {exc}")
                    if args.delay:
                        time.sleep(args.delay)

            fetch_urls = (urls + search_results)[: args.max_pages]
            pages = []
            if client is not None:
                for url in fetch_urls:
                    page = {"url": url}
                    try:
                        r = client.get(url)
                        r.raise_for_status()
                        ctype = r.headers.get("content-type", "")
                        if "html" not in ctype and "text" not in ctype:
                            page["status"] = "unsupported_content_type"
                            page["content_type"] = ctype
                        else:
                            text = clean_text(r.text)
                            page["status"] = "fetched"
                            page["final_url"] = str(r.url)
                            page["title_hint"] = text[:200].replace("\n", " ")
                            page["candidates"] = extract_candidates(text)
                            # Keep bounded snippets only, never archive entire pages.
                            page["text_sample"] = text[:3000]
                    except Exception as exc:
                        page["status"] = "fetch_error"
                        page["error"] = f"{type(exc).__name__}: {exc}"
                        errors.append(f"fetch {url}: {page['error']}")
                    pages.append(page)
                    if args.delay:
                        time.sleep(args.delay)

            merged = merge_candidates(pages)
            found, missing = completeness(merged)
            evidence = {
                "schema_version": 1,
                "source_target_id": sid,
                "art_files": target["art_files"],
                "title": title,
                "known_source_urls": urls,
                "search_result_urls": search_results,
                "online": bool(args.online),
                "pages": pages,
                "merged_candidates": merged,
                "found": found,
                "missing": missing,
                "errors": errors,
                "safety_rule": "Candidate facts require corroboration/structured promotion before becoming an executable historical contract.",
            }
            ev_path = evidence_dir / f"{sid}.json"
            ev_path.write_text(json.dumps(evidence, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

            status = "evidence_found" if found else ("searched_no_evidence" if args.online else "inventory_only")
            rows.append({
                "source_target_id": sid,
                "title": title or "",
                "status": status,
                "pages_fetched": sum(p.get("status") == "fetched" for p in pages),
                "search_results": len(search_results),
                "found": found,
                "missing": missing,
                "evidence_file": str(ev_path.relative_to(ROOT)).replace("\\", "/"),
                "errors": errors,
            })
    finally:
        if client is not None:
            client.close()

    report = {
        "schema_version": 1,
        "purpose": "Automatic discovery/extraction of candidate historical SAOMD Scout evidence.",
        "online": bool(args.online),
        "summary": {
            "targets": len(rows),
            "with_candidate_evidence": sum(r["status"] == "evidence_found" for r in rows),
            "searched_no_evidence": sum(r["status"] == "searched_no_evidence" for r in rows),
            "inventory_only": sum(r["status"] == "inventory_only" for r in rows),
        },
        "entries": rows,
    }
    json_path = args.output_dir / "historical_research_report.json"
    csv_path = args.output_dir / "historical_research_report.csv"
    json_path.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    write_csv(csv_path, rows)
    print(json.dumps(report["summary"], indent=2))
    print(f"JSON: {json_path}")
    print(f"CSV:  {csv_path}")
    return 0


def main(argv=None):
    p = argparse.ArgumentParser()
    p.add_argument("--art-index", type=Path, default=ROOT / "catalog" / "extracted_art_index.json")
    p.add_argument("--research", type=Path, default=ROOT / "catalog" / "historical_research")
    p.add_argument("--output-dir", type=Path, default=ROOT / "generated")
    p.add_argument("--online", action="store_true", help="Search and fetch public historical pages")
    p.add_argument("--max-queries", type=int, default=3)
    p.add_argument("--max-search-results", type=int, default=5)
    p.add_argument("--max-pages", type=int, default=10)
    p.add_argument("--timeout", type=float, default=15.0)
    p.add_argument("--delay", type=float, default=0.15)
    args = p.parse_args(argv)
    try:
        return run(args)
    except (OSError, ValueError, RuntimeError, json.JSONDecodeError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
