/*
===============================================================================
FILE NAME:    07-Literal-Translation-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  Seven queries as a literal translation would write them.
===============================================================================
1. GOAL:       Measure how wrong the result is when nobody notices the difference.
2. TABLES:     SHIPPING_ORDERS, ORDER_LINES, STOCK (read only).
3. LOGIC:      - Oracle gives the correct result.
               - SQL Server runs the obvious translation, on purpose.
               - compare.py counts the lines that Oracle does not have, or has differently.
===============================================================================
*/

SET HEADING OFF
SET FEEDBACK OFF
SET PAGESIZE 0
SET LINESIZE 32767
SET TRIMOUT ON

-- STEP 1: The next 30 orders to work on
SELECT 'L01|' || ROWNUM || '|' || q.order_number
FROM (SELECT o.order_number
      FROM shipping_orders o
      WHERE o.status = 'NEW'
      ORDER BY o.priority, o.order_date, o.order_id) q
WHERE ROWNUM <= 30;

-- STEP 2: Labels for the stock
SELECT 'L02|' || s.stock_id || '|' || ('Item ' || s.item_id || ' lot ' || s.lot_number || '.')
FROM stock s
ORDER BY s.stock_id;

-- STEP 3: Stock per lot
SELECT 'L03|' || LENGTH(s.lot_number) || '|[' || s.lot_number || ']|' || COUNT(*)
FROM stock s
WHERE s.lot_number IS NOT NULL
GROUP BY s.lot_number
ORDER BY s.lot_number;

-- STEP 4: Orders per customer reference
SELECT 'L04|' || UPPER(o.customer_ref) || '|' || COUNT(*)
FROM shipping_orders o
GROUP BY o.customer_ref
ORDER BY UPPER(o.customer_ref), COUNT(*);

-- STEP 5: Share of the picked pieces
SELECT 'L05|' || o.order_number || '|' || TO_CHAR(SUM(l.picked_qty) / SUM(l.ordered_qty), 'FM0.00')
FROM shipping_orders o, order_lines l
WHERE o.order_id = l.order_id AND o.status = 'SHIPPED'
GROUP BY o.order_number
ORDER BY o.order_number;

-- STEP 6: Orders up to the beginning of March 6
SELECT 'L06|' || o.order_number
FROM shipping_orders o
WHERE o.order_date BETWEEN DATE '2026-03-02' AND DATE '2026-03-06'
ORDER BY o.order_number;

-- STEP 7: The name of the carrier
SELECT 'L07|' || o.order_number || '|' || DECODE(o.carrier_code, NULL, 'Unassigned', 'EXP', 'Express', 'Standard')
FROM shipping_orders o
ORDER BY o.order_number;

/*
LOGIC EXPLANATION:
1. None of these queries raises an error.
2. This file is not part of the migration. It shows what the decisions of folder 03 prevent.
*/
