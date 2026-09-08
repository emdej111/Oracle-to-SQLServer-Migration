/*
===============================================================================
FILE NAME:    01-Row-Counts-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  Row counts of all tables.
===============================================================================
1. GOAL:       Find missing or doubled rows first, because every later check depends on it.
2. TABLES:     All seven tables (read only).
3. LOGIC:      - Count the rows of every table.
               - The names are written the same way on both sides.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: One line per table
SELECT CONCAT('C1|LOCATIONS|', COUNT(*)) FROM dbo.Locations UNION ALL
SELECT CONCAT('C1|ITEMS|', COUNT(*)) FROM dbo.Items UNION ALL
SELECT CONCAT('C1|STOCK|', COUNT(*)) FROM dbo.Stock UNION ALL
SELECT CONCAT('C1|SHIPPING_ORDERS|', COUNT(*)) FROM dbo.ShippingOrders UNION ALL
SELECT CONCAT('C1|ORDER_LINES|', COUNT(*)) FROM dbo.OrderLines UNION ALL
SELECT CONCAT('C1|PICK_TASKS|', COUNT(*)) FROM dbo.PickTasks UNION ALL
SELECT CONCAT('C1|EVENT_LOG|', COUNT(*)) FROM dbo.EventLog;
GO

/*
LOGIC EXPLANATION:
1. Equal counts prove only that nothing is missing. A row with a wrong value is still counted.
*/
