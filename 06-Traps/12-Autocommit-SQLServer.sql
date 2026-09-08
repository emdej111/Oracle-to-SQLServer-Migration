/*
===============================================================================
FILE NAME:    12-Autocommit-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  A DELETE without WHERE, and the attempt to undo it.
===============================================================================
1. GOAL:       Show the behaviour of SQL Server on the same data.
2. TABLES:     dbo.DemoOrderLines, a copy of dbo.OrderLines that is dropped at the end.
3. LOGIC:      - The numbered results have the same number in the other file.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

DROP TABLE IF EXISTS dbo.DemoOrderLines;
SELECT * INTO dbo.DemoOrderLines FROM dbo.OrderLines;
GO

-- STEP 1: DELETE without WHERE, then ROLLBACK
PRINT '== 1 DELETE and ROLLBACK';
DECLARE @Before INT = (SELECT COUNT(*) FROM dbo.DemoOrderLines), @Deleted INT, @Error INT = 0;

DELETE FROM dbo.DemoOrderLines;
SET @Deleted = (SELECT COUNT(*) FROM dbo.DemoOrderLines);

BEGIN TRY
    ROLLBACK TRANSACTION; -- too late, the DELETE was final when it ended
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH;

SELECT @Before AS RowsBefore, @Deleted AS RowsAfterDelete, COUNT(*) AS RowsAfterRollback,
       @Error AS ErrorOfRollback
FROM dbo.DemoOrderLines;
GO

-- STEP 2: The same with a transaction that was opened first
INSERT INTO dbo.DemoOrderLines SELECT * FROM dbo.OrderLines;
GO

PRINT '== 2 BEGIN TRANSACTION, DELETE, ALTER TABLE, ROLLBACK';
BEGIN TRANSACTION;
DELETE FROM dbo.DemoOrderLines;
ALTER TABLE dbo.DemoOrderLines ADD checked CHAR(1);
ROLLBACK TRANSACTION;
SELECT COUNT(*) AS RowsAfterRollback,
       IIF(COL_LENGTH('dbo.DemoOrderLines', 'checked') IS NULL, 'undone too', 'still there') AS NewColumn
FROM dbo.DemoOrderLines;
GO

-- STEP 3: A setting that starts transactions as Oracle does
PRINT '== 3 DELETE and ROLLBACK with IMPLICIT_TRANSACTIONS ON';
SET IMPLICIT_TRANSACTIONS ON;
DELETE FROM dbo.DemoOrderLines;
ROLLBACK TRANSACTION;
SET IMPLICIT_TRANSACTIONS OFF;
SELECT COUNT(*) AS RowsAfterRollback FROM dbo.DemoOrderLines;
GO

DROP TABLE dbo.DemoOrderLines;
GO

/*
LOGIC EXPLANATION:
1. Every statement is its own transaction, unless BEGIN TRANSACTION stands before it.
2. The ROLLBACK raises error 3903. The error comes when the rows are already gone.
3. ALTER TABLE belongs to the transaction here and is undone with it. In this point SQL Server is safer than Oracle.
4. IMPLICIT_TRANSACTIONS ON looks like the solution. Code that was written without it then leaves transactions open, and their locks with them.
*/
