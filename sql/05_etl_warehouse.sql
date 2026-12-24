/* =============================================================================
   05 - ETL: staging -> warehouse
   The as-of date used for exposure is held in ctl.Parameter ('DataCutoff'), not
   hard-coded, because the monthly risk pack has to be re-runnable at any
   cut-off without editing the ETL.
   ============================================================================= */
USE CreditRisk;
GO

/* 0. Parameters ------------------------------------------------------------- */
DELETE FROM ctl.Parameter;
INSERT INTO ctl.Parameter (Name, Value) VALUES ('DataCutoff', '2018-12-31');
INSERT INTO ctl.Parameter (Name, Value) VALUES ('AsOfDate',   '2018-12-31');
GO

/* 1. DimDate 2013-01-01 .. 2019-12-31 --------------------------------------- */
TRUNCATE TABLE dbo.DimDate;
INSERT INTO dbo.DimDate (DateKey, FullDate, [Year], [Quarter], [Month], YearMonth, YearQuarter, IsWeekend)
SELECT YEAR(d.dt) * 10000 + MONTH(d.dt) * 100 + DAY(d.dt),
       CAST(d.dt AS DATE),
       YEAR(d.dt),
       CAST(FLOOR((MONTH(d.dt) - 1) / 3.0) AS INT) + 1,
       MONTH(d.dt),
       CONCAT(CAST(YEAR(d.dt) AS VARCHAR), '-', RIGHT(CONCAT('0', CAST(MONTH(d.dt) AS VARCHAR)), 2)),
       CONCAT(CAST(YEAR(d.dt) AS VARCHAR), '-Q', CAST(CAST(FLOOR((MONTH(d.dt) - 1) / 3.0) AS INT) + 1 AS VARCHAR)),
       CASE WHEN d.weekday IN (0, 6) THEN 1 ELSE 0 END
FROM (
    SELECT DATEADD(day, n.n, CAST('2013-01-01' AS DATE)) AS dt,
           DATEDIFF(day, CAST('2010-01-03' AS DATE), DATEADD(day, n.n, CAST('2013-01-01' AS DATE))) % 7 AS weekday
    FROM (
        SELECT a.n + b.n * 10 + c.n * 100 + e.n * 1000 AS n
        FROM (VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9)) a(n)
        CROSS JOIN (VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9)) b(n)
        CROSS JOIN (VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9)) c(n)
        CROSS JOIN (VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9)) e(n)
    ) n
    WHERE n.n <= 2556
) d;
GO

/* 2. DimGrade --------------------------------------------------------------- */
TRUNCATE TABLE dbo.DimGrade;
INSERT INTO dbo.DimGrade (SubGrade, Grade, GradeOrder)
SELECT sub_grade, MAX(grade), ROW_NUMBER() OVER (ORDER BY sub_grade)
FROM dbo.stg_loans
WHERE sub_grade IS NOT NULL
GROUP BY sub_grade;
GO

/* 3. DimPurpose ------------------------------------------------------------- */
TRUNCATE TABLE dbo.DimPurpose;
INSERT INTO dbo.DimPurpose (Purpose)
SELECT purpose FROM (SELECT DISTINCT purpose FROM dbo.stg_loans WHERE purpose IS NOT NULL) p;
GO

/* 4. DimState with census region -------------------------------------------- */
TRUNCATE TABLE dbo.DimState;
INSERT INTO dbo.DimState (State, Region)
SELECT s.addr_state,
       MAX(r.region)
FROM (SELECT DISTINCT addr_state FROM dbo.stg_loans WHERE addr_state IS NOT NULL) s
LEFT JOIN (
    SELECT 'Northeast' AS region, state FROM (VALUES ('CT'),('ME'),('MA'),('NH'),('RI'),('VT'),('NJ'),('NY'),('PA')) v(state)
    UNION ALL
    SELECT 'Midwest', state FROM (VALUES ('IL'),('IN'),('MI'),('OH'),('WI'),('IA'),('KS'),('MN'),('MO'),('NE'),('ND'),('SD')) v(state)
    UNION ALL
    SELECT 'South', state FROM (VALUES ('DE'),('FL'),('GA'),('MD'),('NC'),('SC'),('VA'),('DC'),('WV'),('AL'),('KY'),('MS'),('TN'),('AR'),('LA'),('OK'),('TX')) v(state)
    UNION ALL
    SELECT 'West', state FROM (VALUES ('AZ'),('CO'),('ID'),('MT'),('NV'),('NM'),('UT'),('WY'),('AK'),('CA'),('HI'),('OR'),('WA')) v(state)
) r ON r.state = s.addr_state
GROUP BY s.addr_state;
GO

/* 5. DimTerm ---------------------------------------------------------------- */
TRUNCATE TABLE dbo.DimTerm;
INSERT INTO dbo.DimTerm (TermKey, TermMonths)
SELECT term_months, term_months FROM (SELECT DISTINCT term_months FROM dbo.stg_loans WHERE term_months IS NOT NULL) t;
GO

/* 6. DimLoanStatus ---------------------------------------------------------- */
TRUNCATE TABLE dbo.DimLoanStatus;
INSERT INTO dbo.DimLoanStatus (StatusKey, StatusName, IsDefault, IsTerminal, IsDelinquent) VALUES
 (1, 'Fully Paid',          0, 1, 0),
 (2, 'Current',             0, 0, 0),
 (3, 'In Grace Period',     0, 0, 1),
 (4, 'Late (16-30 days)',   0, 0, 1),
 (5, 'Late (31-120 days)',  0, 0, 1),
 (6, 'Charged Off',         1, 1, 1),
 (7, 'Default',             1, 1, 1);
GO

/* 7. FactLoans --------------------------------------------------------------
   ExposureMonths is the number of months the loan has been observed at the
   cut-off: months from issue to the cut-off, capped at the term, and for a
   defaulted loan the months from issue to the last payment. The vintage view
   counts a loan at month m when it has been observed that long OR when it had
   already defaulted by then, which is what stops young vintages from looking
   artificially safe.
   MonthsToDefault uses the last payment date as the default date: the extract
   has no charge-off date, and the last payment is the closest available event.
   -------------------------------------------------------------------------- */
TRUNCATE TABLE dbo.FactLoans;
INSERT INTO dbo.FactLoans (LoanKey, IssueDateKey, LastPaymentDateKey, GradeKey, PurposeKey, StateKey, TermKey, StatusKey,
    FundedAmount, LoanAmount, IntRate, Installment, AnnualInc, Dti, FicoLow, FicoHigh,
    IncomeBand, DtiBand, FicoBand, EmpLengthYears, HomeOwnership, VerificationStatus,
    MonthsOnBook, MonthsToDefault, ExposureMonths, IsDefault, IsChargedOff, IsOpen,
    OutstandingPrincipal, PrincipalRecovered, TotalPayment, Recoveries, LossAmount, LgdPct)
SELECT
    l.id,
    YEAR(l.issue_date) * 10000 + MONTH(l.issue_date) * 100 + DAY(l.issue_date),
    CASE WHEN l.last_pymnt_date IS NULL THEN NULL
         ELSE YEAR(l.last_pymnt_date) * 10000 + MONTH(l.last_pymnt_date) * 100 + DAY(l.last_pymnt_date) END,
    g.GradeKey, p.PurposeKey, s.StateKey, t.TermKey, st.StatusKey,
    l.funded_amnt, l.loan_amnt, l.int_rate, l.installment, l.annual_inc, l.dti,
    l.fico_range_low, l.fico_range_high,
    CASE WHEN l.annual_inc IS NULL THEN 'Unknown'
         WHEN l.annual_inc < 25000 THEN '<25k'
         WHEN l.annual_inc < 50000 THEN '25-50k'
         WHEN l.annual_inc < 75000 THEN '50-75k'
         WHEN l.annual_inc < 100000 THEN '75-100k'
         WHEN l.annual_inc < 150000 THEN '100-150k'
         ELSE '150k+' END,
    CASE WHEN l.dti IS NULL THEN 'Unknown'
         WHEN l.dti < 10 THEN '<10'
         WHEN l.dti < 20 THEN '10-20'
         WHEN l.dti < 30 THEN '20-30'
         WHEN l.dti < 40 THEN '30-40'
         ELSE '40+' END,
    CASE WHEN l.fico_range_low IS NULL THEN 'Unknown'
         WHEN l.fico_range_low < 660 THEN '<660'
         WHEN l.fico_range_low < 700 THEN '660-699'
         WHEN l.fico_range_low < 740 THEN '700-739'
         WHEN l.fico_range_low < 780 THEN '740-779'
         ELSE '780+' END,
    l.emp_length_years, l.home_ownership, l.verification_status,
    DATEDIFF(month, l.issue_date, CAST(cut.Value AS DATE)) AS MonthsOnBook,
    CASE WHEN st.IsDefault = 1 THEN DATEDIFF(month, l.issue_date, l.last_pymnt_date) END AS MonthsToDefault,
    CASE WHEN st.IsDefault = 1
              THEN COALESCE(DATEDIFF(month, l.issue_date, l.last_pymnt_date),
                            CASE WHEN DATEDIFF(month, l.issue_date, CAST(cut.Value AS DATE)) < t.TermMonths
                                 THEN DATEDIFF(month, l.issue_date, CAST(cut.Value AS DATE)) ELSE t.TermMonths END)
         WHEN DATEDIFF(month, l.issue_date, CAST(cut.Value AS DATE)) < t.TermMonths
              THEN DATEDIFF(month, l.issue_date, CAST(cut.Value AS DATE))
         ELSE t.TermMonths END AS ExposureMonths,
    st.IsDefault,
    CASE WHEN st.StatusName = 'Charged Off' THEN 1 ELSE 0 END,
    CASE WHEN st.IsTerminal = 0 THEN 1 ELSE 0 END,
    COALESCE(l.out_prncp, 0), COALESCE(l.total_rec_prncp, 0), COALESCE(l.total_pymnt, 0), COALESCE(l.recoveries, 0),
    CASE WHEN st.IsDefault = 1
         THEN CASE WHEN l.funded_amnt - COALESCE(l.total_rec_prncp, 0) - COALESCE(l.recoveries, 0) < 0 THEN 0
                   ELSE l.funded_amnt - COALESCE(l.total_rec_prncp, 0) - COALESCE(l.recoveries, 0) END
         ELSE 0 END,
    CASE WHEN st.IsDefault = 1 AND l.funded_amnt > 0
         THEN CAST(100.0 * (CASE WHEN l.funded_amnt - COALESCE(l.total_rec_prncp, 0) - COALESCE(l.recoveries, 0) < 0 THEN 0
                                 ELSE l.funded_amnt - COALESCE(l.total_rec_prncp, 0) - COALESCE(l.recoveries, 0) END)
                   / l.funded_amnt AS DECIMAL(6,2)) END
FROM dbo.stg_loans l
CROSS JOIN (SELECT Value FROM ctl.Parameter WHERE Name = 'DataCutoff') cut
LEFT JOIN dbo.DimGrade g       ON g.SubGrade = l.sub_grade
LEFT JOIN dbo.DimPurpose p     ON p.Purpose  = l.purpose
LEFT JOIN dbo.DimState s       ON s.State    = l.addr_state
LEFT JOIN dbo.DimTerm t        ON t.TermMonths = l.term_months
LEFT JOIN dbo.DimLoanStatus st ON st.StatusName = l.loan_status;
GO
