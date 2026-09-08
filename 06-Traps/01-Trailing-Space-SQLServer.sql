/*
===============================================================================
FILE NAME:    01-Trailing-Space-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  A space at the end of a text is compared or ignored.
===============================================================================
1. GOAL:       Show the behaviour of SQL Server on the same data.
2. TABLES:     dbo.ShippingOrders, dbo.Stock (read only).
3. LOGIC:      - The numbered results have the same number in the other file.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: Search with a space that does not belong there
PRINT '== 1 Search for ''SO-000401 ''';
SELECT COUNT(*) AS RowsFound
FROM dbo.ShippingOrders o
WHERE o.order_number = 'SO-000401 ';

-- STEP 2: Different lots, taken over word for word
PRINT '== 2 Stock of the lots 04';
SELECT CONCAT('[', s.lot_number, ']') AS Lot, LEN(s.lot_number) AS TextLength, COUNT(*) AS StockRows
FROM dbo.Stock s
WHERE s.lot_number LIKE 'LOT-04%'
GROUP BY s.lot_number
ORDER BY s.lot_number;

-- STEP 3: DATALENGTH counts the space, = and LEN do not
PRINT '== 3 The same with DATALENGTH';
SELECT CONCAT('[', s.lot_number, ']') AS Lot, DATALENGTH(s.lot_number) AS TextLength, COUNT(*) AS StockRows
FROM dbo.Stock s
WHERE s.lot_number LIKE 'LOT-04%'
GROUP BY s.lot_number, DATALENGTH(s.lot_number)
ORDER BY DATALENGTH(s.lot_number);
GO

/*
LOGIC EXPLANATION:
1. SQL Server fills the shorter text with spaces before it compares. This is part of the SQL standard and does not depend on the collation, the binary one does it too.
2. LEN does not count the space either, so the usual check of the length does not find it.
*/
