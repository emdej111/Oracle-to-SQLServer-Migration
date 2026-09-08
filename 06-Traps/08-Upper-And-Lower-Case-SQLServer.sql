/*
===============================================================================
FILE NAME:    08-Upper-And-Lower-Case-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  Two references that differ only in case.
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

-- STEP 1: One customer, with the usual collation and with the one of the target
PRINT '== 1 Orders of CUST-024';
SELECT SUM(IIF(o.customer_ref COLLATE DATABASE_DEFAULT = 'CUST-024', 1, 0)) AS UsualCollation,
       SUM(IIF(o.customer_ref = 'CUST-024', 1, 0)) AS BinaryCollation
FROM dbo.ShippingOrders o;

-- STEP 2: All customers
PRINT '== 2 Different customer references';
SELECT COUNT(DISTINCT o.customer_ref COLLATE DATABASE_DEFAULT) AS UsualCollation,
       COUNT(DISTINCT o.customer_ref) AS BinaryCollation
FROM dbo.ShippingOrders o;
GO

/*
LOGIC EXPLANATION:
1. The usual collation ends with CI, case insensitive. The binary collation of the column restores the behaviour of Oracle.
2. Whether cust-024 and CUST-024 really are two customers is a question for the owner of the data. The migration should ask it and not answer it by accident.
*/
