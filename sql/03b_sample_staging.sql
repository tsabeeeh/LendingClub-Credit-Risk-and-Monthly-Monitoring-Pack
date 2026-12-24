/* =============================================================================
   03b - Type the extract and take the documented sample
   Sampling method
     Population : loans issued 2013-01 to 2017-09 (the five complete origination
                  years in the extract, ending where the 2018Q4 file's
                  performance window runs out)
     Sample     : every loan whose id ends in a digit divisible by 4, i.e.
                  CAST(RIGHT(id,1) AS INT) % 4 = 0
     Why        : deterministic and portable - the same rule returns the same
                  loans in SQL Server and in the DuckDB reference run, and it is
                  stratified by nothing, so no vintage, grade or purpose is
                  favoured. Re-running it months later gives the same rows.
     Size       : 501,586 of 1,669,524 loans (30.0%) in this population, 22.2% of
                  the 2,260,701 rows in the full file.
     Excluded   : 33 rows in the extract have a non-numeric loan id and are
                  dropped by the TRY_CAST guard; they are counted in the
                  data-quality controls (sql/06_dq_checks.sql, check 13).
   Type conversion happens here and nowhere else.
   ============================================================================= */
USE CreditRisk;
GO

TRUNCATE TABLE dbo.stg_loans;
INSERT INTO dbo.stg_loans (
    id, loan_amnt, funded_amnt, term, term_months, int_rate, installment, grade, sub_grade,
    emp_length, emp_length_years, home_ownership, annual_inc, verification_status, issue_d,
    issue_date, loan_status, purpose, addr_state, dti, delinq_2yrs, fico_range_low,
    fico_range_high, inq_last_6mths, mths_since_last_delinq, open_acc, pub_rec, revol_bal,
    revol_util, total_acc, initial_list_status, out_prncp, total_pymnt, total_rec_prncp,
    recoveries, last_pymnt_d, last_pymnt_date, last_pymnt_amnt)
SELECT
    r.id,
    CAST(NULLIF(TRIM(r.loan_amnt), '') AS DECIMAL(12,2)),
    CAST(NULLIF(TRIM(r.funded_amnt), '') AS DECIMAL(12,2)),
    TRIM(r.term),
    CAST(LEFT(TRIM(r.term), 2) AS INT),
    CAST(NULLIF(TRIM(r.int_rate), '') AS DECIMAL(6,2)),
    CAST(NULLIF(TRIM(r.installment), '') AS DECIMAL(10,2)),
    TRIM(r.grade),
    TRIM(r.sub_grade),
    TRIM(r.emp_length),
    CASE WHEN TRIM(r.emp_length) = '< 1 year' THEN 0
         WHEN TRIM(r.emp_length) = '10+ years' THEN 10
         WHEN TRIM(r.emp_length) IS NULL OR TRIM(r.emp_length) = '' OR TRIM(r.emp_length) = 'n/a' THEN NULL
         ELSE CAST(LEFT(TRIM(r.emp_length), 2) AS INT) END,
    TRIM(r.home_ownership),
    CAST(NULLIF(TRIM(r.annual_inc), '') AS DECIMAL(12,2)),
    TRIM(r.verification_status),
    TRIM(r.issue_d),
    CAST(CONCAT(RIGHT(r.issue_d, 4), '-',
         RIGHT(CONCAT('0', CAST(CASE LEFT(r.issue_d, 3)
              WHEN 'Jan' THEN 1 WHEN 'Feb' THEN 2 WHEN 'Mar' THEN 3 WHEN 'Apr' THEN 4
              WHEN 'May' THEN 5 WHEN 'Jun' THEN 6 WHEN 'Jul' THEN 7 WHEN 'Aug' THEN 8
              WHEN 'Sep' THEN 9 WHEN 'Oct' THEN 10 WHEN 'Nov' THEN 11 ELSE 12 END AS VARCHAR)), 2),
         '-01') AS DATE),
    TRIM(r.loan_status),
    TRIM(r.purpose),
    TRIM(r.addr_state),
    CAST(NULLIF(TRIM(r.dti), '') AS DECIMAL(6,2)),
    CAST(NULLIF(TRIM(r.delinq_2yrs), '') AS INT),
    CAST(NULLIF(TRIM(r.fico_range_low), '') AS INT),
    CAST(NULLIF(TRIM(r.fico_range_high), '') AS INT),
    CAST(NULLIF(TRIM(r.inq_last_6mths), '') AS INT),
    CAST(NULLIF(TRIM(r.mths_since_last_delinq), '') AS INT),
    CAST(NULLIF(TRIM(r.open_acc), '') AS INT),
    CAST(NULLIF(TRIM(r.pub_rec), '') AS INT),
    CAST(NULLIF(TRIM(r.revol_bal), '') AS DECIMAL(12,2)),
    CAST(NULLIF(TRIM(r.revol_util), '') AS DECIMAL(6,2)),
    CAST(NULLIF(TRIM(r.total_acc), '') AS INT),
    TRIM(r.initial_list_status),
    CAST(NULLIF(TRIM(r.out_prncp), '') AS DECIMAL(12,2)),
    CAST(NULLIF(TRIM(r.total_pymnt), '') AS DECIMAL(12,2)),
    CAST(NULLIF(TRIM(r.total_rec_prncp), '') AS DECIMAL(12,2)),
    CAST(NULLIF(TRIM(r.recoveries), '') AS DECIMAL(12,2)),
    TRIM(r.last_pymnt_d),
    CASE WHEN TRIM(r.last_pymnt_d) IS NULL OR TRIM(r.last_pymnt_d) = '' THEN NULL
         ELSE CAST(CONCAT(RIGHT(r.last_pymnt_d, 4), '-',
              RIGHT(CONCAT('0', CAST(CASE LEFT(r.last_pymnt_d, 3)
                   WHEN 'Jan' THEN 1 WHEN 'Feb' THEN 2 WHEN 'Mar' THEN 3 WHEN 'Apr' THEN 4
                   WHEN 'May' THEN 5 WHEN 'Jun' THEN 6 WHEN 'Jul' THEN 7 WHEN 'Aug' THEN 8
                   WHEN 'Sep' THEN 9 WHEN 'Oct' THEN 10 WHEN 'Nov' THEN 11 ELSE 12 END AS VARCHAR)), 2),
              '-01') AS DATE) END,
    CAST(NULLIF(TRIM(r.last_pymnt_amnt), '') AS DECIMAL(10,2))
FROM dbo.stg_loans_raw r
WHERE RIGHT(TRIM(r.issue_d), 4) IN ('2013', '2014', '2015', '2016', '2017')
  AND TRY_CAST(TRIM(r.id) AS BIGINT) IS NOT NULL          -- 33 rows in the extract carry a non-numeric id
  AND TRY_CAST(RIGHT(TRIM(r.id), 1) AS INT) % 4 = 0;
GO
