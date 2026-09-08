/*
===============================================================================
FILE NAME:    05-Empty-Text-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  An empty text is stored as NULL or as a value of its own.
===============================================================================
1. GOAL:       Show the behaviour of SQL Server on the same data.
2. TABLES:     A temporary copy of dbo.ShippingOrders.
3. LOGIC:      - The numbered results have the same number in the other file.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: The same 30 notes, written by an application that sends ''
-- The copy has no CHECK constraint, like a table that was translated without one
SELECT o.order_id, o.note INTO #Orders FROM dbo.ShippingOrders o;

UPDATE #Orders
SET note = ''
WHERE order_id % 17 = 0 AND order_id % 11 <> 0 AND order_id % 13 <> 0;

PRINT '== 1 How the notes can be found';
SELECT SUM(IIF(o.note IS NULL, 1, 0)) AS IsNullFinds,
       SUM(IIF(o.note = '', 1, 0)) AS EmptyFinds
FROM #Orders o;

DROP TABLE #Orders;
GO

-- STEP 2: The target table refuses the third state
PRINT '== 2 The real table';
BEGIN TRY
    UPDATE dbo.ShippingOrders SET note = '' WHERE order_id = 17;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS ErrorNumber, 'refused by ck_ShippingOrders_note' AS Result;
END CATCH;

-- STEP 3: NULLIF is not the exact replacement, because of trap 1
PRINT '== 3 A note of two spaces';
SELECT IIF(NULLIF('  ', '') IS NULL, 'becomes NULL', 'stays') AS WithNullif,
       IIF(CASE WHEN DATALENGTH('  ') > 0 THEN '  ' END IS NULL, 'becomes NULL', 'stays') AS WithDatalength;
GO

/*
LOGIC EXPLANATION:
1. The loaded data has no '', because Oracle had already turned it into NULL. The problem starts with the first new row after the migration.
2. A CHECK constraint makes a silent difference loud.
*/
