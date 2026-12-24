/* =============================================================================
   02 - Staging layer
   stg_loans_raw holds the source columns as text, exactly as delivered: the
   LendingClub extract has mixed types, blank strings for missing numbers and
   month-year strings ('Dec-2013') that need parsing, so typing happens once,
   in 03b_sample_staging.sql, where it can be tested.
   ============================================================================= */
USE CreditRisk;
GO

IF OBJECT_ID('dbo.stg_loans_raw','U') IS NOT NULL DROP TABLE dbo.stg_loans_raw;
CREATE TABLE dbo.stg_loans_raw (
    id VARCHAR(20), loan_amnt VARCHAR(20), funded_amnt VARCHAR(20), term VARCHAR(20),
    int_rate VARCHAR(20), installment VARCHAR(20), grade VARCHAR(5), sub_grade VARCHAR(5),
    emp_length VARCHAR(25), home_ownership VARCHAR(25), annual_inc VARCHAR(20),
    verification_status VARCHAR(30), issue_d VARCHAR(20), loan_status VARCHAR(30),
    purpose VARCHAR(40), addr_state VARCHAR(5), dti VARCHAR(20), delinq_2yrs VARCHAR(10),
    fico_range_low VARCHAR(10), fico_range_high VARCHAR(10), inq_last_6mths VARCHAR(10),
    mths_since_last_delinq VARCHAR(10), open_acc VARCHAR(10), pub_rec VARCHAR(10),
    revol_bal VARCHAR(20), revol_util VARCHAR(10), total_acc VARCHAR(10),
    initial_list_status VARCHAR(5), out_prncp VARCHAR(20), total_pymnt VARCHAR(20),
    total_rec_prncp VARCHAR(20), recoveries VARCHAR(20), last_pymnt_d VARCHAR(20),
    last_pymnt_amnt VARCHAR(20)
);
GO

IF OBJECT_ID('dbo.stg_loans','U') IS NOT NULL DROP TABLE dbo.stg_loans;
CREATE TABLE dbo.stg_loans (
    id                  VARCHAR(20)   NOT NULL,
    loan_amnt           DECIMAL(12,2) NULL,
    funded_amnt         DECIMAL(12,2) NULL,
    term                VARCHAR(20)   NULL,
    term_months         INT           NULL,
    int_rate            DECIMAL(6,2)  NULL,
    installment         DECIMAL(10,2) NULL,
    grade               VARCHAR(2)    NULL,
    sub_grade           VARCHAR(3)    NULL,
    emp_length          VARCHAR(25)   NULL,
    emp_length_years    INT           NULL,
    home_ownership      VARCHAR(25)   NULL,
    annual_inc          DECIMAL(12,2) NULL,
    verification_status VARCHAR(30)   NULL,
    issue_d             VARCHAR(20)   NULL,
    issue_date          DATE          NULL,
    loan_status         VARCHAR(30)   NULL,
    purpose             VARCHAR(40)   NULL,
    addr_state          VARCHAR(2)    NULL,
    dti                 DECIMAL(6,2)  NULL,
    delinq_2yrs         INT           NULL,
    fico_range_low      INT           NULL,
    fico_range_high     INT           NULL,
    inq_last_6mths      INT           NULL,
    mths_since_last_delinq INT        NULL,
    open_acc            INT           NULL,
    pub_rec             INT           NULL,
    revol_bal           DECIMAL(12,2) NULL,
    revol_util          DECIMAL(6,2)  NULL,
    total_acc           INT           NULL,
    initial_list_status VARCHAR(2)    NULL,
    out_prncp           DECIMAL(12,2) NULL,
    total_pymnt         DECIMAL(12,2) NULL,
    total_rec_prncp     DECIMAL(12,2) NULL,
    recoveries          DECIMAL(12,2) NULL,
    last_pymnt_d        VARCHAR(20)   NULL,
    last_pymnt_date     DATE          NULL,
    last_pymnt_amnt     DECIMAL(10,2) NULL
);
GO

IF OBJECT_ID('ctl.Parameter','U') IS NOT NULL DROP TABLE ctl.Parameter;
CREATE TABLE ctl.Parameter (
    Name  VARCHAR(40) NOT NULL PRIMARY KEY,
    Value VARCHAR(40) NULL
);
GO
