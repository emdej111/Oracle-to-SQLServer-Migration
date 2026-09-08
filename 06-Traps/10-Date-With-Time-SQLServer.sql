/*
===============================================================================
FILE NAME:    10-Date-With-Time-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  The same type name, with or without the time.
===============================================================================
1. GOAL:       Show the behaviour of SQL Server on the same data.
2. TABLES:     dbo.ShippingOrders (read only).
3. LOGIC:      - The numbered results have the same number in the other file.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: One value, in the type with the same name and in the right one
PRINT '== 1 Order 123';
SELECT CAST(o.order_date AS DATE) AS AsDate, o.order_date AS AsDatetime2
FROM dbo.ShippingOrders o
WHERE o.order_id = 123;

-- STEP 2: Orders with exactly this date
PRINT '== 2 Orders where order_date = March 6';
SELECT SUM(IIF(CAST(o.order_date AS DATE) = '2026-03-06', 1, 0)) AS OrdersAsDate,
       SUM(IIF(o.order_date = '2026-03-06', 1, 0)) AS OrdersAsDatetime2
FROM dbo.ShippingOrders o;

-- STEP 3: What can be lost
PRINT '== 3 Orders that have a time';
SELECT COUNT(*) AS Orders
FROM dbo.ShippingOrders o
WHERE o.order_date <> CAST(CAST(o.order_date AS DATE) AS DATETIME2(0));
GO

/*
LOGIC EXPLANATION:
1. A load into DATE cuts the time off without a warning. After the source is switched off it cannot be brought back.
2. DATETIME2(0) holds exactly what the Oracle DATE holds.
*/
