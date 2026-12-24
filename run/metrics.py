#!/usr/bin/env python3
"""Build out/metrics.json from the mart and the analysis CSVs."""
import json, os, sys
import pandas as pd, duckdb
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "out")


def rd(n): return pd.read_csv(os.path.join(OUT, n + ".csv"))


def main():
    con = duckdb.connect(os.environ.get("CR_DB", os.path.join(ROOT, "run", "creditrisk.duckdb")), read_only=True)
    pack = {m: (float(v), u) for m, v, u in con.execute(
        "SELECT Metric, Value, Unit FROM mart.PackSummary").fetchall()}
    gates = con.execute("SELECT Gate, Status, Actual FROM mart.ValidationResult ORDER BY GateOrder").fetchall()
    con.close()
    g = rd("03_grade_pd_lgd").set_index("Grade")
    el = rd("05_expected_loss").set_index("Grade")
    dq = rd("06_dq_checks")
    cov = rd("07_sampling_coverage").iloc[0]
    ew = rd("06_early_warning")
    vc = rd("01_vintage_curves").set_index(["VintageYear", "MonthsOnBook"])
    m = {
        "loans": int(pack["Loans in book"][0]),
        "funded": pack["Funded amount in book"][0],
        "dr12": pack["Default rate at 12 months on book"][0],
        "dr24": pack["Default rate at 24 months on book"][0],
        "defaults_total": int(pack["Defaulted loans (terminal)"][0]),
        "loss": pack["Loss on defaulted loans"][0],
        "lgd": pack["Loss given default (average)"][0],
        "loss_rate": pack["Observed loss rate on the book"][0],
        "pd_a": float(g.loc["A", "pd_24m_pct"]), "pd_g": float(g.loc["G", "pd_24m_pct"]),
        "lgd_a": float(g.loc["A", "lgd_pct"]), "lgd_g": float(g.loc["G", "lgd_pct"]),
        "el_a": float(el.loc["A", "el_rate_pct"]), "el_g": float(el.loc["G", "el_rate_pct"]),
        "dq_checks": int(len(dq)), "dq_pass": int((dq.status == "PASS").sum()),
        "dq_warn": int((dq.status == "WARN").sum()), "dq_fail": int((dq.status == "FAIL").sum()),
        "gates": len(gates), "gate_fail": sum(1 for x in gates if x[1] == "FAIL"),
        "gate_warn": sum(1 for x in gates if x[1] == "WARN"),
        "defaults_no_date": int([x[2] for x in gates if x[0] == "G5"][0]),
        "sampled_loans": int(cov.sampled_loans), "avg_loan": float(cov.avg_loan_size),
        "missing_dti_pct": float(cov.missing_dti_pct),
        "first_issue": str(cov.first_issue_date), "last_issue": str(cov.last_issue_date),
        "bad_id_rows": int(dq.set_index("check_id").loc[13, "actual"]),
        "flagged_vintages": int((ew.flag == "FLAG").sum()),
        "vintages_12m": int(len(ew)),
        "cum24_2013": float(vc.loc[(2013, 24), "cum_default_rate_pct"]),
        "cum24_2016": float(vc.loc[(2016, 24), "cum_default_rate_pct"]),
        "cum12_2013": float(vc.loc[(2013, 12), "cum_default_rate_pct"]),
        "cum12_2017": float(vc.loc[(2017, 12), "cum_default_rate_pct"]),
    }
    with open(os.path.join(OUT, "metrics.json"), "w") as f:
        json.dump(m, f, indent=2, sort_keys=True)
    print(json.dumps(m, indent=2, sort_keys=True))


if __name__ == "__main__":
    main()
