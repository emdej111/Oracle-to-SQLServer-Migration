/*
===============================================================================
FILE NAME:    03-Null-And-Number-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  A number joined with NULL, and a number joined with a text.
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

-- STEP 1: + between numbers is an addition
PRINT '== 1 Fixed values';
SELECT NULL + 5 AS NullAndFive, '7' + 5 AS SevenAndFive, 2 + 1 AS TwoAndOne;

PRINT '== 2 Priority joined with a digit from 0 to 6';
SELECT COUNT(*) AS Orders,
       SUM(IIF(q.SortKey IS NULL, 1, 0)) AS KeysNull,
       MIN(q.SortKey) AS Lowest, MAX(q.SortKey) AS Highest
FROM (SELECT o.priority + o.order_id % 7 AS SortKey FROM dbo.ShippingOrders o) q;

-- STEP 3: CONCAT gives the values of Oracle
PRINT '== 3 The same with CONCAT';
SELECT CONCAT(NULL, 5) AS NullAndFive, CONCAT('7', 5) AS SevenAndFive, CONCAT(2, 1) AS TwoAndOne,
       (SELECT MIN(CONCAT(o.priority, o.order_id % 7)) FROM dbo.ShippingOrders o) AS Lowest,
       (SELECT MAX(CONCAT(o.priority, o.order_id % 7)) FROM dbo.ShippingOrders o) AS Highest;
GO

/*
LOGIC EXPLANATION:
1. If one side of + is a number, SQL Server adds. '7' + 5 is 12 and not '75'.
2. CONCAT always joins, whatever the types are.
*/
