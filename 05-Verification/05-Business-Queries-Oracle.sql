/*
===============================================================================
FILE NAME:    05-Business-Queries-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  Thirteen business queries.
===============================================================================
1. GOAL:       Compare what users would see, row by row and in the same order.
2. TABLES:     All tables and views of the schema (read only).
3. LOGIC:      - Every line starts with the number of its query.
               - Numbers and dates are written in the agreed format.
               - compare.py compares the lines including their order.
===============================================================================
*/

SET HEADING OFF
SET FEEDBACK OFF
SET PAGESIZE 0
SET LINESIZE 32767
SET TRIMOUT ON

-- STEP 1: Orders per status and carrier
SELECT 'B01|' || o.status || '|' || NVL(o.carrier_code, '<NULL>') || '|' || COUNT(*)
FROM shipping_orders o
GROUP BY o.status, o.carrier_code
ORDER BY o.status, o.carrier_code;

-- STEP 2: The order overview, every row of the view
SELECT 'B02|' || v.OrderNumber || '|' || v.CustomerRef || '|' || v.StatusText || '|' || v.CarrierText
       || '|' || TO_CHAR(v.OrderDay, 'YYYY-MM-DD') || '|' || v.OrderTime || '|' || v.LineCount
       || '|' || TO_CHAR(v.OrderedQty, 'FM999990.000') || '|' || TO_CHAR(v.PickedQty, 'FM999990.000')
       || '|' || TO_CHAR(v.PickedPercent, 'FM990.0')
FROM vw_order_overview v
ORDER BY v.OrderNumber;

-- STEP 3: Stock per bin, every row of the view
SELECT 'B03|' || v.LocationCode || '|' || v.ItemCode || '|[' || v.StockLabel || ']|'
       || TO_CHAR(v.Quantity, 'FM999990.000') || '|' || v.CountState
FROM vw_stock_by_location v
ORDER BY v.LocationCode, v.ItemCode, v.StockLabel;

-- STEP 4: The location tree
SELECT 'B04|' || v.TreeLevel || '|' || v.TreeText || '|' || v.TreePath || '|' || v.IsLeaf
FROM vw_location_tree v
ORDER BY v.TreePath;

-- STEP 5: Late orders, depends on today, so both sides must run at the same time
SELECT 'B05|' || v.OrderNumber || '|' || TO_CHAR(v.ShipByDate, 'YYYY-MM-DD HH24:MI:SS') || '|' || v.DaysLate
FROM vw_late_orders v
ORDER BY v.OrderNumber;

-- STEP 6: The ten items with the highest picked value
SELECT 'B06|' || q.item_code || '|' || TO_CHAR(q.picked_value, 'FM99999990.00')
FROM (SELECT i.item_code, SUM(l.picked_qty * i.unit_price) AS picked_value
      FROM order_lines l, items i
      WHERE l.item_id = i.item_id AND l.picked_qty > 0
      GROUP BY i.item_code
      ORDER BY picked_value DESC, i.item_code) q
WHERE ROWNUM <= 10;

-- STEP 7: Pieces per day, with a running total and the change to the day before
SELECT 'B07|' || TO_CHAR(q.order_day, 'YYYY-MM-DD') || '|' || q.pieces || '|'
       || SUM(q.pieces) OVER (ORDER BY q.order_day) || '|'
       || NVL(TO_CHAR(q.pieces - LAG(q.pieces) OVER (ORDER BY q.order_day)), '<NULL>')
FROM (SELECT TRUNC(o.order_date) AS order_day, SUM(l.ordered_qty) AS pieces
      FROM shipping_orders o, order_lines l
      WHERE o.order_id = l.order_id
      GROUP BY TRUNC(o.order_date)) q
ORDER BY q.order_day;

-- STEP 8: Work per picker
SELECT 'B08|' || t.assigned_to || '|' || COUNT(*) || '|' || TO_CHAR(ROUND(AVG(t.quantity), 3), 'FM990.000')
       || '|' || TO_CHAR(ROUND(AVG((t.completed_date - t.created_date) * 1440), 1), 'FM99990.0')
FROM pick_tasks t
WHERE t.status = 'DONE'
GROUP BY t.assigned_to
ORDER BY t.assigned_to;

-- STEP 9: Weight per order, uses the rounded weight in the target
SELECT 'B09|' || o.order_number || '|' || TO_CHAR(SUM(l.ordered_qty * i.unit_weight), 'FM999990.000')
FROM shipping_orders o, order_lines l, items i
WHERE o.order_id = l.order_id AND l.item_id = i.item_id
GROUP BY o.order_number
ORDER BY o.order_number;

-- STEP 10: The next 30 orders to work on, the order of the rows matters
SELECT 'B10|' || ROWNUM || '|' || q.order_number || '|' || NVL(TO_CHAR(q.priority), '<NULL>')
FROM (SELECT o.order_number, o.priority
      FROM shipping_orders o
      WHERE o.status = 'NEW'
      ORDER BY o.priority, o.order_date, o.order_id) q
WHERE ROWNUM <= 30;

-- STEP 11: Stock per lot
SELECT 'B11|[' || s.lot_number || ']|' || COUNT(*) || '|' || TO_CHAR(SUM(s.quantity), 'FM999990.000')
FROM stock s
GROUP BY s.lot_number
ORDER BY s.lot_number;

-- STEP 12: Orders per customer reference
SELECT 'B12|' || o.customer_ref || '|' || COUNT(*)
FROM shipping_orders o
GROUP BY o.customer_ref
ORDER BY o.customer_ref;

-- STEP 13: An order number that was typed with a space at the end
SELECT 'B13|' || pkg_warehouse.get_order_status('SO-000401 ') FROM DUAL;

/*
LOGIC EXPLANATION:
1. B05 reads VW_LATE_ORDERS. compare.py starts both sides at the same moment.
2. B09 and B13 are expected to differ. The README explains why.
3. B10 and B11 were the queries where a literal translation fails, see file 07.
*/
