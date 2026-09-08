/*
===============================================================================
FILE NAME:    04-Unique-And-Null-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  A unique column with several NULL values.
===============================================================================
1. GOAL:       Show the behaviour of SQL Server on the same data.
2. TABLES:     dbo.ShippingOrders.
3. LOGIC:      - The numbered results have the same number in the other file.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: The normal unique index is refused by the data
PRINT '== 1 A normal unique index on the same column';
BEGIN TRY
    CREATE UNIQUE INDEX ux_Demo ON dbo.ShippingOrders (tracking_number);
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorText;
END CATCH;
GO

-- STEP 2: The filtered index accepts the NULL rows and still refuses a duplicate
PRINT '== 2 The same number twice, with the filtered index';
BEGIN TRY
    UPDATE dbo.ShippingOrders SET tracking_number = 'TRK00000001' WHERE order_id = 2;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS ErrorNumber,
           (SELECT COUNT(*) FROM dbo.ShippingOrders o WHERE o.tracking_number IS NULL) AS OrdersWithoutNumber;
END CATCH;
GO

/*
LOGIC EXPLANATION:
1. SQL Server writes NULL into the index like a value, so the second one is a duplicate.
2. WHERE tracking_number IS NOT NULL leaves those rows out, and that is the rule of Oracle again.
3. The filtered index is not a constraint. A foreign key cannot refer to it, and it needs QUOTED_IDENTIFIER ON, see trap 11.
*/
