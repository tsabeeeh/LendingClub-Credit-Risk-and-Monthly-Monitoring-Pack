/* Expected loss by grade = PD(24m) x LGD x exposure. A rules-based loss
   estimate, not a model: PD and LGD are observed, the multiplication is the
   convention. */
WITH g AS (
    SELECT dg.Grade,
           SUM(CASE WHEN f.MonthsOnBook >= 24 THEN f.FundedAmount ELSE 0 END) AS ead,
           SUM(CASE WHEN f.MonthsOnBook >= 24 THEN 1 ELSE 0 END)              AS loans_24m,
           SUM(CASE WHEN f.MonthsOnBook >= 24 AND f.IsDefault = 1 AND f.MonthsToDefault <= 24 THEN 1 ELSE 0 END) AS defaults_24m,
           AVG(CASE WHEN f.IsDefault = 1 THEN f.LgdPct END)                   AS lgd_pct
    FROM dbo.FactLoans f
    JOIN dbo.DimGrade dg ON dg.GradeKey = f.GradeKey
    GROUP BY dg.Grade
),
el AS (
    SELECT Grade, ead, loans_24m, defaults_24m, lgd_pct,
           1.0 * defaults_24m / NULLIF(loans_24m, 0) AS pd_rate
    FROM g
)
SELECT Grade,
       CAST(ead AS DECIMAL(18,2))                                                AS exposure_24m,
       loans_24m,
       CAST(100.0 * pd_rate AS DECIMAL(6,2))                                     AS pd_24m_pct,
       CAST(lgd_pct AS DECIMAL(6,2))                                             AS lgd_pct,
       CAST(ead * pd_rate * COALESCE(lgd_pct, 0) / 100.0 AS DECIMAL(18,2))       AS expected_loss,
       CAST(100.0 * (ead * pd_rate * COALESCE(lgd_pct, 0) / 100.0) / NULLIF(ead, 0) AS DECIMAL(6,2)) AS el_rate_pct
FROM el
ORDER BY Grade;
