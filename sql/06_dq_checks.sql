/* =============================================================================
   06 - Data-quality controls
   PASS / WARN / FAIL, same contract as the other projects: FAIL would invalidate
   a published number, WARN is a known source characteristic the model handles.
   ============================================================================= */
WITH ctl AS (
    SELECT 1 AS check_id, 'Duplicate loan id' AS check_name, 'Uniqueness' AS dimension, '0' AS expected,
           CAST(COUNT(*) AS VARCHAR) AS actual, CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END AS status
    FROM (SELECT id FROM dbo.stg_loans GROUP BY id HAVING COUNT(*) > 1) d
    UNION ALL
    SELECT 2, 'Loans with an unparseable issue date', 'Validity', '0',
           CAST(COUNT(*) AS VARCHAR), CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END
    FROM dbo.stg_loans WHERE issue_date IS NULL
    UNION ALL
    SELECT 3, 'Loan status outside the modelled set', 'Validity', '0',
           CAST(COUNT(*) AS VARCHAR), CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END
    FROM dbo.stg_loans WHERE loan_status NOT IN ('Fully Paid','Current','In Grace Period','Late (16-30 days)','Late (31-120 days)','Charged Off','Default')
    UNION ALL
    SELECT 4, 'Funded amount greater than the requested amount', 'Validity', '0',
           CAST(COUNT(*) AS VARCHAR), CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'WARN' END
    FROM dbo.stg_loans WHERE funded_amnt > loan_amnt
    UNION ALL
    SELECT 5, 'Missing debt-to-income ratio', 'Completeness', 'reported, banded as Unknown',
           CAST(COUNT(*) AS VARCHAR), 'WARN'
    FROM dbo.stg_loans WHERE dti IS NULL
    UNION ALL
    SELECT 6, 'Missing annual income', 'Completeness', 'reported, banded as Unknown',
           CAST(COUNT(*) AS VARCHAR), 'WARN'
    FROM dbo.stg_loans WHERE annual_inc IS NULL
    UNION ALL
    SELECT 7, 'Charged off or defaulted loan with no last payment date', 'Consistency', '0',
           CAST(COUNT(*) AS VARCHAR), CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'WARN' END
    FROM dbo.FactLoans WHERE IsDefault = 1 AND MonthsToDefault IS NULL
    UNION ALL
    SELECT 8, 'Defaulted loan whose default precedes its issue date', 'Validity', '0',
           CAST(COUNT(*) AS VARCHAR), CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END
    FROM dbo.FactLoans WHERE MonthsToDefault < 0
    UNION ALL
    SELECT 9, 'Loan with negative exposure months', 'Validity', '0',
           CAST(COUNT(*) AS VARCHAR), CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END
    FROM dbo.FactLoans WHERE ExposureMonths < 0
    UNION ALL
    SELECT 10, 'FactLoans rows vs sampled staging rows', 'Reconciliation', CAST((SELECT COUNT(*) FROM dbo.stg_loans) AS VARCHAR),
           CAST(COUNT(*) AS VARCHAR), CASE WHEN COUNT(*) = (SELECT COUNT(*) FROM dbo.stg_loans) THEN 'PASS' ELSE 'FAIL' END
    FROM dbo.FactLoans
    UNION ALL
    SELECT 11, 'Funded amount reconciliation: FactLoans vs staging', 'Reconciliation',
           CAST(CAST((SELECT SUM(funded_amnt) FROM dbo.stg_loans) AS DECIMAL(18,2)) AS VARCHAR),
           CAST(CAST(SUM(FundedAmount) AS DECIMAL(18,2)) AS VARCHAR),
           CASE WHEN ABS(SUM(FundedAmount) - (SELECT SUM(funded_amnt) FROM dbo.stg_loans)) < 1 THEN 'PASS' ELSE 'FAIL' END
    FROM dbo.FactLoans
    UNION ALL
    SELECT 13, 'Rows with a non-numeric loan id (excluded at load)', 'Validity', 'reported, excluded',
           CAST(COUNT(*) AS VARCHAR), 'WARN'
    FROM dbo.stg_loans_raw WHERE TRY_CAST(TRIM(id) AS BIGINT) IS NULL
    UNION ALL
    SELECT 12, 'Loans with no matching grade dimension row', 'Referential integrity', '0',
           CAST(COUNT(*) AS VARCHAR), CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END
    FROM dbo.FactLoans WHERE GradeKey IS NULL
)
SELECT check_id, check_name, dimension, expected, actual, status FROM ctl ORDER BY check_id;
