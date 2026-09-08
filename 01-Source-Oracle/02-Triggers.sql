/*
===============================================================================
FILE NAME:    02-Triggers.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
DESCRIPTION:  Primary key triggers and the status log trigger.
===============================================================================
1. GOAL:       Fill the primary keys and log every change of the order status.
2. TABLES:     All seven permanent tables.
3. LOGIC:      - One BEFORE INSERT trigger per table reads its sequence.
               - One AFTER UPDATE trigger writes status changes to EVENT_LOG.
               - Check that everything compiled.
===============================================================================
*/

-- STEP 1: Primary key triggers, one per table
-- The key is filled only when it is missing, so a caller may also send its own.
CREATE OR REPLACE TRIGGER trg_locations_bi
BEFORE INSERT ON locations
FOR EACH ROW
BEGIN
    IF :NEW.location_id IS NULL THEN
        SELECT seq_locations.NEXTVAL INTO :NEW.location_id FROM DUAL;
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_items_bi
BEFORE INSERT ON items
FOR EACH ROW
BEGIN
    IF :NEW.item_id IS NULL THEN
        SELECT seq_items.NEXTVAL INTO :NEW.item_id FROM DUAL;
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_stock_bi
BEFORE INSERT ON stock
FOR EACH ROW
BEGIN
    IF :NEW.stock_id IS NULL THEN
        SELECT seq_stock.NEXTVAL INTO :NEW.stock_id FROM DUAL;
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_shipping_orders_bi
BEFORE INSERT ON shipping_orders
FOR EACH ROW
BEGIN
    IF :NEW.order_id IS NULL THEN
        SELECT seq_shipping_orders.NEXTVAL INTO :NEW.order_id FROM DUAL;
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_order_lines_bi
BEFORE INSERT ON order_lines
FOR EACH ROW
BEGIN
    IF :NEW.order_line_id IS NULL THEN
        SELECT seq_order_lines.NEXTVAL INTO :NEW.order_line_id FROM DUAL;
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_pick_tasks_bi
BEFORE INSERT ON pick_tasks
FOR EACH ROW
BEGIN
    IF :NEW.pick_task_id IS NULL THEN
        SELECT seq_pick_tasks.NEXTVAL INTO :NEW.pick_task_id FROM DUAL;
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_event_log_bi
BEFORE INSERT ON event_log
FOR EACH ROW
BEGIN
    IF :NEW.event_id IS NULL THEN
        SELECT seq_event_log.NEXTVAL INTO :NEW.event_id FROM DUAL;
    END IF;
END;
/

-- STEP 2: Log every change of the order status
-- FOR EACH ROW runs once per row. A SQL Server trigger runs once per statement,
-- so a word for word translation would log only one row of a larger update.
CREATE OR REPLACE TRIGGER trg_shipping_orders_status
AFTER UPDATE OF status ON shipping_orders
FOR EACH ROW
WHEN (OLD.status <> NEW.status)
BEGIN
    INSERT INTO event_log (event_type, source_name, reference_id, message)
    VALUES ('STATUS', 'TRG_ORDERS_STATUS', :NEW.order_id,
            :OLD.status || ' -> ' || :NEW.status);
END;
/

-- STEP 3: Compilation errors do not stop SQL*Plus, so they are checked here
SELECT e.name AS ObjectName, e.line AS ErrorLine, e.text AS ErrorText
FROM user_errors e
WHERE e.type = 'TRIGGER';

/*
LOGIC EXPLANATION:
1. Seven triggers do nothing except fill a primary key. They exist because
   Oracle had no identity columns before version 12c.
2. The status trigger holds real behaviour and has to be translated, not only
   replaced.
3. An invalid trigger is created anyway, with a warning. STEP 3 must return no
   rows.
*/
