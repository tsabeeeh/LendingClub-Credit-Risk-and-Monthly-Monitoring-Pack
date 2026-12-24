/* =============================================================================
   LendingClub credit risk and vintage curves
   01 - Database creation
   Target platform : SQL Server 2022 (compatibility level 160)
   Data            : LendingClub accepted loans, public extract 2007-2018Q4
   ============================================================================= */
IF DB_ID('CreditRisk') IS NOT NULL
    DROP DATABASE CreditRisk;
GO
CREATE DATABASE CreditRisk;
GO
ALTER DATABASE CreditRisk SET RECOVERY SIMPLE;
GO
USE CreditRisk;
GO
CREATE SCHEMA ctl;
GO
CREATE SCHEMA mart;
GO
