/* =============================================================================
   usp_BuildMonthlyRiskPack
   The production path for the monthly risk pack. Called by the SQL Server Agent
   job (sql/agent_job_credit_risk_monthly.sql) on the third business day of each
   month, and by hand when a run has to be repeated.

   Contract
     @AsOfDate   cut-off date of the pack. Defaults to ctl.Parameter 'DataCutoff'
                 when omitted, so a rerun of a past month can pass an explicit
                 date without touching the ETL.
     Returns     0 on success. Raises an error (and leaves Status = 'FAILED' in
                 ctl.RunLog) when any FAIL-severity gate fails, so the Agent job
                 step fails and the operator is notified.
     Side effects  ctl.Parameter 'AsOfDate' is set to @AsOfDate; the three mart
                 tables are replaced; one row is added to ctl.RunLog; the gate
                 results are written to mart.ValidationResult.

   Idempotent: running it twice for the same date produces the same mart rows
   and a second run log entry.
   ============================================================================= */
USE CreditRisk;
GO
CREATE OR ALTER PROCEDURE dbo.usp_BuildMonthlyRiskPack
    @AsOfDate DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @runId INT, @rows INT, @fails INT, @msg VARCHAR(2000);

    IF @AsOfDate IS NULL
        SELECT @AsOfDate = CAST(Value AS DATE) FROM ctl.Parameter WHERE Name = 'DataCutoff';

    IF @AsOfDate IS NULL
    BEGIN
        RAISERROR('No as-of date supplied and no DataCutoff parameter set.', 16, 1);
        RETURN 1;
    END

    INSERT INTO ctl.RunLog (AsOfDate, StartedAt, Status) VALUES (@AsOfDate, SYSUTCDATETIME(), 'RUNNING');
    SET @runId = SCOPE_IDENTITY();

    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE ctl.Parameter SET Value = CONVERT(VARCHAR(10), @AsOfDate, 23) WHERE Name = 'AsOfDate';

        DELETE FROM mart.VintageSnapshot;
        INSERT INTO mart.VintageSnapshot (AsOfDate, VintageQuarter, VintageYear, MonthsOnBook, Loans, Defaults, CumDefaultRatePct)
        SELECT AsOfDate, VintageQuarter, VintageYear, MonthsOnBook, Loans, Defaults, CumDefaultRatePct
        FROM mart.vw_VintageSnapshot;

        DELETE FROM mart.PackSummary;
        INSERT INTO mart.PackSummary (AsOfDate, Metric, Value, Unit, MetricOrder)
        SELECT AsOfDate, Metric, Value, Unit, MetricOrder FROM mart.vw_PackSummary;

        DELETE FROM mart.ValidationResult;
        INSERT INTO mart.ValidationResult (RunId, Gate, Rule, Severity, Expected, Actual, Status, GateOrder)
        SELECT @runId, Gate, Rule, Severity, Expected, Actual, Status, GateOrder
        FROM mart.vw_ValidationGates;

        SELECT @rows = COUNT(*) FROM mart.VintageSnapshot;
        SELECT @fails = COUNT(*) FROM mart.ValidationResult WHERE RunId = @runId AND Status = 'FAIL';

        IF @fails > 0
        BEGIN
            SELECT @msg = 'Risk pack validation failed: '
                        + STRING_AGG(CONVERT(VARCHAR(200), Gate + ' ' + Rule), '; ')
            FROM mart.ValidationResult WHERE RunId = @runId AND Status = 'FAIL';
            THROW 50001, @msg, 1;
        END

        UPDATE ctl.RunLog
        SET Status = 'SUCCESS', FinishedAt = SYSUTCDATETIME(), RowsWritten = @rows
        WHERE RunId = @runId;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        UPDATE ctl.RunLog
        SET Status = 'FAILED', FinishedAt = SYSUTCDATETIME(), Message = LEFT(ERROR_MESSAGE(), 2000)
        WHERE RunId = @runId;
        THROW;
    END CATCH
END
GO
