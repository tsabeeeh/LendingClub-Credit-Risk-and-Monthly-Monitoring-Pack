/* =============================================================================
   04c - Mart and control tables for the monthly risk pack
   These are what the automation writes and what the report generator reads.
   The run log and the validation results are the audit trail: every pack can be
   traced to a run, a cut-off date and the gate results at that moment.
   ============================================================================= */
USE CreditRisk;
GO

IF OBJECT_ID('ctl.RunLog','U') IS NOT NULL DROP TABLE ctl.RunLog;
CREATE TABLE ctl.RunLog (
    RunId       INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    AsOfDate    DATE NOT NULL,
    StartedAt   DATETIME2(0) NOT NULL,
    FinishedAt  DATETIME2(0) NULL,
    Status      VARCHAR(20) NOT NULL,
    RowsWritten INT NULL,
    Message     VARCHAR(2000) NULL
);
GO

IF OBJECT_ID('mart.VintageSnapshot','U') IS NOT NULL DROP TABLE mart.VintageSnapshot;
CREATE TABLE mart.VintageSnapshot (
    AsOfDate          DATE NOT NULL,
    VintageQuarter    CHAR(7) NOT NULL,
    VintageYear       INT NOT NULL,
    MonthsOnBook      INT NOT NULL,
    Loans             INT NOT NULL,
    Defaults          INT NOT NULL,
    CumDefaultRatePct DECIMAL(6,2) NOT NULL
);
GO

IF OBJECT_ID('mart.PackSummary','U') IS NOT NULL DROP TABLE mart.PackSummary;
CREATE TABLE mart.PackSummary (
    AsOfDate    DATE NOT NULL,
    Metric      VARCHAR(80) NOT NULL,
    Value       DECIMAL(18,2) NOT NULL,
    Unit        VARCHAR(10) NOT NULL,
    MetricOrder INT NOT NULL
);
GO

IF OBJECT_ID('mart.ValidationResult','U') IS NOT NULL DROP TABLE mart.ValidationResult;
CREATE TABLE mart.ValidationResult (
    RunId    INT NOT NULL,
    Gate     VARCHAR(5) NOT NULL,
    Rule     VARCHAR(200) NOT NULL,
    Severity VARCHAR(10) NOT NULL,
    Expected VARCHAR(40) NULL,
    Actual   VARCHAR(40) NULL,
    Status   VARCHAR(10) NOT NULL,
    GateOrder INT NOT NULL
);
GO
