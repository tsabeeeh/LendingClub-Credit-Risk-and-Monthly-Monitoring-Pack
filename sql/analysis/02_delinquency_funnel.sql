/* Where each vintage sits at the cut-off: the snapshot equivalent of a roll-rate
   view. A true month-by-month roll rate needs the loan performance history file,
   which this extract does not include (see README, Limits). */
WITH b AS (
    SELECT d.[Year] AS vintage_year,
           f.IsOpen, f.IsDefault, s.IsDelinquent, f.FundedAmount
    FROM dbo.FactLoans f
    JOIN dbo.DimDate d      ON d.DateKey = f.IssueDateKey
    JOIN dbo.DimLoanStatus s ON s.StatusKey = f.StatusKey
    WHERE f.MonthsOnBook >= 12
)
SELECT vintage_year,
       COUNT(*)                                                                   AS loans_12m_plus,
       SUM(CASE WHEN IsDefault = 1 THEN 1 ELSE 0 END)                             AS defaulted,
       SUM(CASE WHEN IsDefault = 0 AND IsDelinquent = 1 THEN 1 ELSE 0 END)         AS delinquent_open,
       SUM(CASE WHEN IsDefault = 0 AND IsDelinquent = 0 AND IsOpen = 1 THEN 1 ELSE 0 END) AS current_open,
       SUM(CASE WHEN IsDefault = 0 AND IsDelinquent = 0 AND IsOpen = 0 THEN 1 ELSE 0 END) AS fully_paid,
       CAST(100.0 * SUM(CASE WHEN IsDefault = 1 THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(6,2)) AS default_rate_pct,
       CAST(100.0 * SUM(CASE WHEN IsDefault = 0 AND IsDelinquent = 1 THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(6,2)) AS delinquent_rate_pct
FROM b
GROUP BY vintage_year
ORDER BY vintage_year;
