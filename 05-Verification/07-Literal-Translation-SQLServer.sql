/*
===============================================================================
FILE NAME:    07-Literal-Translation-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  Seven queries as a literal translation would write them.
===============================================================================
1. GOAL:       Measure how wrong the result is when nobody notices the difference.
2. TABLES:     dbo.ShippingOrders, dbo.OrderLines, dbo.Stock (read only).
3. LOGIC:      - Oracle gives the correct result.
               - SQL Server runs the obvious translation, on purpose.
               - compare.py counts the lines that Oracle does not have, or has differently.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: ORDER BY taken over word for word, so NULL comes first
SELECT TOP (30) CONCAT('L01|', ROW_NUMBER() OVER (ORDER BY o.priority, o.order_date, o.order_id),
                       '|', o.order_number)
FROM dbo.ShippingOrders o
WHERE o.status = 'NEW'
ORDER BY o.priority, o.order_date, o.order_id;
GO

-- STEP 2: || replaced by +
SELECT CONCAT('L02|', s.stock_id, '|',
              ISNULL('Item ' + CAST(s.item_id AS VARCHAR(10)) + ' lot ' + s.lot_number + '.', 'NULL'))
FROM dbo.Stock s
ORDER BY s.stock_id;
GO

-- STEP 3: GROUP BY taken over word for word, LENGTH replaced by LEN
SELECT CONCAT('L03|', LEN(s.lot_number), '|[', s.lot_number, ']|', COUNT(*))
FROM dbo.Stock s
WHERE s.lot_number IS NOT NULL
GROUP BY s.lot_number
ORDER BY s.lot_number;
GO

-- STEP 4: The column with the default collation of the database
SELECT CONCAT('L04|', UPPER(q.customer_ref), '|', COUNT(*))
FROM (SELECT o.customer_ref COLLATE DATABASE_DEFAULT AS customer_ref FROM dbo.ShippingOrders o) q
GROUP BY q.customer_ref
ORDER BY UPPER(q.customer_ref), COUNT(*);
GO

-- STEP 5: Quantities as INT, because all of them are whole numbers
SELECT CONCAT('L05|', o.order_number, '|',
              CAST(SUM(CAST(l.picked_qty AS INT)) / SUM(CAST(l.ordered_qty AS INT)) AS DECIMAL(9, 2)))
FROM dbo.ShippingOrders o
JOIN dbo.OrderLines l
    ON o.order_id = l.order_id
WHERE o.status = 'SHIPPED'
GROUP BY o.order_number
ORDER BY o.order_number;
GO

-- STEP 6: The column with the type DATE
SELECT CONCAT('L06|', o.order_number)
FROM dbo.ShippingOrders o
WHERE CAST(o.order_date AS DATE) BETWEEN '2026-03-02' AND '2026-03-06'
ORDER BY o.order_number;
GO

-- STEP 7: DECODE replaced by a simple CASE
SELECT CONCAT('L07|', o.order_number, '|',
              CASE o.carrier_code WHEN NULL THEN 'Unassigned' WHEN 'EXP' THEN 'Express' ELSE 'Standard' END)
FROM dbo.ShippingOrders o
ORDER BY o.order_number;
GO

/*
LOGIC EXPLANATION:
1. None of these queries raises an error.
2. This file is not part of the migration. It shows what the decisions of folder 03 prevent.
*/
