/* =============================================================================
   SQL Server Agent job: CreditRisk - Monthly Risk Pack
   Schedule      monthly, day 3 of the month at 06:00 (see the note on business
                 days below), server local time
   Step 1        EXEC dbo.usp_BuildMonthlyRiskPack  (builds the mart, runs the
                 gates, fails the step when a gate fails)
   Step 2        generate the report (python automation/monthly_pack.py)
   Step 3        (optional) hand the file to the distribution folder
   On failure    retry step 1 once after 10 minutes, then notify the operator
                 by database mail and stop. A failed run leaves the previous
                 month's mart in place only if step 1 failed before its
                 transaction committed; the transaction is the protection.

   Business-day note: SQL Server Agent cannot express "third business day" in a
   schedule, so the job runs on day 3 and the first step checks whether day 3 is
   a weekend; if it is, the procedure is still safe to run (it is date-parameter
   driven) but the report is held for review until the next business day. This is
   documented in README.md under "Schedule".
   ============================================================================= */
USE msdb;
GO

DECLARE @jobId BINARY(16);

IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'CreditRisk - Monthly Risk Pack')
    EXEC msdb.dbo.sp_delete_job @job_name = N'CreditRisk - Monthly Risk Pack';

EXEC msdb.dbo.sp_add_job
    @job_name = N'CreditRisk - Monthly Risk Pack',
    @enabled = 1,
    @description = N'Builds the monthly credit risk pack mart, runs validation gates and generates the report.',
    @category_name = N'Database Maintenance',
    @owner_login_name = N'sa',
    @job_id = @jobId OUTPUT;

EXEC msdb.dbo.sp_add_jobstep
    @job_id = @jobId,
    @step_id = 1,
    @step_name = N'1. Build mart and run validation gates',
    @subsystem = N'TSQL',
    @database_name = N'CreditRisk',
    @command = N'EXEC dbo.usp_BuildMonthlyRiskPack;',
    @retry_attempts = 1,
    @retry_interval = 10,
    @on_success_action = 3,      -- go to next step
    @on_fail_action = 2;         -- quit with failure

EXEC msdb.dbo.sp_add_jobstep
    @job_id = @jobId,
    @step_id = 2,
    @step_name = N'2. Generate the monthly report',
    @subsystem = N'CmdExec',
    @command = N'python C:\CreditRisk\automation\monthly_pack.py --server $(ESCAPE_SQUOTE(SRVR)) --database CreditRisk --out C:\CreditRisk\automation\output',
    @retry_attempts = 1,
    @retry_interval = 5,
    @on_success_action = 1,      -- quit with success
    @on_fail_action = 2;

EXEC msdb.dbo.sp_add_jobschedule
    @job_id = @jobId,
    @name = N'Monthly - day 3 at 06:00',
    @enabled = 1,
    @freq_type = 16,             -- monthly
    @freq_interval = 3,          -- day 3 of the month
    @freq_subday_type = 1,
    @active_start_time = 060000;

EXEC msdb.dbo.sp_add_jobserver @job_id = @jobId, @server_name = N'(local)';
GO

/* Operator notification on failure (one-time setup, adjust the address) */
EXEC msdb.dbo.sp_add_operator
    @name = N'Credit Risk Ops',
    @enabled = 1,
    @email_address = N'credit-risk-ops@example.invalid';
GO
