/* =============================================================================
   03 - Load the raw extract
   BULK INSERT of the LendingClub accepted-loans file into stg_loans_raw.
   The file is 1.6 GB and 151 columns; the project stages the 34 columns it uses
   (see data/README.md for the exact list and how it was cut from the original).
   Change @file if the extract lives elsewhere.
   ============================================================================= */
USE CreditRisk;
GO
TRUNCATE TABLE dbo.stg_loans_raw;
BULK INSERT dbo.stg_loans_raw
FROM 'C:\LendingClub\loans_extract.csv'
WITH (FORMAT='CSV', FIRSTROW=2, FIELDTERMINATOR=',', ROWTERMINATOR='0x0a',
      CODEPAGE='65001', FIELDQUOTE='"', TABLOCK);
GO
