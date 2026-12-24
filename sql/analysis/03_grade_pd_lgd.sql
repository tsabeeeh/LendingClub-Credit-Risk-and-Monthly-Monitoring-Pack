/* Probability of default at 24 months and loss given default, by grade. */
WITH g AS (
    SELECT dg.Grade,
           COUNT(*)                                                                     AS loans,
           SUM(CASE WHEN f.MonthsOnBook >= 24 THEN 1 ELSE 0 END)                         AS loans_24m,
           SUM(CASE WHEN f.MonthsOnBook >= 24 AND f.IsDefault = 1 AND f.MonthsToDefault <= 24 THEN 1 ELSE 0 END) AS defaults_24m,
           AVG(CASE WHEN f.IsDefault = 1 THEN f.LgdPct END)                              AS lgd_pct,
           SUM(CASE WHEN f.IsDefault = 1 THEN 1 ELSE 0 END)                              AS defaults_total,
           AVG(f.FundedAmount)                                                          AS avg_funded,
           AVG(f.IntRate)                                                               AS avg_int_rate
    FROM dbo.FactLoans f
    JOIN dbo.DimGrade dg ON dg.GradeKey = f.GradeKey
    GROUP BY dg.Grade
)
SELECT Grade,
       loans,
       loans_24m,
       defaults_24m,
       CAST(100.0 * defaults_24m / NULLIF(loans_24m, 0) AS DECIMAL(6,2))  AS pd_24m_pct,
       CAST(lgd_pct AS DECIMAL(6,2))                                      AS lgd_pct,
       CAST(avg_funded AS DECIMAL(12,2))                                  AS avg_funded,
       CAST(avg_int_rate AS DECIMAL(6,2))                                 AS avg_int_rate
FROM g
ORDER BY Grade;
