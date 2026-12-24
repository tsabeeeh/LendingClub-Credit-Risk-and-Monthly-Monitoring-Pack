# SQL Server artifacts and the DuckDB reference run

The SQL Server scripts are the deliverable. The DuckDB harness exists so the numbers, the figures and
the sample monthly pack can be regenerated without a SQL Server licence.

| Step | SQL Server | Reference run |
|---|---|---|
| Schemas | `01_create_database.sql` creates `ctl` and `mart` | `run/build_model.py` issues `CREATE SCHEMA IF NOT EXISTS` |
| Staging DDL | `02_staging_ddl.sql` as written | `run/kit.py` translates types |
| Load | `03_load_staging.sql` (`BULK INSERT`) | `read_parquet` of the same 34 columns - **the only step with no T-SQL equivalent** |
| Type + sample | `03b_sample_staging.sql` | executed verbatim |
| Warehouse and mart DDL | `04`, `04c` | translated by `run/kit.py` |
| ETL | `05_etl_warehouse.sql` | executed verbatim |
| Mart views and load | `07`, `08` | executed verbatim |
| Procedure and Agent job | `proc_usp_BuildMonthlyRiskPack.sql`, `agent_job_credit_risk_monthly.sql` | not executed: the reference run calls `08_mart_load.sql`, which contains the same INSERT statements the procedure wraps in a transaction |
| Report | `automation/monthly_pack.py --server ...` | `automation/monthly_pack.py --engine duckdb` |

## Translation rules (`run/tsql2duck.py`)

`GO` and `USE` dropped; `DATEDIFF` -> `date_diff`; `DATEADD` -> interval arithmetic; `DATETRUNC` ->
`date_trunc`; `PERCENTILE_CONT ... WITHIN GROUP` -> `quantile_cont`; `ISNULL` -> `COALESCE`; `LEN` ->
`LENGTH`; `NVARCHAR(n)` -> `VARCHAR`; `[identifier]` brackets removed.

## What can still differ

- **Integer division.** T-SQL truncates `int / int`, DuckDB returns a double. This bit the project once:
  `(MONTH(dt) - 1) / 3 + 1` produced quarter labels like `2013-Q2.0` on DuckDB. The fix is
  `CAST(FLOOR((MONTH(dt) - 1) / 3.0) AS INT) + 1`, which is what both engines now run. Every ratio in the
  SQL casts to `DECIMAL` explicitly for the same reason.
- **String collation.** DuckDB compares strings case-sensitively in `GROUP BY`; T-SQL does not. Status and
  grade values are consistently cased in this extract, so no group changes.
- **`TRY_CAST`** is used in `03b` and is supported by both engines.
- **Rounding.** Decimal arithmetic in both engines rounds half away from zero on `CAST`; the last digit of
  a percentage can differ by 0.01 between engines.

## Checking parity

On SQL Server, run `sql/06_dq_checks.sql` and compare with `out/06_dq_checks.csv`; run
`EXEC dbo.usp_BuildMonthlyRiskPack @AsOfDate = '2018-12-31'` and compare `mart.PackSummary` with the
eight rows in `automation/output/2018-12_credit_risk_pack.csv`. They should match line for line.
