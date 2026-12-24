/* Early warning: vintages whose 12-month default rate is more than 25% above the
   average of the four preceding quarters. This is the table a monthly pack should
   lead with, because it is the only one that changes month to month. */
WITH v AS (
    SELECT CAST(d.YearQuarter AS VARCHAR) AS vintage_quarter,
           COUNT(*)                                                              AS loans_12m,
           SUM(CASE WHEN f.IsDefault = 1 AND f.MonthsToDefault <= 12 THEN 1 ELSE 0 END) AS defaults_12m
    FROM dbo.FactLoans f
    JOIN dbo.DimDate d ON d.DateKey = f.IssueDateKey
    WHERE f.MonthsOnBook >= 12
    GROUP BY d.YearQuarter
),
r AS (
    SELECT vintage_quarter, loans_12m, defaults_12m,
           1.0 * defaults_12m / NULLIF(loans_12m, 0) AS default_rate,
           AVG(1.0 * defaults_12m / NULLIF(loans_12m, 0))
               OVER (ORDER BY vintage_quarter ROWS BETWEEN 4 PRECEDING AND 1 PRECEDING) AS prior4_rate
    FROM v
)
SELECT vintage_quarter,
       loans_12m,
       defaults_12m,
       CAST(100.0 * default_rate AS DECIMAL(6,2))                                  AS default_rate_12m_pct,
       CAST(100.0 * prior4_rate AS DECIMAL(6,2))                                   AS prior4_avg_pct,
       CAST(100.0 * (default_rate - prior4_rate) AS DECIMAL(6,2))                  AS variance_pp,
       CASE WHEN prior4_rate IS NULL THEN 'NO HISTORY'
            WHEN default_rate > prior4_rate * 1.25 THEN 'FLAG'
            ELSE 'OK' END                                                          AS flag
FROM r
ORDER BY vintage_quarter;
