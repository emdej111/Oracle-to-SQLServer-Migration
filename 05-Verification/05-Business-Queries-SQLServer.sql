/*
===============================================================================
FILE NAME:    05-Business-Queries-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  Thirteen business queries.
===============================================================================
1. GOAL:       Compare what users would see, row by row and in the same order.
2. TABLES:     All tables and views of the schema (read only).
3. LOGIC:      - Every line starts with the number of its query.
               - Numbers and dates are written in the agreed format.
               - compare.py compares the lines including their order.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: Orders per status and carrier
SELECT CONCAT('B01|', o.status, '|', ISNULL(o.carrier_code, '<NULL>'), '|', COUNT(*))
FROM dbo.ShippingOrders o
GROUP BY o.status, o.carrier_code
ORDER BY o.status, IIF(o.carrier_code IS NULL, 1, 0), o.carrier_code;
GO

-- STEP 2: The order overview, every row of the view
-- The codes are binary and the texts of the view are not, so CONCAT needs one collation
SELECT CONCAT('B02|', v.OrderNumber COLLATE DATABASE_DEFAULT, '|',
              v.CustomerRef COLLATE DATABASE_DEFAULT, '|', v.StatusText, '|', v.CarrierText,
              '|', CONVERT(CHAR(10), v.OrderDay, 120), '|', v.OrderTime, '|', v.LineCount,
              '|', v.OrderedQty, '|', v.PickedQty, '|', v.PickedPercent)
FROM dbo.vw_OrderOverview v
ORDER BY v.OrderNumber;
GO

-- STEP 3: Stock per bin, every row of the view
SELECT CONCAT('B03|', v.LocationCode COLLATE DATABASE_DEFAULT, '|',
              v.ItemCode COLLATE DATABASE_DEFAULT, '|[', v.StockLabel COLLATE DATABASE_DEFAULT, ']|',
              v.Quantity, '|', v.CountState)
FROM dbo.vw_StockByLocation v
ORDER BY v.LocationCode, v.ItemCode, v.StockLabel COLLATE Latin1_General_100_BIN2;
GO

-- STEP 4: The location tree
SELECT CONCAT('B04|', v.TreeLevel, '|', v.TreeText COLLATE DATABASE_DEFAULT, '|',
              v.TreePath COLLATE DATABASE_DEFAULT, '|', v.IsLeaf)
FROM dbo.vw_LocationTree v
ORDER BY v.TreePath COLLATE Latin1_General_100_BIN2;
GO

-- STEP 5: Late orders, depends on today, so both sides must run at the same time
SELECT CONCAT('B05|', v.OrderNumber, '|', CONVERT(CHAR(19), v.ShipByDate, 120), '|', v.DaysLate)
FROM dbo.vw_LateOrders v
ORDER BY v.OrderNumber;
GO

-- STEP 6: The ten items with the highest picked value
SELECT TOP (10) CONCAT('B06|', i.item_code, '|', CAST(SUM(l.picked_qty * i.unit_price) AS DECIMAL(19, 2)))
FROM dbo.OrderLines l
JOIN dbo.Items i
    ON l.item_id = i.item_id
WHERE l.picked_qty > 0
GROUP BY i.item_code
ORDER BY SUM(l.picked_qty * i.unit_price) DESC, i.item_code;
GO

-- STEP 7: Pieces per day, with a running total and the change to the day before
SELECT CONCAT('B07|', q.order_day, '|', q.pieces, '|',
              SUM(q.pieces) OVER (ORDER BY q.order_day), '|',
              ISNULL(CAST(q.pieces - LAG(q.pieces) OVER (ORDER BY q.order_day) AS VARCHAR(30)), '<NULL>'))
FROM (SELECT CAST(o.order_date AS DATE) AS order_day,
             CAST(SUM(l.ordered_qty) AS DECIMAL(19, 0)) AS pieces -- all quantities on order lines are whole
      FROM dbo.ShippingOrders o
      JOIN dbo.OrderLines l
          ON o.order_id = l.order_id
      GROUP BY CAST(o.order_date AS DATE)) q
ORDER BY q.order_day;
GO

-- STEP 8: Work per picker
SELECT CONCAT('B08|', t.assigned_to, '|', COUNT(*), '|', CAST(ROUND(AVG(t.quantity), 3) AS DECIMAL(9, 3)),
              '|', CAST(ROUND(AVG(DATEDIFF(SECOND, t.created_date, t.completed_date) / 60.0), 1) AS DECIMAL(9, 1)))
FROM dbo.PickTasks t
WHERE t.status = 'DONE'
GROUP BY t.assigned_to
ORDER BY t.assigned_to;
GO

-- STEP 9: Weight per order, uses the rounded weight in the target
SELECT CONCAT('B09|', o.order_number, '|', CAST(SUM(l.ordered_qty * i.unit_weight) AS DECIMAL(19, 3)))
FROM dbo.ShippingOrders o
JOIN dbo.OrderLines l
    ON o.order_id = l.order_id
JOIN dbo.Items i
    ON l.item_id = i.item_id
GROUP BY o.order_number
ORDER BY o.order_number;
GO

-- STEP 10: The next 30 orders to work on, the order of the rows matters
SELECT CONCAT('B10|', q.rn, '|', q.order_number, '|', ISNULL(CAST(q.priority AS VARCHAR(10)), '<NULL>'))
FROM (SELECT o.order_number, o.priority,
             ROW_NUMBER() OVER (ORDER BY IIF(o.priority IS NULL, 1, 0), o.priority,
                                         o.order_date, o.order_id) AS rn
      FROM dbo.ShippingOrders o
      WHERE o.status = 'NEW') q
WHERE q.rn <= 30
ORDER BY q.rn;
GO

-- STEP 11: Stock per lot, the length keeps 'LOT-08' and 'LOT-08 ' apart
SELECT CONCAT('B11|[', s.lot_number, ']|', COUNT(*), '|', SUM(s.quantity))
FROM dbo.Stock s
GROUP BY s.lot_number, s.lot_length
ORDER BY IIF(s.lot_number IS NULL, 1, 0), s.lot_number, s.lot_length;
GO

-- STEP 12: Orders per customer reference
SELECT CONCAT('B12|', o.customer_ref, '|', COUNT(*))
FROM dbo.ShippingOrders o
GROUP BY o.customer_ref
ORDER BY o.customer_ref;
GO

-- STEP 13: An order number that was typed with a space at the end
SELECT CONCAT('B13|', warehouse.fn_GetOrderStatus('SO-000401 '));
GO

/*
LOGIC EXPLANATION:
1. B05 reads VW_LATE_ORDERS. compare.py starts both sides at the same moment.
2. B09 and B13 are expected to differ. The README explains why.
3. B10 and B11 were the queries where a literal translation fails, see file 07.
*/
