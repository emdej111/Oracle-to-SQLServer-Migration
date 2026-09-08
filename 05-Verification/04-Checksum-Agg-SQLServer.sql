/*
===============================================================================
FILE NAME:    04-Checksum-Agg-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  CHECKSUM_AGG, and what it is good for.
===============================================================================
1. GOAL:       Give every table a quick fingerprint inside SQL Server.
2. TABLES:     All seven tables (read only).
3. LOGIC:      - Calculate the checksum of every table.
               - Show two changes that it does not notice.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: One number per table, to compare SQL Server with SQL Server
SELECT 'Locations' AS TableName, COUNT(*) AS RowsInTable, CHECKSUM_AGG(BINARY_CHECKSUM(*)) AS TableChecksum FROM dbo.Locations UNION ALL
SELECT 'Items' AS TableName, COUNT(*) AS RowsInTable, CHECKSUM_AGG(BINARY_CHECKSUM(*)) AS TableChecksum FROM dbo.Items UNION ALL
SELECT 'Stock' AS TableName, COUNT(*) AS RowsInTable, CHECKSUM_AGG(BINARY_CHECKSUM(*)) AS TableChecksum FROM dbo.Stock UNION ALL
SELECT 'ShippingOrders' AS TableName, COUNT(*) AS RowsInTable, CHECKSUM_AGG(BINARY_CHECKSUM(*)) AS TableChecksum FROM dbo.ShippingOrders UNION ALL
SELECT 'OrderLines' AS TableName, COUNT(*) AS RowsInTable, CHECKSUM_AGG(BINARY_CHECKSUM(*)) AS TableChecksum FROM dbo.OrderLines UNION ALL
SELECT 'PickTasks' AS TableName, COUNT(*) AS RowsInTable, CHECKSUM_AGG(BINARY_CHECKSUM(*)) AS TableChecksum FROM dbo.PickTasks UNION ALL
SELECT 'EventLog' AS TableName, COUNT(*) AS RowsInTable, CHECKSUM_AGG(BINARY_CHECKSUM(*)) AS TableChecksum FROM dbo.EventLog;
GO

-- STEP 2: Equal pairs cancel each other out
SELECT 'one pair of 7' AS Content, CHECKSUM_AGG(v.n) AS TableChecksum FROM (VALUES (7), (7)) v (n) UNION ALL
SELECT 'one pair of 9', CHECKSUM_AGG(v.n) FROM (VALUES (9), (9)) v (n);

-- STEP 3: CHECKSUM uses the collation, so a difference only in case is not seen
SELECT CHECKSUM('CUST-024') AS UpperCase, CHECKSUM('cust-024') AS LowerCase,
       BINARY_CHECKSUM('CUST-024') AS UpperBinary, BINARY_CHECKSUM('cust-024') AS LowerBinary;
GO

/*
LOGIC EXPLANATION:
1. Oracle has no function with the same algorithm, so this number cannot be compared between the two databases.
2. Inside SQL Server it is useful: before and after a step, or between a test and a production copy.
3. A different checksum proves a difference. An equal one does not prove equality.
*/
