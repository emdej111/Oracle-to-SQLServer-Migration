/*
===============================================================================
FILE NAME:    05-Package-Body.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
DESCRIPTION:  Body of the package PKG_WAREHOUSE.
===============================================================================
1. GOAL:       Implement the order, picking and stock logic.
2. TABLES:     All tables of the schema.
3. LOGIC:      - Functions read, procedures write.
               - Allocation uses cursor loops and the global temporary table.
               - The caller decides about COMMIT, only the log commits by itself.
===============================================================================
*/

-- STEP 1: The implementation
CREATE OR REPLACE PACKAGE BODY pkg_warehouse AS

    -- Package state: lives as long as the session and is private to it
    g_last_order_id  NUMBER;

    e_wrong_status   EXCEPTION;

    ---------------------------------------------------------------------------
    -- An autonomous transaction commits only its own insert. The log entry
    -- stays even if the caller rolls back.
    PROCEDURE log_event(p_type IN VARCHAR2, p_source IN VARCHAR2,
                        p_reference_id IN NUMBER, p_message IN VARCHAR2) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
    BEGIN
        INSERT INTO event_log (event_type, source_name, reference_id, message)
        VALUES (p_type, p_source, p_reference_id, SUBSTR(p_message, 1, 4000));
        COMMIT;
    END log_event;

    ---------------------------------------------------------------------------
    FUNCTION get_available_qty(p_item_id IN NUMBER) RETURN NUMBER IS
        v_stock     NUMBER;
        v_reserved  NUMBER;
    BEGIN
        SELECT NVL(SUM(s.quantity), 0) INTO v_stock
        FROM stock s
        WHERE s.item_id = p_item_id;

        SELECT NVL(SUM(t.quantity), 0) INTO v_reserved
        FROM pick_tasks t, stock s
        WHERE t.stock_id = s.stock_id
          AND s.item_id = p_item_id
          AND t.status = 'OPEN';

        RETURN v_stock - v_reserved;
    END get_available_qty;

    ---------------------------------------------------------------------------
    FUNCTION get_order_status(p_order_number IN VARCHAR2) RETURN VARCHAR2 IS
        v_status  shipping_orders.status%TYPE;
    BEGIN
        SELECT o.status INTO v_status
        FROM shipping_orders o
        WHERE o.order_number = p_order_number;

        RETURN v_status;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'UNKNOWN';
    END get_order_status;

    ---------------------------------------------------------------------------
    FUNCTION get_last_order_id RETURN NUMBER IS
    BEGIN
        RETURN g_last_order_id;
    END get_last_order_id;

    ---------------------------------------------------------------------------
    -- ROWNUM is assigned before ORDER BY, so the sorting needs its own subquery
    FUNCTION get_next_task(p_user IN VARCHAR2) RETURN NUMBER IS
        v_pick_task_id  NUMBER;
    BEGIN
        SELECT q.pick_task_id INTO v_pick_task_id
        FROM (SELECT t.pick_task_id
              FROM pick_tasks t, order_lines l, shipping_orders o
              WHERE t.order_line_id = l.order_line_id
                AND l.order_id = o.order_id
                AND t.status = 'OPEN'
                AND NVL(t.assigned_to, p_user) = p_user
              ORDER BY o.priority, t.created_date, t.pick_task_id) q
        WHERE ROWNUM = 1;

        RETURN v_pick_task_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END get_next_task;

    ---------------------------------------------------------------------------
    PROCEDURE create_order(p_order_number IN VARCHAR2, p_customer_ref IN VARCHAR2,
                           p_carrier_code IN VARCHAR2, p_note IN VARCHAR2,
                           p_order_id OUT NUMBER) IS
    BEGIN
        -- The key is read first, because the caller needs it for the lines
        SELECT seq_shipping_orders.NEXTVAL INTO p_order_id FROM DUAL;

        INSERT INTO shipping_orders (order_id, order_number, customer_ref, status,
                                     order_date, ship_by_date, carrier_code, note)
        VALUES (p_order_id, p_order_number, p_customer_ref, c_status_new,
                SYSDATE, TRUNC(SYSDATE) + 2 + 16/24, p_carrier_code, p_note);

        g_last_order_id := p_order_id;
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            RAISE_APPLICATION_ERROR(-20003, 'Order number already exists: ' || p_order_number);
    END create_order;

    ---------------------------------------------------------------------------
    PROCEDURE add_order_line(p_order_id IN NUMBER, p_item_code IN VARCHAR2,
                             p_quantity IN NUMBER) IS
        v_item_id  NUMBER;
        v_line_no  NUMBER;
    BEGIN
        SELECT i.item_id INTO v_item_id
        FROM items i
        WHERE i.item_code = p_item_code;

        SELECT NVL(MAX(l.line_no), 0) + 1 INTO v_line_no
        FROM order_lines l
        WHERE l.order_id = p_order_id;

        INSERT INTO order_lines (order_id, line_no, item_id, ordered_qty)
        VALUES (p_order_id, v_line_no, v_item_id, p_quantity);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20004, 'Item not found: ' || p_item_code);
    END add_order_line;

    ---------------------------------------------------------------------------
    -- Reserves stock for one order, line by line and bin by bin. The bin that
    -- was counted longest ago comes first. A bin never counted comes last,
    -- because Oracle sorts NULL after all other values.
    PROCEDURE allocate_order(p_order_id IN NUMBER) IS
        CURSOR c_lines IS
            SELECT l.order_line_id, l.item_id, l.ordered_qty
            FROM order_lines l
            WHERE l.order_id = p_order_id
            ORDER BY l.line_no;

        CURSOR c_candidates(cp_item_id NUMBER) IS
            SELECT c.stock_id, c.free_qty
            FROM gtt_pick_candidates c
            WHERE c.item_id = cp_item_id
              AND c.free_qty > 0
            ORDER BY c.last_count_date, c.stock_id;

        v_status      shipping_orders.status%TYPE;
        v_remaining   NUMBER;
        v_take        NUMBER;
        v_line_count  NUMBER := 0;
        v_short       NUMBER := 0;
    BEGIN
        SELECT o.status INTO v_status
        FROM shipping_orders o
        WHERE o.order_id = p_order_id
        FOR UPDATE;

        IF v_status <> c_status_new THEN
            RAISE e_wrong_status;
        END IF;

        DELETE FROM gtt_pick_candidates;

        INSERT INTO gtt_pick_candidates (stock_id, item_id, last_count_date, free_qty)
        SELECT s.stock_id, s.item_id, s.last_count_date,
               s.quantity - NVL((SELECT SUM(t.quantity)
                                 FROM pick_tasks t
                                 WHERE t.stock_id = s.stock_id
                                   AND t.status = 'OPEN'), 0)
        FROM stock s
        WHERE s.item_id IN (SELECT l.item_id
                            FROM order_lines l
                            WHERE l.order_id = p_order_id);

        FOR r_line IN c_lines LOOP
            v_line_count := v_line_count + 1;
            v_remaining := r_line.ordered_qty;

            FOR r_candidate IN c_candidates(r_line.item_id) LOOP
                EXIT WHEN v_remaining <= 0;

                v_take := LEAST(v_remaining, r_candidate.free_qty);

                INSERT INTO pick_tasks (order_line_id, stock_id, quantity)
                VALUES (r_line.order_line_id, r_candidate.stock_id, v_take);

                -- The next line of this order may need the same item
                UPDATE gtt_pick_candidates c
                SET c.free_qty = c.free_qty - v_take
                WHERE c.stock_id = r_candidate.stock_id;

                v_remaining := v_remaining - v_take;
            END LOOP;

            IF v_remaining > 0 THEN
                v_short := v_short + 1;
            END IF;
        END LOOP;

        UPDATE shipping_orders o
        SET o.status = CASE WHEN v_short > 0 OR v_line_count = 0
                            THEN c_status_partial
                            ELSE c_status_allocated END
        WHERE o.order_id = p_order_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20001, 'Order not found: ' || p_order_id);
        WHEN e_wrong_status THEN
            RAISE_APPLICATION_ERROR(-20002, 'Order ' || p_order_id || ' has status ' || v_status);
        WHEN OTHERS THEN
            log_event('ERROR', 'ALLOCATE_ORDER', p_order_id, SQLERRM);
            RAISE;
    END allocate_order;

    ---------------------------------------------------------------------------
    -- Orders are allocated one after another, because every order takes stock
    -- that the next one can no longer use. One failed order must not stop the rest.
    PROCEDURE allocate_open_orders(p_max_orders IN NUMBER) IS
    BEGIN
        FOR r_order IN (SELECT q.order_id
                        FROM (SELECT o.order_id
                              FROM shipping_orders o
                              WHERE o.status = 'NEW'
                              ORDER BY o.priority, o.order_date, o.order_id) q
                        WHERE ROWNUM <= p_max_orders) LOOP
            BEGIN
                allocate_order(r_order.order_id);
            EXCEPTION
                WHEN OTHERS THEN
                    log_event('ERROR', 'ALLOCATE_OPEN_ORDERS', r_order.order_id, SQLERRM);
            END;
        END LOOP;
    END allocate_open_orders;

    ---------------------------------------------------------------------------
    PROCEDURE confirm_pick(p_pick_task_id IN NUMBER, p_user IN VARCHAR2) IS
        v_task  pick_tasks%ROWTYPE;
    BEGIN
        SELECT t.* INTO v_task
        FROM pick_tasks t
        WHERE t.pick_task_id = p_pick_task_id
        FOR UPDATE;

        IF v_task.status <> 'OPEN' THEN
            RAISE e_wrong_status;
        END IF;

        UPDATE stock s
        SET s.quantity = s.quantity - v_task.quantity
        WHERE s.stock_id = v_task.stock_id;

        UPDATE order_lines l
        SET l.picked_qty = NVL(l.picked_qty, 0) + v_task.quantity
        WHERE l.order_line_id = v_task.order_line_id;

        UPDATE pick_tasks t
        SET t.status = 'DONE',
            t.assigned_to = p_user,
            t.completed_date = SYSDATE
        WHERE t.pick_task_id = p_pick_task_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20005, 'Pick task not found: ' || p_pick_task_id);
        WHEN e_wrong_status THEN
            RAISE_APPLICATION_ERROR(-20006, 'Pick task is not open: ' || p_pick_task_id);
        WHEN OTHERS THEN
            log_event('ERROR', 'CONFIRM_PICK', p_pick_task_id, SQLERRM);
            RAISE;
    END confirm_pick;

    ---------------------------------------------------------------------------
    PROCEDURE upsert_stock(p_item_id IN NUMBER, p_location_id IN NUMBER,
                           p_lot_number IN VARCHAR2, p_quantity IN NUMBER) IS
    BEGIN
        MERGE INTO stock s
        USING (SELECT p_item_id AS item_id,
                      p_location_id AS location_id,
                      p_lot_number AS lot_number,
                      p_quantity AS quantity
               FROM DUAL) n
        ON (s.item_id = n.item_id
            AND s.location_id = n.location_id
            AND NVL(s.lot_number, '-') = NVL(n.lot_number, '-'))
        WHEN MATCHED THEN
            UPDATE SET s.quantity = s.quantity + n.quantity
        WHEN NOT MATCHED THEN
            INSERT (item_id, location_id, lot_number, quantity)
            VALUES (n.item_id, n.location_id, n.lot_number, n.quantity);
    END upsert_stock;

    ---------------------------------------------------------------------------
    -- A loop that updates one row at a time, although one UPDATE would do
    PROCEDURE close_completed_orders(p_closed_count OUT NUMBER) IS
        CURSOR c_orders IS
            SELECT o.order_id
            FROM shipping_orders o
            WHERE o.status = 'ALLOCATED';

        v_open_lines  NUMBER;
    BEGIN
        p_closed_count := 0;

        FOR r_order IN c_orders LOOP
            SELECT COUNT(*) INTO v_open_lines
            FROM order_lines l
            WHERE l.order_id = r_order.order_id
              AND NVL(l.picked_qty, 0) < l.ordered_qty;

            IF v_open_lines = 0 THEN
                UPDATE shipping_orders o
                SET o.status = c_status_shipped
                WHERE o.order_id = r_order.order_id;

                p_closed_count := p_closed_count + 1;
            END IF;
        END LOOP;
    END close_completed_orders;

END pkg_warehouse;
/

SHOW ERRORS

/*
LOGIC EXPLANATION:
1. No procedure commits its own work. In Oracle a transaction starts by itself
   and stays open until the caller ends it.
2. LOG_EVENT is the exception. PRAGMA AUTONOMOUS_TRANSACTION has no direct
   counterpart in T-SQL.
3. WHEN OTHERS also catches errors that nobody planned for. ALLOCATE_ORDER logs
   and raises them again, ALLOCATE_OPEN_ORDERS logs them and goes on.
4. The sort by LAST_COUNT_DATE and by PRIORITY depends on where NULL is sorted.
   The code does not say so anywhere, and SQL Server sorts NULL the other way.
5. G_LAST_ORDER_ID is a session variable. With a connection pool it can belong
   to the previous user of the connection.
*/
