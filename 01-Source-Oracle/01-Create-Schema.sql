/*
===============================================================================
FILE NAME:    01-Create-Schema.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
DESCRIPTION:  Tables, sequences and indexes of the legacy Oracle schema.
===============================================================================
1. GOAL:       Create the source schema that the migration starts from.
2. TABLES:     LOCATIONS, ITEMS, STOCK, SHIPPING_ORDERS, ORDER_LINES, PICK_TASKS,
               EVENT_LOG, GTT_PICK_CANDIDATES.
3. LOGIC:      - Drop the objects of an earlier run, so the file can be repeated.
               - Create the tables with typical legacy data types.
               - Create one sequence per table for the primary keys.
===============================================================================
*/

-- STEP 1: Drop the objects of an earlier run
-- Old Oracle versions have no DROP TABLE IF EXISTS, so the error is caught.
-- Only "does not exist" is ignored, any other error must stay visible.
DECLARE
    PROCEDURE drop_object(p_statement IN VARCHAR2) IS
    BEGIN
        EXECUTE IMMEDIATE p_statement;
    EXCEPTION
        WHEN OTHERS THEN
            -- ORA-00942 table, ORA-02289 sequence, ORA-04043 package
            IF SQLCODE NOT IN (-942, -2289, -4043) THEN
                RAISE;
            END IF;
    END drop_object;
BEGIN
    drop_object('DROP PACKAGE pkg_warehouse');
    drop_object('DROP VIEW vw_order_overview');
    drop_object('DROP VIEW vw_stock_by_location');
    drop_object('DROP VIEW vw_location_tree');
    drop_object('DROP VIEW vw_late_orders');
    drop_object('DROP TABLE gtt_pick_candidates');
    drop_object('DROP TABLE event_log PURGE');
    drop_object('DROP TABLE pick_tasks PURGE');
    drop_object('DROP TABLE order_lines PURGE');
    drop_object('DROP TABLE shipping_orders PURGE');
    drop_object('DROP TABLE stock PURGE');
    drop_object('DROP TABLE items PURGE');
    drop_object('DROP TABLE locations PURGE');
    drop_object('DROP SEQUENCE seq_locations');
    drop_object('DROP SEQUENCE seq_items');
    drop_object('DROP SEQUENCE seq_stock');
    drop_object('DROP SEQUENCE seq_shipping_orders');
    drop_object('DROP SEQUENCE seq_order_lines');
    drop_object('DROP SEQUENCE seq_pick_tasks');
    drop_object('DROP SEQUENCE seq_event_log');
END;
/

-- STEP 2: Locations, a tree of warehouse, zone, aisle and bin
CREATE TABLE locations (
    location_id         NUMBER          NOT NULL,
    location_code       VARCHAR2(20)    NOT NULL,
    parent_location_id  NUMBER,
    location_type       VARCHAR2(10)    NOT NULL,
    is_active           CHAR(1)         DEFAULT 'Y' NOT NULL,
    CONSTRAINT pk_locations PRIMARY KEY (location_id),
    CONSTRAINT uq_locations_code UNIQUE (location_code),
    CONSTRAINT fk_locations_parent FOREIGN KEY (parent_location_id)
        REFERENCES locations (location_id),
    CONSTRAINT ck_locations_type
        CHECK (location_type IN ('WAREHOUSE', 'ZONE', 'AISLE', 'BIN')),
    CONSTRAINT ck_locations_active CHECK (is_active IN ('Y', 'N'))
);

-- STEP 3: Items
-- NUMBER without precision accepts any number of decimals. The schema does not
-- say what is allowed, so the migration has to find out from the data.
CREATE TABLE items (
    item_id       NUMBER          NOT NULL,
    item_code     VARCHAR2(20)    NOT NULL,
    description   VARCHAR2(200),
    unit_weight   NUMBER,
    unit_price    NUMBER,
    pack_size     NUMBER          DEFAULT 1 NOT NULL,
    created_date  DATE            DEFAULT SYSDATE NOT NULL,
    CONSTRAINT pk_items PRIMARY KEY (item_id),
    CONSTRAINT uq_items_code UNIQUE (item_code)
);

-- STEP 4: Stock, one row per item, location and lot
CREATE TABLE stock (
    stock_id         NUMBER          NOT NULL,
    item_id          NUMBER          NOT NULL,
    location_id      NUMBER          NOT NULL,
    lot_number       VARCHAR2(30),
    quantity         NUMBER          DEFAULT 0 NOT NULL,
    last_count_date  DATE,
    CONSTRAINT pk_stock PRIMARY KEY (stock_id),
    CONSTRAINT uq_stock_item_location_lot UNIQUE (item_id, location_id, lot_number),
    CONSTRAINT fk_stock_item FOREIGN KEY (item_id) REFERENCES items (item_id),
    CONSTRAINT fk_stock_location FOREIGN KEY (location_id)
        REFERENCES locations (location_id),
    CONSTRAINT ck_stock_quantity CHECK (quantity >= 0)
);

-- STEP 5: Orders for shipping
-- tracking_number is unique but optional. Oracle allows many NULL values in a
-- unique constraint, SQL Server allows only one.
CREATE TABLE shipping_orders (
    order_id         NUMBER          NOT NULL,
    order_number     VARCHAR2(20)    NOT NULL,
    customer_ref     VARCHAR2(30)    NOT NULL,
    status           VARCHAR2(10)    DEFAULT 'NEW' NOT NULL,
    priority         NUMBER,
    order_date       DATE            DEFAULT SYSDATE NOT NULL,
    ship_by_date     DATE,
    carrier_code     VARCHAR2(10),
    tracking_number  VARCHAR2(30),
    note             VARCHAR2(400),
    CONSTRAINT pk_shipping_orders PRIMARY KEY (order_id),
    CONSTRAINT uq_shipping_orders_number UNIQUE (order_number),
    CONSTRAINT uq_shipping_orders_tracking UNIQUE (tracking_number),
    CONSTRAINT ck_shipping_orders_status
        CHECK (status IN ('NEW', 'ALLOCATED', 'PARTIAL', 'SHIPPED', 'CANCELLED'))
);

CREATE TABLE order_lines (
    order_line_id  NUMBER    NOT NULL,
    order_id       NUMBER    NOT NULL,
    line_no        NUMBER    NOT NULL,
    item_id        NUMBER    NOT NULL,
    ordered_qty    NUMBER    NOT NULL,
    picked_qty     NUMBER,
    CONSTRAINT pk_order_lines PRIMARY KEY (order_line_id),
    CONSTRAINT uq_order_lines_line UNIQUE (order_id, line_no),
    CONSTRAINT fk_order_lines_order FOREIGN KEY (order_id)
        REFERENCES shipping_orders (order_id),
    CONSTRAINT fk_order_lines_item FOREIGN KEY (item_id) REFERENCES items (item_id),
    CONSTRAINT ck_order_lines_qty CHECK (ordered_qty > 0)
);

-- STEP 6: Picking tasks
CREATE TABLE pick_tasks (
    pick_task_id    NUMBER          NOT NULL,
    order_line_id   NUMBER          NOT NULL,
    stock_id        NUMBER          NOT NULL,
    quantity        NUMBER          NOT NULL,
    status          VARCHAR2(10)    DEFAULT 'OPEN' NOT NULL,
    assigned_to     VARCHAR2(30),
    created_date    DATE            DEFAULT SYSDATE NOT NULL,
    completed_date  DATE,
    CONSTRAINT pk_pick_tasks PRIMARY KEY (pick_task_id),
    CONSTRAINT fk_pick_tasks_line FOREIGN KEY (order_line_id)
        REFERENCES order_lines (order_line_id),
    CONSTRAINT fk_pick_tasks_stock FOREIGN KEY (stock_id) REFERENCES stock (stock_id),
    CONSTRAINT ck_pick_tasks_status CHECK (status IN ('OPEN', 'DONE'))
);

-- STEP 7: Event log
CREATE TABLE event_log (
    event_id      NUMBER            NOT NULL,
    event_date    DATE              DEFAULT SYSDATE NOT NULL,
    event_type    VARCHAR2(20)      NOT NULL,
    source_name   VARCHAR2(30),
    reference_id  NUMBER,
    message       VARCHAR2(4000),
    CONSTRAINT pk_event_log PRIMARY KEY (event_id)
);

-- STEP 8: Global temporary table
-- The definition is permanent and shared, only the rows are private to a
-- session. In SQL Server the table itself is temporary, not only the rows.
CREATE GLOBAL TEMPORARY TABLE gtt_pick_candidates (
    stock_id         NUMBER,
    item_id          NUMBER,
    last_count_date  DATE,
    free_qty         NUMBER
) ON COMMIT DELETE ROWS;

-- STEP 9: Indexes on the foreign keys that the package searches by
CREATE INDEX ix_order_lines_item ON order_lines (item_id);
CREATE INDEX ix_pick_tasks_line ON pick_tasks (order_line_id);
CREATE INDEX ix_pick_tasks_stock ON pick_tasks (stock_id, status);
CREATE INDEX ix_shipping_orders_status ON shipping_orders (status, priority);

-- STEP 10: One sequence per table
CREATE SEQUENCE seq_locations START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_items START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_stock START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_shipping_orders START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_order_lines START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_pick_tasks START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_event_log START WITH 1 INCREMENT BY 1;

/*
LOGIC EXPLANATION:
1. NUMBER without precision is the most common legacy type. It hides whether a
   column holds an id, a quantity or a weight.
2. DATE in Oracle always holds hours, minutes and seconds.
3. A sequence is not connected to its table. Only the trigger in the next file
   connects them, and nothing in the table definition shows it.
4. This schema is an invented example, not a copy of any real system.
*/
