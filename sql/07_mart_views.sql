/* =============================================================================
   07 - Mart views for the monthly risk pack
   The views read the as-of date from ctl.Parameter ('AsOfDate'), which the
   monthly procedure sets at the start of a run.
   A vintage enters the curve at month m only when the loans in it were issued at
   least m months before the cut-off, and a loan counts as defaulted at month m
   when its last payment (the default proxy) is within m months of issue. Keeping the logic in views means
   the procedure, the reference run and any ad-hoc query all use one definition.
   ============================================================================= */
USE CreditRisk;
GO

DROP VIEW IF EXISTS mart.vw_VintageSnapshot;
GO
CREATE VIEW mart.vw_VintageSnapshot AS
WITH p AS (
    SELECT CAST(Value AS DATE) AS as_of FROM ctl.Parameter WHERE Name = 'AsOfDate'
),
mob AS (
    SELECT a.n + b.n * 10 AS m
    FROM (VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9)) a(n)
    CROSS JOIN (VALUES (0),(1),(2)) b(n)
),
loans AS (
    SELECT d.YearQuarter AS vintage_quarter, d.[Year] AS vintage_year,
           f.MonthsOnBook, f.MonthsToDefault, f.IsDefault, f.FundedAmount
    FROM dbo.FactLoans f
    JOIN dbo.DimDate d ON d.DateKey = f.IssueDateKey
)
SELECT p.as_of                    AS AsOfDate,
       l.vintage_quarter          AS VintageQuarter,
       l.vintage_year             AS VintageYear,
       m.m                        AS MonthsOnBook,
       COUNT(*)                   AS Loans,
       SUM(CASE WHEN l.IsDefault = 1 AND l.MonthsToDefault <= m.m THEN 1 ELSE 0 END) AS Defaults,
       CAST(100.0 * SUM(CASE WHEN l.IsDefault = 1 AND l.MonthsToDefault <= m.m THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(6,2)) AS CumDefaultRatePct
FROM loans l
CROSS JOIN mob m
CROSS JOIN p
WHERE m.m BETWEEN 1 AND 24
  AND l.MonthsOnBook >= m.m   -- the vintage itself must be at least m months old at the cut-off
GROUP BY p.as_of, l.vintage_quarter, l.vintage_year, m.m;
GO

DROP VIEW IF EXISTS mart.vw_PackSummary;
GO
CREATE VIEW mart.vw_PackSummary AS
WITH p AS (
    SELECT CAST(Value AS DATE) AS as_of FROM ctl.Parameter WHERE Name = 'AsOfDate'
),
base AS (
    SELECT f.*, d.YearQuarter AS vintage_quarter
    FROM dbo.FactLoans f
    JOIN dbo.DimDate d ON d.DateKey = f.IssueDateKey
),
agg AS (
    SELECT (SELECT as_of FROM p)                                            AS as_of,
           COUNT(*)                                                         AS loans_in_book,
           SUM(FundedAmount)                                                AS funded_amount,
           SUM(CASE WHEN MonthsOnBook >= 12 THEN 1 ELSE 0 END)              AS loans_12m,
           SUM(CASE WHEN MonthsOnBook >= 12 AND IsDefault = 1 AND MonthsToDefault <= 12 THEN 1 ELSE 0 END) AS defaults_12m,
           SUM(CASE WHEN MonthsOnBook >= 24 THEN 1 ELSE 0 END)              AS loans_24m,
           SUM(CASE WHEN MonthsOnBook >= 24 AND IsDefault = 1 AND MonthsToDefault <= 24 THEN 1 ELSE 0 END) AS defaults_24m,
           SUM(CASE WHEN IsDefault = 1 THEN 1 ELSE 0 END)                   AS defaults_total,
           SUM(LossAmount)                                                  AS loss_amount,
           SUM(CASE WHEN IsDefault = 1 THEN FundedAmount ELSE 0 END)         AS defaulted_amount,
           AVG(CASE WHEN IsDefault = 1 THEN LgdPct END)                      AS avg_lgd_pct,
           AVG(CASE WHEN IsDefault = 0 THEN LgdPct END)                      AS avg_lgd_nondefault_pct,
           SUM(CAST(IsDefault AS INT))                                      AS is_default_sum
    FROM base
)
SELECT as_of AS AsOfDate, 'Loans in book' AS Metric, CAST(loans_in_book AS DECIMAL(18,2)) AS Value, 'loans' AS Unit, 1 AS MetricOrder FROM agg
UNION ALL SELECT as_of, 'Funded amount in book', CAST(funded_amount AS DECIMAL(18,2)), 'USD', 2 FROM agg
UNION ALL SELECT as_of, 'Default rate at 12 months on book', CAST(100.0 * defaults_12m / NULLIF(loans_12m, 0) AS DECIMAL(6,2)), '%', 3 FROM agg
UNION ALL SELECT as_of, 'Default rate at 24 months on book', CAST(100.0 * defaults_24m / NULLIF(loans_24m, 0) AS DECIMAL(6,2)), '%', 4 FROM agg
UNION ALL SELECT as_of, 'Defaulted loans (terminal)', CAST(defaults_total AS DECIMAL(18,2)), 'loans', 5 FROM agg
UNION ALL SELECT as_of, 'Loss on defaulted loans', CAST(loss_amount AS DECIMAL(18,2)), 'USD', 6 FROM agg
UNION ALL SELECT as_of, 'Loss given default (average)', CAST(avg_lgd_pct AS DECIMAL(6,2)), '%', 7 FROM agg
UNION ALL SELECT as_of, 'Observed loss rate on the book', CAST(100.0 * loss_amount / NULLIF(funded_amount, 0) AS DECIMAL(6,2)), '%', 8 FROM agg;
GO

DROP VIEW IF EXISTS mart.vw_ValidationGates;
GO
CREATE VIEW mart.vw_ValidationGates AS
WITH b AS (
    SELECT COUNT(*) AS loans,
           SUM(FundedAmount) AS funded,
           SUM(CASE WHEN MonthsOnBook >= 12 THEN 1 ELSE 0 END) AS loans_12m,
           SUM(CASE WHEN MonthsOnBook >= 12 AND IsDefault = 1 AND MonthsToDefault <= 12 THEN 1 ELSE 0 END) AS defaults_12m,
           SUM(CASE WHEN GradeKey IS NULL THEN 1 ELSE 0 END) AS missing_grade,
           SUM(CASE WHEN IsDefault = 1 AND MonthsToDefault IS NULL THEN 1 ELSE 0 END) AS default_no_date,
           MAX(MonthsOnBook) AS max_mob,
           MIN(ExposureMonths) AS min_exposure
    FROM dbo.FactLoans
)
SELECT 'G1' AS Gate, 'Loans in book between 400,000 and 600,000' AS Rule, 'FAIL' AS Severity,
       '400000-600000' AS Expected, CAST(loans AS VARCHAR) AS Actual,
       CASE WHEN loans BETWEEN 400000 AND 600000 THEN 'PASS' ELSE 'FAIL' END AS Status, 1 AS GateOrder FROM b
UNION ALL
SELECT 'G2', '12-month default rate between 2% and 20%', 'FAIL', '2-20',
       CAST(CAST(100.0 * defaults_12m / NULLIF(loans_12m, 0) AS DECIMAL(6,2)) AS VARCHAR),
       CASE WHEN 100.0 * defaults_12m / NULLIF(loans_12m, 0) BETWEEN 2 AND 20 THEN 'PASS' ELSE 'FAIL' END, 2 FROM b
UNION ALL
SELECT 'G3', 'Funded amount between 5bn and 15bn BRL', 'FAIL', '5000000000-15000000000',
       CAST(CAST(funded AS DECIMAL(18,2)) AS VARCHAR),
       CASE WHEN funded BETWEEN 5000000000 AND 15000000000 THEN 'PASS' ELSE 'FAIL' END, 3 FROM b
UNION ALL
SELECT 'G4', 'Loans with no grade under 1%', 'WARN', '<1',
       CAST(CAST(100.0 * missing_grade / NULLIF(loans, 0) AS DECIMAL(6,2)) AS VARCHAR),
       CASE WHEN 100.0 * missing_grade / NULLIF(loans, 0) < 1 THEN 'PASS' ELSE 'WARN' END, 4 FROM b
UNION ALL
SELECT 'G5', 'Defaulted loans with no default date', 'WARN', '0',
       CAST(default_no_date AS VARCHAR),
       CASE WHEN default_no_date = 0 THEN 'PASS' ELSE 'WARN' END, 5 FROM b
UNION ALL
SELECT 'G6', 'Maximum months on book at or below 72', 'FAIL', '<=72',
       CAST(max_mob AS VARCHAR),
       CASE WHEN max_mob <= 72 THEN 'PASS' ELSE 'FAIL' END, 6 FROM b
UNION ALL
SELECT 'G7', 'Minimum exposure months not negative', 'FAIL', '>=0',
       CAST(min_exposure AS VARCHAR),
       CASE WHEN min_exposure >= 0 THEN 'PASS' ELSE 'FAIL' END, 7 FROM b;
GO
