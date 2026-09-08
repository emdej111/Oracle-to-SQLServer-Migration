/*
===============================================================================
FILE NAME:    03-Views.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
DESCRIPTION:  Reporting views with legacy Oracle syntax.
===============================================================================
1. GOAL:       Create the four views that reports read from.
2. TABLES:     SHIPPING_ORDERS, ORDER_LINES, STOCK, ITEMS, LOCATIONS.
3. LOGIC:      - Outer joins are written with the old (+) syntax.
               - Values are translated with DECODE and NVL.
               - The location tree is read with CONNECT BY.
===============================================================================
*/

-- STEP 1: One row per order, also for orders without lines
-- DECODE treats NULL as equal to NULL, which a simple CASE does not do.
CREATE OR REPLACE VIEW vw_order_overview AS
SELECT o.order_id AS OrderId,
       o.order_number AS OrderNumber,
       o.customer_ref AS CustomerRef,
       DECODE(o.status, 'NEW', 'Waiting',
                        'ALLOCATED', 'Ready to pick',
                        'PARTIAL', 'Missing stock',
                        'SHIPPED', 'Shipped',
                        'Other') AS StatusText,
       DECODE(o.carrier_code, NULL, 'Unassigned',
                              'EXP', 'Express',
                              'PAL', 'Pallet',
                              'Standard') AS CarrierText,
       TRUNC(o.order_date) AS OrderDay,
       TO_CHAR(o.order_date, 'YYYY-MM-DD HH24:MI') AS OrderTime,
       COUNT(l.order_line_id) AS LineCount,
       NVL(SUM(l.ordered_qty), 0) AS OrderedQty,
       NVL(SUM(l.picked_qty), 0) AS PickedQty,
       ROUND(NVL(SUM(l.picked_qty), 0) / SUM(l.ordered_qty) * 100, 1) AS PickedPercent
FROM shipping_orders o, order_lines l
WHERE o.order_id = l.order_id (+)
GROUP BY o.order_id, o.order_number, o.customer_ref, o.status,
         o.carrier_code, o.order_date;

-- STEP 2: Every bin, also the empty ones
-- NULL joined with || disappears, so a missing lot leaves the text usable.
CREATE OR REPLACE VIEW vw_stock_by_location AS
SELECT b.location_code AS LocationCode,
       i.item_code AS ItemCode,
       b.location_code || ' / ' || i.item_code || ' / ' || s.lot_number AS StockLabel,
       NVL(s.quantity, 0) AS Quantity,
       NVL2(s.last_count_date, 'Counted', 'Never counted') AS CountState
FROM locations b, stock s, items i
WHERE b.location_id = s.location_id (+)
  AND s.item_id = i.item_id (+)
  AND b.location_type = 'BIN';

-- STEP 3: The location tree
CREATE OR REPLACE VIEW vw_location_tree AS
SELECT t.location_id AS LocationId,
       LEVEL AS TreeLevel,
       LPAD(' ', 2 * (LEVEL - 1)) || t.location_code AS TreeText,
       SYS_CONNECT_BY_PATH(t.location_code, '/') AS TreePath,
       CONNECT_BY_ISLEAF AS IsLeaf
FROM locations t
START WITH t.parent_location_id IS NULL
CONNECT BY PRIOR t.location_id = t.parent_location_id;

-- STEP 4: Orders that should already have been shipped
-- Subtracting two dates gives a number of days, with decimals if the time differs.
CREATE OR REPLACE VIEW vw_late_orders AS
SELECT o.order_number AS OrderNumber,
       o.ship_by_date AS ShipByDate,
       TRUNC(SYSDATE) - TRUNC(o.ship_by_date) AS DaysLate
FROM shipping_orders o
WHERE o.ship_by_date < SYSDATE
  AND o.status IN ('NEW', 'ALLOCATED', 'PARTIAL');

/*
LOGIC EXPLANATION:
1. The (+) stands on the side that may be missing. In VW_STOCK_BY_LOCATION it
   has to be repeated for ITEMS, otherwise the empty bins would disappear.
2. For an order without lines PickedPercent is NULL and not an error, because
   SUM over no rows is NULL and not zero.
3. VW_LOCATION_TREE has no fixed order. The query that reads it has to sort it.
*/
