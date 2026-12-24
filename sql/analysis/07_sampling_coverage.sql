/* Evidence for the sampling method: what the sample covers and what it misses. */
SELECT COUNT(*)                                                                   AS sampled_loans,
       MIN(issue_date)                                                            AS first_issue_date,
       MAX(issue_date)                                                            AS last_issue_date,
       CAST(SUM(funded_amnt) AS DECIMAL(18,2))                                    AS funded_amount,
       CAST(AVG(funded_amnt) AS DECIMAL(12,2))                                    AS avg_loan_size,
       CAST(100.0 * SUM(CASE WHEN dti IS NULL THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(6,2)) AS missing_dti_pct,
       CAST(100.0 * SUM(CASE WHEN loan_status IN ('Charged Off','Default') THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(6,2)) AS defaulted_pct,
       CAST(100.0 * SUM(CASE WHEN loan_status = 'Current' THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(6,2)) AS current_pct
FROM dbo.stg_loans;
