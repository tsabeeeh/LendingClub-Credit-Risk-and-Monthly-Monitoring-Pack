/* Default rate at 24 months by grade and debt-to-income band: the cut analysis
   a credit policy team asks for first. */
WITH b AS (
    SELECT dg.Grade, f.DtiBand, f.IsDefault, f.MonthsToDefault, f.MonthsOnBook
    FROM dbo.FactLoans f
    JOIN dbo.DimGrade dg ON dg.GradeKey = f.GradeKey
    WHERE f.MonthsOnBook >= 24 AND f.DtiBand <> 'Unknown'
)
SELECT Grade,
       CAST(100.0 * SUM(CASE WHEN DtiBand = '<10'  AND IsDefault = 1 AND MonthsToDefault <= 24 THEN 1 ELSE 0 END) / NULLIF(SUM(CASE WHEN DtiBand = '<10'  THEN 1 ELSE 0 END), 0) AS DECIMAL(6,2)) AS dti_under_10,
       CAST(100.0 * SUM(CASE WHEN DtiBand = '10-20' AND IsDefault = 1 AND MonthsToDefault <= 24 THEN 1 ELSE 0 END) / NULLIF(SUM(CASE WHEN DtiBand = '10-20' THEN 1 ELSE 0 END), 0) AS DECIMAL(6,2)) AS dti_10_20,
       CAST(100.0 * SUM(CASE WHEN DtiBand = '20-30' AND IsDefault = 1 AND MonthsToDefault <= 24 THEN 1 ELSE 0 END) / NULLIF(SUM(CASE WHEN DtiBand = '20-30' THEN 1 ELSE 0 END), 0) AS DECIMAL(6,2)) AS dti_20_30,
       CAST(100.0 * SUM(CASE WHEN DtiBand = '30-40' AND IsDefault = 1 AND MonthsToDefault <= 24 THEN 1 ELSE 0 END) / NULLIF(SUM(CASE WHEN DtiBand = '30-40' THEN 1 ELSE 0 END), 0) AS DECIMAL(6,2)) AS dti_30_40,
       CAST(100.0 * SUM(CASE WHEN DtiBand = '40+'   AND IsDefault = 1 AND MonthsToDefault <= 24 THEN 1 ELSE 0 END) / NULLIF(SUM(CASE WHEN DtiBand = '40+'   THEN 1 ELSE 0 END), 0) AS DECIMAL(6,2)) AS dti_40_plus,
       SUM(CASE WHEN DtiBand = '<10' THEN 1 ELSE 0 END)  AS loans_under_10,
       SUM(CASE WHEN DtiBand = '10-20' THEN 1 ELSE 0 END) AS loans_10_20,
       SUM(CASE WHEN DtiBand = '20-30' THEN 1 ELSE 0 END) AS loans_20_30,
       SUM(CASE WHEN DtiBand = '30-40' THEN 1 ELSE 0 END) AS loans_30_40,
       SUM(CASE WHEN DtiBand = '40+' THEN 1 ELSE 0 END)   AS loans_40_plus
FROM b
GROUP BY Grade
ORDER BY Grade;
