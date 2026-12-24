/* =============================================================================
   08 - Load the mart for one cut-off date
   Portable form of the monthly build: used by the reference run and by any
   sqlcmd-based scheduling. The stored procedure (sql/proc_usp_BuildMonthlyRiskPack.sql)
   wraps these same statements in a transaction with error handling; if you
   change one, change both.
   ============================================================================= */
USE CreditRisk;
GO

INSERT INTO ctl.RunLog (AsOfDate, StartedAt, Status)
SELECT CAST(Value AS DATE), CURRENT_TIMESTAMP, 'RUNNING'
FROM ctl.Parameter WHERE Name = 'AsOfDate';
GO

DELETE FROM mart.VintageSnapshot;
INSERT INTO mart.VintageSnapshot (AsOfDate, VintageQuarter, VintageYear, MonthsOnBook, Loans, Defaults, CumDefaultRatePct)
SELECT AsOfDate, VintageQuarter, VintageYear, MonthsOnBook, Loans, Defaults, CumDefaultRatePct
FROM mart.vw_VintageSnapshot;
GO

DELETE FROM mart.PackSummary;
INSERT INTO mart.PackSummary (AsOfDate, Metric, Value, Unit, MetricOrder)
SELECT AsOfDate, Metric, Value, Unit, MetricOrder FROM mart.vw_PackSummary;
GO

DELETE FROM mart.ValidationResult;
INSERT INTO mart.ValidationResult (RunId, Gate, Rule, Severity, Expected, Actual, Status, GateOrder)
SELECT (SELECT MAX(RunId) FROM ctl.RunLog), Gate, Rule, Severity, Expected, Actual, Status, GateOrder
FROM mart.vw_ValidationGates;
GO

UPDATE ctl.RunLog
SET Status = CASE WHEN EXISTS (SELECT 1 FROM mart.ValidationResult WHERE RunId = ctl.RunLog.RunId AND Status = 'FAIL')
                  THEN 'FAILED' ELSE 'SUCCESS' END,
    FinishedAt = CURRENT_TIMESTAMP,
    RowsWritten = (SELECT COUNT(*) FROM mart.VintageSnapshot)
WHERE RunId = (SELECT MAX(RunId) FROM ctl.RunLog);
GO
