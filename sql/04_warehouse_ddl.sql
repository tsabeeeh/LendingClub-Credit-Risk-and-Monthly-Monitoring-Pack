/* =============================================================================
   04 - Warehouse layer
   Grain: FactLoans is one row per loan.
   Dimensions: DimDate, DimGrade (sub-grade), DimPurpose, DimState, DimTerm,
   DimLoanStatus. Borrower risk attributes are banded onto the fact because they
   are used as slicers, not as entities: IncomeBand, DtiBand, FicoBand.
   ============================================================================= */
USE CreditRisk;
GO

IF OBJECT_ID('dbo.DimDate','U') IS NOT NULL DROP TABLE dbo.DimDate;
CREATE TABLE dbo.DimDate (
    DateKey     INT NOT NULL PRIMARY KEY,
    FullDate    DATE NOT NULL,
    [Year]      INT NOT NULL,
    [Quarter]   INT NOT NULL,
    [Month]     INT NOT NULL,
    YearMonth   CHAR(7) NOT NULL,
    YearQuarter CHAR(7) NOT NULL,
    IsWeekend   BIT NOT NULL
);
GO

IF OBJECT_ID('dbo.DimGrade','U') IS NOT NULL DROP TABLE dbo.DimGrade;
CREATE TABLE dbo.DimGrade (
    GradeKey   INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    SubGrade   VARCHAR(3) NOT NULL,
    Grade      VARCHAR(1) NOT NULL,
    GradeOrder INT NOT NULL
);
GO

IF OBJECT_ID('dbo.DimPurpose','U') IS NOT NULL DROP TABLE dbo.DimPurpose;
CREATE TABLE dbo.DimPurpose (
    PurposeKey INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    Purpose    VARCHAR(40) NOT NULL
);
GO

IF OBJECT_ID('dbo.DimState','U') IS NOT NULL DROP TABLE dbo.DimState;
CREATE TABLE dbo.DimState (
    StateKey INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    State    VARCHAR(2) NOT NULL,
    Region   VARCHAR(20) NULL
);
GO

IF OBJECT_ID('dbo.DimTerm','U') IS NOT NULL DROP TABLE dbo.DimTerm;
CREATE TABLE dbo.DimTerm (
    TermKey    INT NOT NULL PRIMARY KEY,
    TermMonths INT NOT NULL
);
GO

IF OBJECT_ID('dbo.DimLoanStatus','U') IS NOT NULL DROP TABLE dbo.DimLoanStatus;
CREATE TABLE dbo.DimLoanStatus (
    StatusKey  INT NOT NULL PRIMARY KEY,
    StatusName VARCHAR(30) NOT NULL,
    IsDefault  BIT NOT NULL,
    IsTerminal BIT NOT NULL,
    IsDelinquent BIT NOT NULL
);
GO

IF OBJECT_ID('dbo.FactLoans','U') IS NOT NULL DROP TABLE dbo.FactLoans;
CREATE TABLE dbo.FactLoans (
    LoanKey             VARCHAR(20) NOT NULL PRIMARY KEY,
    IssueDateKey        INT NULL,
    LastPaymentDateKey  INT NULL,
    GradeKey            INT NULL,
    PurposeKey          INT NULL,
    StateKey            INT NULL,
    TermKey             INT NULL,
    StatusKey           INT NULL,
    FundedAmount        DECIMAL(12,2) NULL,
    LoanAmount          DECIMAL(12,2) NULL,
    IntRate             DECIMAL(6,2) NULL,
    Installment         DECIMAL(10,2) NULL,
    AnnualInc           DECIMAL(12,2) NULL,
    Dti                 DECIMAL(6,2) NULL,
    FicoLow             INT NULL,
    FicoHigh            INT NULL,
    IncomeBand          VARCHAR(20) NULL,
    DtiBand             VARCHAR(20) NULL,
    FicoBand            VARCHAR(15) NULL,
    EmpLengthYears      INT NULL,
    HomeOwnership       VARCHAR(25) NULL,
    VerificationStatus  VARCHAR(30) NULL,
    MonthsOnBook        INT NULL,
    MonthsToDefault     INT NULL,
    ExposureMonths      INT NULL,
    IsDefault           BIT NULL,
    IsChargedOff        BIT NULL,
    IsOpen              BIT NULL,
    OutstandingPrincipal DECIMAL(12,2) NULL,
    PrincipalRecovered  DECIMAL(12,2) NULL,
    TotalPayment        DECIMAL(12,2) NULL,
    Recoveries          DECIMAL(12,2) NULL,
    LossAmount          DECIMAL(12,2) NULL,
    LgdPct              DECIMAL(6,2) NULL
);
GO
