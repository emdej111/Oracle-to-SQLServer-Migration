/*
===============================================================================
FILE NAME:    07-Null-In-Sort-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  NULL is sorted last or first.
===============================================================================
1. GOAL:       Show the behaviour of Oracle on the data of this repository.
2. TABLES:     STOCK, SHIPPING_ORDERS. Everything is rolled back.
3. LOGIC:      - The numbered results have the same number in the other file.
===============================================================================
*/

SET FEEDBACK OFF
SET SERVEROUTPUT ON
SET MARKUP CSV ON DELIMITER '|' QUOTE OFF
SET NULL NULL

-- STEP 1: The bins of one item, in the order in which they are emptied
PROMPT == 1 Bins of item 4
SELECT s.stock_id AS StockId, TO_CHAR(s.last_count_date, 'YYYY-MM-DD') AS LastCount
FROM stock s
WHERE s.item_id = 4
ORDER BY s.last_count_date, s.stock_id;

-- STEP 2: The same order, allocated by the package
PROMPT == 2 Bins chosen by allocate_order for SO-000436
BEGIN
    pkg_warehouse.allocate_order(436);
END;
/
SELECT l.line_no AS LineNo, l.item_id AS ItemId, t.stock_id AS StockId, t.quantity AS Quantity
FROM pick_tasks t, order_lines l
WHERE t.order_line_id = l.order_line_id AND l.order_id = 436
ORDER BY l.line_no, t.stock_id;
ROLLBACK;

-- STEP 3: How many items are affected
PROMPT == 3 Items whose first bin depends on the place of NULL
SELECT COUNT(*) AS Items
FROM (SELECT s.item_id,
             MIN(s.stock_id) KEEP (DENSE_RANK FIRST ORDER BY s.last_count_date NULLS LAST, s.stock_id) AS bin_last,
             MIN(s.stock_id) KEEP (DENSE_RANK FIRST ORDER BY s.last_count_date NULLS FIRST, s.stock_id) AS bin_first
      FROM stock s
      GROUP BY s.item_id) q
WHERE q.bin_last <> q.bin_first;

/*
LOGIC EXPLANATION:
1. Oracle treats NULL as larger than every value, so it comes last in an ascending sort.
2. NULLS FIRST and NULLS LAST exist, but old code rarely uses them.
*/
