#!/usr/bin/env python3
"""Execute the shipped T-SQL (data-quality controls + analysis) on DuckDB and
write one CSV per query plus out/metrics.json.

Every figure and every number in the README is produced from these CSVs.
Usage:  python3 run/run_analysis.py --db run/creditrisk.duckdb --out out
"""
import argparse
import glob
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--db", default=os.path.join(ROOT, "run", "creditrisk.duckdb"))
    ap.add_argument("--out", default=os.path.join(ROOT, "out"))
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)

    con = kit.connect.__globals__["duckdb"].connect(args.db)
    con.execute("SET memory_limit='700MB'; SET threads=1;")

    files = [os.path.join(ROOT, "sql", "06_dq_checks.sql")]
    files += sorted(glob.glob(os.path.join(ROOT, "sql", "analysis", "*.sql")))
    written = []
    for path in files:
        name = os.path.splitext(os.path.basename(path))[0]
        cur = kit.run_script(con, path)
        if cur is None:
            raise SystemExit("no result set from " + path)
        df = cur.df()
        out = os.path.join(args.out, name + ".csv")
        df.to_csv(out, index=False, float_format="%.4f")
        print("%-45s %5d rows -> %s" % (name, len(df), out))
        written.append(name)

    with open(os.path.join(args.out, "queries.json"), "w") as f:
        json.dump(written, f, indent=2)
    con.close()


if __name__ == "__main__":
    main()
