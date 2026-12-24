#!/usr/bin/env python3
"""Generate the monthly credit risk pack from the mart.

Run by the SQL Server Agent job (step 2) after usp_BuildMonthlyRiskPack has
refreshed the mart and the validation gates have passed.

    python monthly_pack.py --server SQLPROD01 --database CreditRisk --out ./output
    python monthly_pack.py --engine duckdb --db run/creditrisk.duckdb --out ./output

Output
    output/<yyyy-mm>_credit_risk_pack.html   the pack a reviewer reads
    output/<yyyy-mm>_credit_risk_pack.csv    the same numbers, for the archive

The pack is written to the output folder with status PENDING REVIEW. It is not
distributed by this script: a named reviewer signs the checklist in
automation/REVIEW-CHECKLIST.md and only then is the file released.
"""
import argparse
import datetime as dt
import html
import os
import sys

TEMPLATE = """<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<title>Credit risk pack - {as_of}</title>
<style>
 body {{ font-family: -apple-system, "Segoe UI", Arial, sans-serif; color:#1f2933; margin:0; padding:32px 40px; }}
 h1 {{ font-size:22px; margin:0 0 4px; }}
 h2 {{ font-size:14px; text-transform:uppercase; letter-spacing:.08em; color:#6b7280; margin:28px 0 8px; }}
 .sub {{ color:#6b7280; font-size:13px; }}
 table {{ border-collapse:collapse; width:100%; font-size:13px; }}
 th, td {{ text-align:left; padding:6px 10px; border-bottom:1px solid #e5e7eb; }}
 th {{ background:#f8fafc; font-weight:600; color:#374151; }}
 td.num, th.num {{ text-align:right; font-variant-numeric: tabular-nums; }}
 .flag {{ color:#c0392b; font-weight:600; }}
 .pass {{ color:#2a9d8f; }}
 .warn {{ color:#b45309; }}
 .box {{ border:1px solid #e5e7eb; border-left:4px solid #1f4e79; padding:12px 16px; margin:20px 0; background:#fbfdff; }}
 .sign td {{ border:1px solid #d1d5db; height:34px; }}
 .foot {{ margin-top:28px; color:#6b7280; font-size:11px; }}
</style></head><body>
<h1>Monthly credit risk pack</h1>
<div class="sub">Cut-off {as_of} &middot; generated {generated} &middot; run #{run_id} &middot;
status <strong>{run_status}</strong> &middot; <strong>{review_status}</strong></div>

<div class="box">
<strong>What this pack is.</strong> A monthly read of the loan book built from the warehouse at a fixed
cut-off date. Default is measured as the last payment falling within the exposure window; it is a proxy
for the charge-off date, not the charge-off date itself. Figures come from the shipped SQL in
<code>sql/</code>; nothing here is typed by hand.
</div>

<h2>Book summary</h2>
<table><tr><th>Metric</th><th class="num">Value</th><th>Unit</th></tr>
{kpi_rows}
</table>

<h2>Vintage performance at 24 months on book</h2>
<table><tr><th>Vintage</th><th class="num">Loans</th><th class="num">Defaults</th><th class="num">Cumulative default rate</th></tr>
{vintage_rows}
</table>

<h2>Validation gates</h2>
<table><tr><th>Gate</th><th>Rule</th><th>Severity</th><th>Expected</th><th>Actual</th><th>Status</th></tr>
{gate_rows}
</table>

<h2>Items for the reviewer</h2>
{exceptions}

<h2>Sign-off</h2>
<table class="sign"><tr><th style="width:34%">Role</th><th style="width:33%">Name</th><th>Date</th></tr>
<tr><td>Prepared (automated run)</td><td>usp_BuildMonthlyRiskPack</td><td>{as_of}</td></tr>
<tr><td>Reviewed</td><td></td><td></td></tr>
<tr><td>Released to distribution</td><td></td><td></td></tr>
</table>

<div class="foot">Source: LendingClub accepted loans, public extract 2007-2018Q4, 30% deterministic sample.
Portfolio project on public data; not client work.</div>
</body></html>
"""


def query_duckdb(db, sql):
    import duckdb
    con = duckdb.connect(db, read_only=True)
    cur = con.execute(sql)
    cols = [d[0] for d in cur.description]
    rows = cur.fetchall()
    con.close()
    return cols, rows


def query_sqlserver(server, database, sql):
    import pyodbc
    con = pyodbc.connect(
        "DRIVER={ODBC Driver 18 for SQL Server};SERVER=%s;DATABASE=%s;Trusted_Connection=yes;"
        "TrustServerCertificate=yes" % (server, database))
    cur = con.cursor().execute(sql)
    cols = [d[0] for d in cur.description]
    rows = cur.fetchall()
    con.close()
    return cols, rows


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--engine", default="sqlserver", choices=["sqlserver", "duckdb"])
    ap.add_argument("--server", default="localhost")
    ap.add_argument("--database", default="CreditRisk")
    ap.add_argument("--db", default="run/creditrisk.duckdb")
    ap.add_argument("--out", default="output")
    args = ap.parse_args()

    q = (lambda s: query_duckdb(args.db, s)) if args.engine == "duckdb" else (
        lambda s: query_sqlserver(args.server, args.database, s))

    _, run = q("SELECT TOP 1 RunId, AsOfDate, Status, FinishedAt FROM ctl.RunLog ORDER BY RunId DESC"
               if args.engine == "sqlserver" else
               "SELECT RunId, AsOfDate, Status, FinishedAt FROM ctl.RunLog ORDER BY RunId DESC LIMIT 1")
    run_id, as_of, run_status, finished = run[0]
    if run_status != "SUCCESS":
        print("Run %s is %s: refusing to generate a pack from an unsuccessful run." % (run_id, run_status))
        return 2

    _, kpi = q("SELECT Metric, Value, Unit FROM mart.PackSummary ORDER BY MetricOrder")
    _, vint = q("SELECT VintageQuarter, Loans, Defaults, CumDefaultRatePct FROM mart.VintageSnapshot "
                "WHERE MonthsOnBook = 24 ORDER BY VintageQuarter")
    _, gates = q("SELECT Gate, Rule, Severity, Expected, Actual, Status FROM mart.ValidationResult "
                 "ORDER BY GateOrder")

    kpi_rows = "".join(
        '<tr><td>%s</td><td class="num">%s</td><td>%s</td></tr>' % (
            html.escape(str(m)), "{:,.2f}".format(float(v)), html.escape(str(u))) for m, v, u in kpi)
    vintage_rows = "".join(
        '<tr><td>%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%.2f%%</td></tr>' % (
            vq, "{:,}".format(int(l)), "{:,}".format(int(d)), float(r)) for vq, l, d, r in vint)
    gate_rows = "".join(
        '<tr><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td class="%s">%s</td></tr>' % (
            g, html.escape(str(rule)), sev, html.escape(str(exp)), html.escape(str(act)),
            "pass" if st == "PASS" else ("warn" if st == "WARN" else "flag"), st)
        for g, rule, sev, exp, act, st in gates)

    warns = [g for g in gates if g[5] != "PASS"]
    if warns:
        exceptions = "<ul>" + "".join(
            "<li><strong>%s</strong>: %s (actual %s). %s</li>" % (
                g[0], html.escape(str(g[1])), html.escape(str(g[4])),
                "Investigate before release." if g[5] == "FAIL" else
                "Known characteristic; confirm it has not moved materially since last month.")
            for g in warns) + "</ul>"
    else:
        exceptions = "<p>No gate warnings or failures at this cut-off.</p>"
    exceptions += ("<p>Reviewer must also confirm: the cut-off date is the intended month, the number of "
                   "loans in book moved by less than 10% against last month, and any vintage whose 12-month "
                   "default rate is flagged in <code>out/06_early_warning.csv</code> is explained in the "
                   "covering note.</p>")

    os.makedirs(args.out, exist_ok=True)
    stamp = str(as_of)[:7]
    path = os.path.join(args.out, "%s_credit_risk_pack.html" % stamp)
    with open(path, "w") as f:
        f.write(TEMPLATE.format(
            as_of=as_of, generated=dt.datetime.now().strftime("%Y-%m-%d %H:%M"),
            run_id=run_id, run_status=run_status, review_status="PENDING REVIEW",
            kpi_rows=kpi_rows, vintage_rows=vintage_rows, gate_rows=gate_rows, exceptions=exceptions))
    csv_path = os.path.join(args.out, "%s_credit_risk_pack.csv" % stamp)
    with open(csv_path, "w") as f:
        f.write("metric,value,unit\n")
        for m, v, u in kpi:
            f.write("%s,%.2f,%s\n" % (m, float(v), u))
    print("wrote", path)
    print("wrote", csv_path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
