#!/usr/bin/env python3
"""Build the CreditRisk warehouse and mart on DuckDB from the shipped T-SQL.

Steps (SQL Server equivalents in brackets):
  1. schemas ctl / mart                                  [01_create_database.sql]
  2. staging DDL                                         [02_staging_ddl.sql]
  3. raw extract load                                    [03_load_staging.sql - BULK INSERT]
  4. type + sample                                       [03b_sample_staging.sql, verbatim]
  5. warehouse and mart DDL                              [04, 04c]
  6. ETL                                                 [05_etl_warehouse.sql, verbatim]
  7. mart views                                          [07_mart_views.sql, verbatim]
  8. mart load                                           [08_mart_load.sql, verbatim]

Usage: python3 run/build_model.py --data /path/loans_extract.parquet
"""
import argparse
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SQL = os.path.join(ROOT, "sql")


def run_ddl(con, path):
    text = kit.t2d.load(path)
    for stmt in kit.t2d.split_statements(kit.ddl_to_duck(text)):
        con.execute(stmt)
    return text


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--data", default=os.path.join(ROOT, "data", "raw", "loans_extract.parquet"))
    ap.add_argument("--db", default=os.path.join(ROOT, "run", "creditrisk.duckdb"))
    args = ap.parse_args()

    con = kit.connect(args.db)
    con.execute("CREATE SCHEMA IF NOT EXISTS ctl")
    con.execute("CREATE SCHEMA IF NOT EXISTS mart")

    raw_ddl = run_ddl(con, os.path.join(SQL, "02_staging_ddl.sql"))
    n = kit.load_file(con, "stg_loans_raw", args.data, ddl_text=raw_ddl)
    print("loaded  stg_loans_raw        %9d rows" % n)

    kit.run_script(con, os.path.join(SQL, "03b_sample_staging.sql"))
    print("sampled stg_loans            %9d rows" % con.execute("SELECT count(*) FROM dbo.stg_loans").fetchone()[0])

    run_ddl(con, os.path.join(SQL, "04_warehouse_ddl.sql"))
    run_ddl(con, os.path.join(SQL, "04c_mart_ddl.sql"))
    kit.run_script(con, os.path.join(SQL, "05_etl_warehouse.sql"))
    for t in ("DimDate", "DimGrade", "DimPurpose", "DimState", "DimTerm", "DimLoanStatus", "FactLoans"):
        print("built   %-20s %9d rows" % (t, con.execute("SELECT count(*) FROM dbo.%s" % t).fetchone()[0]))

    for f in ("07_mart_views.sql", "08_mart_load.sql"):
        kit.run_script(con, os.path.join(SQL, f))
    for t in ("mart.VintageSnapshot", "mart.PackSummary", "mart.ValidationResult", "ctl.RunLog"):
        print("built   %-20s %9d rows" % (t, con.execute("SELECT count(*) FROM %s" % t).fetchone()[0]))
    con.close()


if __name__ == "__main__":
    main()
