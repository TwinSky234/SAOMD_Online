#!/usr/bin/env python3
"""Run the complete local SAOMD historical Scout automation pipeline."""
from __future__ import annotations
import argparse
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def run(cmd):
    print("+", " ".join(str(x) for x in cmd), flush=True)
    p = subprocess.run(cmd, cwd=ROOT)
    if p.returncode:
        raise SystemExit(p.returncode)

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--offline", action="store_true", help="Skip public-web search/fetching")
    args=p.parse_args()
    harvest=[sys.executable, str(ROOT/"tools"/"harvest_historical_research.py")]
    if not args.offline:
        harvest.append("--online")
    run(harvest)
    run([sys.executable, str(ROOT/"tools"/"auto_historical_population.py")])
    run([sys.executable, str(ROOT/"tools"/"build_standard_fallbacks.py")])
    print("\nDone.")
    print("Research report: generated/historical_research_report.csv")
    print("Population report: generated/historical_population_report.csv")
    print("Population SQL: generated/historical_verified_population.sql")
    print("Automatic Scout report: generated/automatic_scout_population_report.json")
    print("Automatic Scout SQL: generated/automatic_scout_population.sql")
    print("Automatic contracts: generated/automatic_scout_contracts/")
    return 0

if __name__=="__main__":
    raise SystemExit(main())
