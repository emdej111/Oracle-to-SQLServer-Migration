/*
===============================================================================
FILE NAME:    06-Behaviour-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  The same working day on both sides, through the procedures.
===============================================================================
1. GOAL:       Compare what the code does, not only what the tables contain.
2. TABLES:     All tables. Everything is rolled back.
3. LOGIC:      - Create an order, allocate all orders, pick, close and restock.
               - Print the resulting tables with business keys.
               - Roll everything back, so the check can be repeated.
===============================================================================
*/

SET HEADING OFF
SET FEEDBACK OFF
SET PAGESIZE 0
SET LINESIZE 32767
SET TRIMOUT ON

VARIABLE v_order_id NUMBER
VARIABLE v_closed NUMBER

-- STEP 1: A new order that cannot be filled completely, two lines with the same item
BEGIN
    pkg_warehouse.create_order('SO-900001', 'CUST-777', 'EXP', '', :v_order_id);
    pkg_warehouse.add_order_line(:v_order_id, 'ITM-0015', 5);
    pkg_warehouse.add_order_line(:v_order_id, 'ITM-0001', 3);
    pkg_warehouse.add_order_line(:v_order_id, 'ITM-0015', 4);
END;
/

-- STEP 2: Allocate all waiting orders
BEGIN
    pkg_warehouse.allocate_open_orders(1000);
END;
/

SELECT 'A01|' || o.order_number || '|' || o.status
FROM shipping_orders o
ORDER BY o.order_number;

SELECT 'A02|' || o.order_number || '|' || l.line_no || '|' || b.location_code || '|['
       || s.lot_number || ']|' || TO_CHAR(t.quantity, 'FM999990.000')
FROM pick_tasks t, order_lines l, shipping_orders o, stock s, locations b
WHERE t.order_line_id = l.order_line_id AND l.order_id = o.order_id
  AND t.stock_id = s.stock_id AND s.location_id = b.location_id
  AND t.status = 'OPEN'
ORDER BY o.order_number, l.line_no, t.stock_id;

SELECT 'A03|' || o.order_number || '|' || l.line_no || '|' || t.stock_id
FROM pick_tasks t, order_lines l, shipping_orders o
WHERE t.order_line_id = l.order_line_id AND l.order_id = o.order_id
  AND t.pick_task_id = pkg_warehouse.get_next_task('PICKER01');

-- STEP 3: Confirm 150 tasks and close the finished orders
BEGIN
    FOR r IN (SELECT q.pick_task_id
              FROM (SELECT t.pick_task_id
                    FROM pick_tasks t, order_lines l
                    WHERE t.order_line_id = l.order_line_id AND t.status = 'OPEN'
                    ORDER BY l.order_id, l.line_no, t.stock_id) q
              WHERE ROWNUM <= 150) LOOP
        pkg_warehouse.confirm_pick(r.pick_task_id, 'PICKER01');
    END LOOP;
    pkg_warehouse.close_completed_orders(:v_closed);
END;
/

SELECT 'A04|closed|' || :v_closed FROM DUAL;

-- STEP 4: Put stock back, with and without a space at the end of the lot
DECLARE
    v_location_id  NUMBER;
BEGIN
    SELECT s.location_id INTO v_location_id
    FROM stock s
    WHERE s.item_id = 8 AND s.lot_number LIKE 'LOT-08 %';

    pkg_warehouse.upsert_stock(8, v_location_id, 'LOT-08', 10);
    pkg_warehouse.upsert_stock(8, v_location_id, 'LOT-08 ', 5);
    pkg_warehouse.upsert_stock(8, v_location_id, NULL, 1);
    pkg_warehouse.upsert_stock(8, v_location_id, '', 2);
END;
/

SELECT 'A05|' || s.item_id || '|' || s.location_id || '|[' || s.lot_number || ']|'
       || TO_CHAR(s.quantity, 'FM999990.000')
FROM stock s
ORDER BY s.item_id, s.location_id, s.lot_number;

SELECT 'A06|' || o.order_number || '|' || l.line_no || '|' || NVL(TO_CHAR(l.picked_qty, 'FM999990.000'), '<NULL>')
FROM order_lines l, shipping_orders o
WHERE l.order_id = o.order_id
ORDER BY o.order_number, l.line_no;

-- STEP 5: The log that the trigger wrote, and errors nobody expected
SELECT 'A07|' || o.order_number || '|' || e.message
FROM event_log e, shipping_orders o
WHERE e.reference_id = o.order_id AND e.event_type = 'STATUS'
ORDER BY o.order_number, e.event_id;

SELECT 'A08|errors|' || COUNT(*) FROM event_log e WHERE e.event_type = 'ERROR';

ROLLBACK;

-- STEP 6: The caller changes something, then a call fails
UPDATE items i SET i.pack_size = 99 WHERE i.item_id = 1;

BEGIN
    pkg_warehouse.allocate_order(-1);
EXCEPTION
    WHEN OTHERS THEN NULL; -- only this test ignores the error
END;
/

SELECT 'A09|pack size after the failed call|' || i.pack_size FROM items i WHERE i.item_id = 1;

ROLLBACK;

-- STEP 7: The key of the next order
SELECT 'A10|new order id|' || :v_order_id FROM DUAL;

/*
LOGIC EXPLANATION:
1. Tasks are compared by order, line and bin. Their own ids come from a sequence and may differ.
2. A09 is expected to differ, because an error in SQL Server ends the transaction of the caller.
3. A10 may differ. A sequence never rolls back, so it depends on how often tests ran before.
*/
