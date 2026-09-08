/*
===============================================================================
FILE NAME:    07-Smoke-Test.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
DESCRIPTION:  Calls every routine of the package once and checks the result.
===============================================================================
1. GOAL:       Prove that the source works before anything is translated.
2. TABLES:     All tables of the schema.
3. LOGIC:      - Call the routines inside one transaction.
               - Stop with an error on the first wrong result.
               - Roll back, and remove the log entries that survive the rollback.
===============================================================================
*/

SET SERVEROUTPUT ON

-- STEP 1: Every object must be valid
SELECT o.object_type AS ObjectType, COUNT(*) AS ObjectCount,
       SUM(DECODE(o.status, 'VALID', 0, 1)) AS InvalidCount
FROM user_objects o
GROUP BY o.object_type
ORDER BY o.object_type;

-- STEP 2: Call every routine
DECLARE
    v_order_id    NUMBER;
    v_task_id     NUMBER;
    v_count       NUMBER;
    v_before      NUMBER;
    v_after       NUMBER;
    v_first_event NUMBER;
    v_item_id     NUMBER;
    v_loc_id      NUMBER;
    v_note        VARCHAR2(400);

    PROCEDURE check_that(p_name IN VARCHAR2, p_ok IN BOOLEAN) IS
    BEGIN
        -- A NULL result counts as failed, otherwise it would pass unnoticed
        IF NVL(p_ok, FALSE) THEN
            DBMS_OUTPUT.PUT_LINE('OK      ' || p_name);
        ELSE
            RAISE_APPLICATION_ERROR(-20999, 'FAILED: ' || p_name);
        END IF;
    END check_that;
BEGIN
    SELECT MAX(e.event_id) INTO v_first_event FROM event_log e;
    SELECT i.item_id INTO v_item_id FROM items i WHERE i.item_code = 'ITM-0001';
    SELECT MIN(s.location_id) INTO v_loc_id FROM stock s WHERE s.item_id = v_item_id;

    pkg_warehouse.create_order('SO-TEST', 'CUST-001', 'EXP', '', v_order_id);
    SELECT o.note INTO v_note FROM shipping_orders o WHERE o.order_id = v_order_id;
    check_that('create_order, empty note is stored as NULL', v_note IS NULL);
    check_that('get_last_order_id', pkg_warehouse.get_last_order_id = v_order_id);
    check_that('get_order_status', pkg_warehouse.get_order_status('SO-TEST') = 'NEW');
    check_that('get_order_status, unknown order',
               pkg_warehouse.get_order_status('NOTHING') = 'UNKNOWN');

    -- Two lines with the same item, so the second must see what the first took
    v_before := pkg_warehouse.get_available_qty(v_item_id);
    pkg_warehouse.add_order_line(v_order_id, 'ITM-0001', v_before - 1);
    pkg_warehouse.add_order_line(v_order_id, 'ITM-0001', 5);
    pkg_warehouse.allocate_order(v_order_id);
    v_after := pkg_warehouse.get_available_qty(v_item_id);
    check_that('allocate_order, no stock left and none promised twice', v_after = 0);
    check_that('allocate_order, shortage gives PARTIAL',
               pkg_warehouse.get_order_status('SO-TEST') = 'PARTIAL');

    BEGIN
        pkg_warehouse.allocate_order(v_order_id);
        check_that('allocate_order refuses a second run', FALSE);
    EXCEPTION
        WHEN OTHERS THEN
            check_that('allocate_order refuses a second run', SQLCODE = -20002);
    END;

    BEGIN
        pkg_warehouse.allocate_order(-1);
        check_that('allocate_order, unknown order', FALSE);
    EXCEPTION
        WHEN OTHERS THEN
            check_that('allocate_order, unknown order', SQLCODE = -20001);
    END;

    v_task_id := pkg_warehouse.get_next_task('PICKER01');
    pkg_warehouse.confirm_pick(v_task_id, 'PICKER01');
    SELECT COUNT(*) INTO v_count FROM pick_tasks t
    WHERE t.pick_task_id = v_task_id AND t.status = 'DONE' AND t.completed_date IS NOT NULL;
    check_that('get_next_task and confirm_pick', v_count = 1);

    SELECT SUM(s.quantity) INTO v_before FROM stock s WHERE s.item_id = v_item_id;
    pkg_warehouse.upsert_stock(v_item_id, v_loc_id, 'LOT-NEW', 7);
    pkg_warehouse.upsert_stock(v_item_id, v_loc_id, 'LOT-NEW', 3);
    SELECT SUM(s.quantity) INTO v_after FROM stock s WHERE s.item_id = v_item_id;
    SELECT COUNT(*) INTO v_count FROM stock s
    WHERE s.item_id = v_item_id AND s.lot_number = 'LOT-NEW';
    check_that('upsert_stock inserts once, then updates', v_count = 1 AND v_after = v_before + 10);

    SELECT COUNT(*) INTO v_before FROM shipping_orders o WHERE o.status = 'NEW';
    pkg_warehouse.allocate_open_orders(10);
    SELECT COUNT(*) INTO v_after FROM shipping_orders o WHERE o.status = 'NEW';
    check_that('allocate_open_orders takes exactly 10', v_before - v_after = 10);

    FOR r IN (SELECT t.pick_task_id FROM pick_tasks t, order_lines l, shipping_orders o
              WHERE t.order_line_id = l.order_line_id AND l.order_id = o.order_id
                AND o.order_number = 'SO-000401' AND t.status = 'OPEN') LOOP
        pkg_warehouse.confirm_pick(r.pick_task_id, 'PICKER02');
    END LOOP;
    pkg_warehouse.close_completed_orders(v_count);
    check_that('close_completed_orders', v_count >= 1
               AND pkg_warehouse.get_order_status('SO-000401') = 'SHIPPED');

    pkg_warehouse.log_event('TEST', 'SMOKE_TEST', v_order_id, 'Survives the rollback');
    ROLLBACK;

    SELECT COUNT(*) INTO v_count FROM event_log e
    WHERE e.source_name = 'SMOKE_TEST' AND e.event_id > v_first_event;
    check_that('log_event survives the rollback', v_count = 1);
    check_that('the order does not', pkg_warehouse.get_order_status('SO-TEST') = 'UNKNOWN');

    -- Only the entries of this test are removed
    DELETE FROM event_log e WHERE e.event_id > v_first_event;
    COMMIT;
END;
/

-- STEP 3: Every view must return rows
SELECT 'VW_ORDER_OVERVIEW' AS ViewName, COUNT(*) AS RowsReturned FROM vw_order_overview UNION ALL
SELECT 'VW_STOCK_BY_LOCATION', COUNT(*) FROM vw_stock_by_location UNION ALL
SELECT 'VW_LOCATION_TREE', COUNT(*) FROM vw_location_tree UNION ALL
SELECT 'VW_LATE_ORDERS', COUNT(*) FROM vw_late_orders;

/*
LOGIC EXPLANATION:
1. The test leaves the tables as it found them, but not the sequences. A
   sequence does not roll back, so the next key leaves a gap.
2. The rollback proves two things at once: the order disappears and the log
   entry stays, because LOG_EVENT has its own transaction.
*/
