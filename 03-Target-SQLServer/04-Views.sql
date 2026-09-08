/*
===============================================================================
FILE NAME:    04-Views.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
TRANSLATES:   01-Source-Oracle/03-Views.sql.
DESCRIPTION:  The four reporting views.
===============================================================================
1. GOAL:       Give reports the same rows and values as before.
2. TABLES:     dbo.ShippingOrders, dbo.OrderLines, dbo.Stock, dbo.Items, dbo.Locations.
3. LOGIC:      - The (+) syntax becomes LEFT JOIN.
               - DECODE becomes CASE, with its own branch for NULL.
               - CONNECT BY becomes a recursive CTE.
===============================================================================
*/

USE WarehouseOps;
GO

-- The filtered index on tracking_number needs these two settings
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: One row per order, also for orders without lines
-- CASE o.carrier_code WHEN NULL would never be true, because nothing equals NULL.
-- DECODE does find NULL, so that branch needs IS NULL.
CREATE OR ALTER VIEW dbo.vw_OrderOverview AS
SELECT o.order_id AS OrderId,
       o.order_number AS OrderNumber,
       o.customer_ref AS CustomerRef,
       CASE o.status WHEN 'NEW' THEN 'Waiting'
                     WHEN 'ALLOCATED' THEN 'Ready to pick'
                     WHEN 'PARTIAL' THEN 'Missing stock'
                     WHEN 'SHIPPED' THEN 'Shipped'
                     ELSE 'Other' END AS StatusText,
       CASE WHEN o.carrier_code IS NULL THEN 'Unassigned'
            WHEN o.carrier_code = 'EXP' THEN 'Express'
            WHEN o.carrier_code = 'PAL' THEN 'Pallet'
            ELSE 'Standard' END AS CarrierText,
       CAST(o.order_date AS DATE) AS OrderDay,
       CONVERT(VARCHAR(16), o.order_date, 120) AS OrderTime,
       COUNT(l.order_line_id) AS LineCount,
       ISNULL(SUM(l.ordered_qty), 0) AS OrderedQty,
       ISNULL(SUM(l.picked_qty), 0) AS PickedQty,
       -- Multiplied before it is divided, because a DECIMAL division keeps only
       -- a limited number of decimals and Oracle keeps about 38
       CAST(ROUND(ISNULL(SUM(l.picked_qty), 0) * 100 / SUM(l.ordered_qty), 1)
            AS DECIMAL(9, 1)) AS PickedPercent
FROM dbo.ShippingOrders o
LEFT JOIN dbo.OrderLines l
    ON o.order_id = l.order_id
GROUP BY o.order_id, o.order_number, o.customer_ref, o.status,
         o.carrier_code, o.order_date;
GO

-- STEP 2: Every bin, also the empty ones
-- CONCAT treats NULL as empty text, as || does in Oracle. With + the whole label
-- would become NULL for every row without a lot.
CREATE OR ALTER VIEW dbo.vw_StockByLocation AS
SELECT b.location_code AS LocationCode,
       i.item_code AS ItemCode,
       CONCAT(b.location_code, ' / ', i.item_code, ' / ', s.lot_number) AS StockLabel,
       ISNULL(s.quantity, 0) AS Quantity,
       CASE WHEN s.last_count_date IS NOT NULL
            THEN 'Counted' ELSE 'Never counted' END AS CountState
FROM dbo.Locations b
LEFT JOIN dbo.Stock s
    ON b.location_id = s.location_id
LEFT JOIN dbo.Items i
    ON s.item_id = i.item_id
WHERE b.location_type = 'BIN'; -- a filter on the side that always exists
GO

-- STEP 3: The location tree
CREATE OR ALTER VIEW dbo.vw_LocationTree AS
WITH Tree AS (
    -- Anchor: START WITH in Oracle
    SELECT t.location_id, t.location_code, 1 AS TreeLevel,
           CAST('/' + t.location_code AS VARCHAR(4000)) AS TreePath
    FROM dbo.Locations t
    WHERE t.parent_location_id IS NULL

    UNION ALL

    -- Recursion: CONNECT BY PRIOR in Oracle
    SELECT c.location_id, c.location_code, p.TreeLevel + 1,
           CAST(p.TreePath + '/' + c.location_code AS VARCHAR(4000))
    FROM dbo.Locations c
    JOIN Tree p
        ON c.parent_location_id = p.location_id
)
SELECT t.location_id AS LocationId,
       t.TreeLevel,
       CONCAT(REPLICATE('  ', t.TreeLevel - 1), t.location_code) AS TreeText,
       t.TreePath,
       CASE WHEN EXISTS (SELECT 1 FROM dbo.Locations c
                         WHERE c.parent_location_id = t.location_id)
            THEN 0 ELSE 1 END AS IsLeaf
FROM Tree t;
GO

-- STEP 4: Orders that should already have been shipped
CREATE OR ALTER VIEW dbo.vw_LateOrders AS
SELECT o.order_number AS OrderNumber,
       o.ship_by_date AS ShipByDate,
       DATEDIFF(DAY, o.ship_by_date, SYSDATETIME()) AS DaysLate
FROM dbo.ShippingOrders o
WHERE o.ship_by_date < SYSDATETIME()
  AND o.status IN ('NEW', 'ALLOCATED', 'PARTIAL');
GO

/*
LOGIC EXPLANATION:
1. DATEDIFF(DAY) counts how many midnights lie between two values. That equals
   TRUNC(a) - TRUNC(b) in Oracle, but not a - b without TRUNC.
2. The recursive CTE builds level and path itself. Oracle offered them ready made
   as LEVEL and SYS_CONNECT_BY_PATH.
3. A recursive CTE stops with an error after 100 levels. This tree has 4.
*/
