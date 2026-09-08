/*
===============================================================================
FILE NAME:    06-Error-In-Transaction-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  What is left of the work of the caller after a failed call.
===============================================================================
1. GOAL:       Show the behaviour of SQL Server on the same data.
2. TABLES:     dbo.Items. Everything is rolled back.
3. LOGIC:      - The numbered results have the same number in the other file.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: The caller works, a call fails, the caller goes on
PRINT '== 1 The caller after a failed call';
BEGIN TRANSACTION;
UPDATE dbo.Items SET pack_size = 99 WHERE item_id = 1;

BEGIN TRY
    EXEC warehouse.usp_AllocateOrder @OrderId = -1;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS ErrorNumber, i.pack_size AS PackSize,
           IIF(@@TRANCOUNT > 0, 'yes', 'no') AS TransactionOpen
    FROM dbo.Items i
    WHERE i.item_id = 1;
END CATCH;

-- STEP 2: What the caller has to do before it goes on
PRINT '== 2 The check that the caller needs';
IF @@TRANCOUNT = 0
    SELECT 'The transaction is gone, start again from the beginning' AS NextStep;
ELSE
    ROLLBACK TRANSACTION;
GO

/*
LOGIC EXPLANATION:
1. ROLLBACK in a procedure does not know whose transaction it ends. It always ends all of them.
2. The dangerous part comes after the error. A caller that goes on now writes without a transaction, and every statement is final at once.
3. A savepoint (SAVE TRANSACTION) could undo only the own part, but not under XACT_ABORT ON, which protects against transactions left open.
*/
