/* =====================================================================
   Master Login - FTTH portal login accounts and their status
   Database : RPA_Statistics (SQL Server, the DB reached through
              Vodafone-Egypt.Database.Logging Start_RPA_Database_Connection)
   Run once before deploying Master Login / Master Login Monitor.

   account_name : the Orchestrator CREDENTIAL asset name for the account
                  (Master Login reads username/password with Get Credential)
   status       : 'free' | 'in use' | 'password expired' | 'otp trials finished'
   locked_by    : which Master Login job holds the account while it is
                  'in use' ("Master Login | <machine> | <job start time>").
                  NULL otherwise. Lets the monitor release only accounts
                  taken by Master Login, and stops an old job from
                  releasing an account a newer job has taken.
   last_updated : last status change
   ===================================================================== */
USE [RPA_Statistics];
GO

IF OBJECT_ID(N'[dbo].[MasterLogin_Accounts]', N'U') IS NULL
BEGIN
    CREATE TABLE [dbo].[MasterLogin_Accounts]
    (
        [account_id]    INT IDENTITY(1,1) NOT NULL,
        [account_name]  NVARCHAR(100)     NOT NULL,
        [status]        VARCHAR(20)       NOT NULL
                        CONSTRAINT [DF_MasterLogin_Accounts_status] DEFAULT ('free'),
        [locked_by]     NVARCHAR(200)     NULL,
        [last_updated]  DATETIME          NOT NULL
                        CONSTRAINT [DF_MasterLogin_Accounts_last_updated] DEFAULT (GETDATE()),
        CONSTRAINT [PK_MasterLogin_Accounts] PRIMARY KEY CLUSTERED ([account_id]),
        CONSTRAINT [UQ_MasterLogin_Accounts_account_name] UNIQUE ([account_name]),
        CONSTRAINT [CK_MasterLogin_Accounts_status]
            CHECK ([status] IN ('in use', 'free', 'password expired', 'otp trials finished'))
    );
END
GO

INSERT INTO [dbo].[MasterLogin_Accounts] ([account_name], [status], [last_updated])
VALUES
    (N'Bitstream_Account_Ibrahim', 'free', GETDATE()),
    (N'Bitstream_Account_Mahmoud', 'free', GETDATE()),
    (N'bitstream_hassan',          'free', GETDATE()),
    (N'Bitstream_Mazen',           'free', GETDATE()),
    (N'BitstreamHana',             'free', GETDATE()),
    (N'BitstreamHesham',           'free', GETDATE()),
    (N'BitstreamRamy',             'free', GETDATE()),
    (N'Salman_FTTH_portal',        'free', GETDATE());
GO

/* ---------------------------------------------------------------------
   Reference only (Master Login runs these; nothing to execute here)

   Take one free account atomically. UPDLOCK + READPAST mean two jobs
   running this at the same moment can never get the same row:

   WITH next_account AS (
       SELECT TOP (1) * FROM [RPA_Statistics].[dbo].[MasterLogin_Accounts]
           WITH (UPDLOCK, READPAST, ROWLOCK)
       WHERE [status] = 'free'
       ORDER BY [last_updated] ASC, [account_id] ASC)
   UPDATE next_account
      SET [status] = 'in use', [locked_by] = @lockedBy, [last_updated] = GETDATE()
   OUTPUT inserted.[account_name];

   Put an account back in rotation by hand after fixing its password:
   UPDATE [RPA_Statistics].[dbo].[MasterLogin_Accounts]
      SET [status] = 'free', [locked_by] = NULL, [last_updated] = GETDATE()
    WHERE [account_name] = N'<account>';
   --------------------------------------------------------------------- */
