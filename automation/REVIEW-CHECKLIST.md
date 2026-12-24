# Monthly risk pack - human review checklist

The job writes `output/<yyyy-mm>_credit_risk_pack.html` with status **PENDING REVIEW**.
Nobody outside the team sees it until a named reviewer completes this list.

| # | Check | Why it matters | Pass condition |
|---|---|---|---|
| 1 | Cut-off date is the intended month | A run with the wrong `@AsOfDate` produces a plausible but wrong pack | `AsOfDate` equals the month being reported |
| 2 | Run status is SUCCESS and the run id is today's | A FAILED run must never be distributed | `ctl.RunLog` latest row is SUCCESS |
| 3 | All validation gates PASS, or every WARN is explained in the covering note | Gates catch a broken load before a reader does | no FAIL; WARNs listed in the note |
| 4 | Loans in book within 10% of last month | A sudden jump usually means a duplicate load | compare with the previous pack |
| 5 | Vintage table shows the same number of quarters as last month, plus one | A missing quarter means a silent filter | count the rows |
| 6 | Any early-warning FLAG has a written explanation | The flag is the only month-to-month signal | `06_early_warning.csv` reviewed |
| 7 | Sample statement and the definition of default are still accurate | The pack is read out of context | text unchanged |
| 8 | Sign-off block completed in the HTML | Audit trail | three rows filled |

Escalation: if check 1, 2, 3 or 4 fails, do not release. Re-run the procedure with
the correct cut-off, or open an incident with the data engineering owner.
