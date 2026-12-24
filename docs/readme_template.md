# LendingClub credit risk: vintage curves and a monthly monitoring pack

**A risk pack that builds itself: SQL Server Agent job, stored procedure, validation gates, generated report, human sign-off.**

SQL Server 2022 · T-SQL · star schema · automated monthly pack · Power BI specification · DAX

> **Portfolio project on public data.** Not client work and not employment history. Built on the public
> LendingClub accepted-loans extract to show the whole loop: model, measure, automate, review.

---

## The ask

> **From:** Head of Credit Risk
> **Subject:** monthly pack, and stop building it by hand
>
> Every month someone rebuilds the vintage table in Excel, and every month the numbers move for
> reasons nobody can explain. I want one definition of default, one pack that produces itself on a
> schedule, a gate that refuses to publish when the load looks wrong, and a named person who signs
> before it goes out. If a vintage is deteriorating I want to know from the pack, not from a complaint.

## What the pack does

| Stage | Artifact | What it does |
|---|---|---|
| 1. Load | `sql/03_load_staging.sql`, `03b_sample_staging.sql` | loads the extract, types it once, takes the documented sample |
| 2. Model | `sql/04_warehouse_ddl.sql`, `05_etl_warehouse.sql` | star schema, exposure months, default timing, LGD |
| 3. Mart | `sql/07_mart_views.sql`, `08_mart_load.sql` | vintage snapshot, pack summary, validation gates |
| 4. Orchestrate | `sql/proc_usp_BuildMonthlyRiskPack.sql` | transaction, run log, gates, `THROW` on failure |
| 5. Schedule | `sql/agent_job_credit_risk_monthly.sql` | Agent job, day 3 at 06:00, one retry, operator notification |
| 6. Report | `automation/monthly_pack.py` | renders the HTML pack and the CSV archive |
| 7. Review | `automation/REVIEW-CHECKLIST.md` | eight checks and a sign-off block before release |

## Headline numbers (cut-off 2018-12-31)

| Measure | Value |
|---|---|
| Loans in the sampled book | {loans:,} |
| Funded amount | ${funded:,.0f} |
| Default rate at 12 months on book | {dr12:.2f}% |
| Default rate at 24 months on book | {dr24:.2f}% |
| Defaulted loans (terminal status) | {defaults_total:,} |
| Loss on defaulted loans | ${loss:,.0f} |
| Loss given default (average) | {lgd:.2f}% |
| Observed loss rate on the book | {loss_rate:.2f}% |

**What the numbers say.** Risk separates cleanly by grade: {pd_a:.2f}% default at 24 months in grade A
against {pd_g:.2f}% in grade G, with loss severity rising from {lgd_a:.2f}% to {lgd_g:.2f}%. Expected loss
runs from {el_a:.2f}% of exposure in grade A to {el_g:.2f}% in grade G. Vintage quality drifted upward
through the sample: the 2013 vintage reached {cum24_2013:.2f}% cumulative default by month 24, the 2016
vintage {cum24_2016:.2f}%. At the cut-off, none of the {vintages_12m} quarters with 12 months of
exposure breached the early-warning gate, which is a result worth stating as plainly as a breach.

## Data and sampling

| Item | Detail |
|---|---|
| Dataset | LendingClub accepted loans, public extract `accepted_2007_to_2018Q4.csv` (Kaggle `wordsforthewise/lending-club`) |
| Rows in the file | 2,260,701 loans, 151 columns |
| Columns staged | 34 (see `data/README.md`) |
| Population | loans issued 2013-01 to 2017-12: 1,669,524 loans |
| Sample | `CAST(RIGHT(id,1) AS INT) % 4 = 0` -> {sampled_loans:,} loans (30.0% of the population) |
| Why this rule | deterministic and portable: the same rule returns the same loans in SQL Server and in the reference run, and it favours no vintage, grade or purpose |
| Date pulled | 2026-12-24 |
| Excluded | {bad_id_rows} rows with a non-numeric loan id (control 13) |

## Model

```
DimDate ──┐   DimGrade ──┐   DimPurpose ──┐   DimState ──┐   DimTerm ──┐   DimLoanStatus ──┐
          └──────────────┴─────────────────┴──────────────┴────────────┴───────────────────┴── FactLoans (one row per loan)
                                                                                                  │
                                                                    mart.VintageSnapshot  ◄────────┘
                                                                    mart.PackSummary
                                                                    mart.ValidationResult
```

Definitions that decide every number:

- **Default** = terminal status `Charged Off` or `Default`. Delinquency is reported separately and never
  folded into default.
- **Default timing** = months from issue to the last payment date. The extract has no charge-off date, so
  the last payment is the proxy; this understates time-to-default by the collection lag.
- **Exposure months** = months from issue to the cut-off, capped at the loan term. The vintage curve only
  lets a vintage enter at month *m* when it is at least *m* months old, which is what stops young vintages
  from looking safe.
- **LGD** = 1 - (principal recovered + recoveries) / funded amount, floored at zero.
- **Expected loss** = PD(24m) x LGD x exposure. A multiplication of observed rates, not a model.

## Automation

**Schedule.** SQL Server Agent job `CreditRisk - Monthly Risk Pack`, day 3 of each month at 06:00 server
time. Agent cannot express "third business day", so the job runs on day 3 and the reviewer holds
distribution to the next business day when day 3 falls on a weekend.

**Failure handling.**
- The procedure runs inside a transaction: a failure rolls the mart back, so the previous month's pack
  stays readable.
- Every run writes to `ctl.RunLog` with `RUNNING` / `SUCCESS` / `FAILED`, the cut-off date, the row count
  and the error message.
- Any FAIL-severity gate raises an error, which fails the Agent step; the job retries once after 10
  minutes, then stops and notifies the operator.
- The report script refuses to render when the latest run is not `SUCCESS`.

**Validation gates.** Seven gates run on every refresh: loan count in range, 12-month default rate in
range, funded amount in range, missing grade under 1%, defaulted loans with no default date,
maximum months on book, and non-negative exposure. At this cut-off: {gates} gates, {gate_fail} FAIL,
{gate_warn} WARN (the WARN is {defaults_no_date} defaulted loans with no last-payment date, which are
counted in exposure but excluded from timing).

**Human review.** `automation/REVIEW-CHECKLIST.md` lists eight checks: cut-off correctness, run status,
gate results, book movement against last month, vintage completeness, early-warning flags explained,
definition text unchanged, sign-off block completed. The pack is generated with status
**PENDING REVIEW** and is released only after that sign-off.

**Committed sample output.** `automation/output/2018-12_credit_risk_pack.html` is a real run of the
generator against the DuckDB reference build of the same mart. It is the exact file the job would
produce, with the data cut-off of the public extract.

## Data-quality controls

{dq_checks} controls in `sql/06_dq_checks.sql`: {dq_pass} PASS, {dq_warn} WARN, {dq_fail} FAIL.
Warnings are known source characteristics (missing DTI {missing_dti_pct:.2f}% of loans, {defaults_no_date}
defaulted loans without a last-payment date, {bad_id_rows} non-numeric ids excluded at load).

## Findings in detail

### 1. Grade is the strongest single separator, and severity moves with it

![Grade PD and LGD](images/fig2_grade_pd_lgd.png)

### 2. Within a grade, DTI still separates risk

![Grade and DTI](images/fig3_grade_dti_matrix.png)

### 3. Expected loss by grade

![Expected loss](images/fig4_expected_loss.png)

### 4. Vintage curves

![Vintage curves](images/fig1_vintage_curves.png)

### 5. Where each vintage sits at the cut-off

![Delinquency funnel](images/fig5_delinquency_funnel.png)

### 6. Early warning

![Early warning](images/fig6_early_warning.png)

## The decision this drives

- **Price and cut on grade and DTI together.** Grade A below 10% DTI defaults at a fraction of grade A
  above 30%; the cut is the combination, not the letter.
- **Publish one default definition.** The pack's definition (terminal status, last payment as the timing
  proxy) replaces the spreadsheet variants.
- **Keep the early-warning gate at 25% over the trailing four quarters** and review it monthly; a quiet
  month is a finding too.
- **Stop the distribution when a gate fails.** The gate exists to make that automatic.

## Repository layout

```
sql/                       DDL, load, ETL, mart views, DQ controls, procedure, Agent job, analysis
dax/measures.dax           DAX measures with definitions
docs/report-spec.md        Power BI build specification
docs/parity.md             SQL Server artifacts vs the DuckDB reference run
automation/monthly_pack.py report generator (SQL Server via pyodbc, or DuckDB for the sample)
automation/REVIEW-CHECKLIST.md  the human gate
automation/output/         committed sample pack (2018-12)
run/                       portable harness: build, run, figures, metrics, README
out/                       query results and metrics.json
images/                    preview figures
data/README.md             source, columns, sampling
```

## Reproducing it

**SQL Server 2022**

1. Cut the 34 columns from the Kaggle file into `C:\LendingClub\loans_extract.csv` (list in `data/README.md`).
2. Run `sql/01_create_database.sql`, `02_staging_ddl.sql`, `03_load_staging.sql`, `03b_sample_staging.sql`.
3. Run `04_warehouse_ddl.sql`, `04c_mart_ddl.sql`, `05_etl_warehouse.sql`, `06_dq_checks.sql`.
4. Run `07_mart_views.sql`, `08_mart_load.sql` (or `EXEC dbo.usp_BuildMonthlyRiskPack` after creating the procedure).
5. `python automation/monthly_pack.py --server <server> --database CreditRisk --out automation/output`.

**Without SQL Server** (what produced the figures and the sample pack here)

```bash
python3 -m pip install duckdb pandas matplotlib
python3 run/build_model.py --data ./data/raw/loans_extract.parquet
python3 run/run_analysis.py
python3 run/metrics.py
python3 run/make_figures.py
python3 run/build_readme.py
python3 automation/monthly_pack.py --engine duckdb --db run/creditrisk.duckdb --out automation/output
```

## Limits

- **No charge-off date.** Default timing uses the last payment date; time-to-default is understated by
  the collection lag, and {defaults_no_date} defaulted loans have no date at all.
- **Snapshot, not monthly performance.** A true month-by-month roll rate needs LendingClub's performance
  history file, which this extract does not include. The pack shows the snapshot funnel and cumulative
  vintage curves instead, and says so.
- **Selection through the sample.** A 30% deterministic sample is unbiased by construction, but it is
  still a sample: small vintage-quarter cells carry noise.
- **Terminal-status default only.** Loans that were ever 90 days late and then cured are not defaults
  here.
- **Expected loss is arithmetic**, not a calibrated model: no recovery timing, no discounting.
