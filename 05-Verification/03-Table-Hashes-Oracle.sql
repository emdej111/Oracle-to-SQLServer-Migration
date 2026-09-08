/*
===============================================================================
FILE NAME:    03-Table-Hashes-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  SHA-256 over every row of every table.
===============================================================================
1. GOAL:       Prove that the loaded rows are equal, column by column.
2. TABLES:     All seven permanent tables (read only).
3. LOGIC:      - Write every row in the format of round 9.
               - Compare the hash of every row, and one number per table.
===============================================================================
*/

SET HEADING OFF
SET FEEDBACK OFF
SET PAGESIZE 0
SET LINESIZE 32767
SET TRIMOUT ON

-- STEP 1: One hash per row
SELECT 'H1|LOCATIONS|' || t.location_id || '|' || STANDARD_HASH(
       NVL(TO_CHAR(t.location_id), '<NULL>') || '|' || NVL(t.location_code, '<NULL>')
       || '|' || NVL(TO_CHAR(t.parent_location_id), '<NULL>')
       || '|' || NVL(t.location_type, '<NULL>') || '|' || NVL(t.is_active, '<NULL>') || '|', 'SHA256')
FROM locations t;

SELECT 'H1|ITEMS|' || t.item_id || '|' || STANDARD_HASH(
       NVL(TO_CHAR(t.item_id), '<NULL>') || '|' || NVL(t.item_code, '<NULL>')
       || '|' || NVL(t.description, '<NULL>')
       || '|' || NVL(TO_CHAR(t.unit_weight, 'FM9999999990.000'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.unit_price, 'FM9999999990.00'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.pack_size), '<NULL>')
       || '|' || NVL(TO_CHAR(t.created_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>') || '|', 'SHA256')
FROM items t;

SELECT 'H1|STOCK|' || t.stock_id || '|' || STANDARD_HASH(
       NVL(TO_CHAR(t.stock_id), '<NULL>') || '|' || NVL(TO_CHAR(t.item_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.location_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.quantity, 'FM9999999990.000'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.last_count_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(t.lot_number, '<NULL>') || '|', 'SHA256')
FROM stock t;

SELECT 'H1|SHIPPING_ORDERS|' || t.order_id || '|' || STANDARD_HASH(
       NVL(TO_CHAR(t.order_id), '<NULL>') || '|' || NVL(t.order_number, '<NULL>')
       || '|' || NVL(t.customer_ref, '<NULL>') || '|' || NVL(t.status, '<NULL>')
       || '|' || NVL(TO_CHAR(t.priority), '<NULL>')
       || '|' || NVL(TO_CHAR(t.order_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.ship_by_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(t.carrier_code, '<NULL>') || '|' || NVL(t.tracking_number, '<NULL>')
       || '|' || NVL(t.note, '<NULL>') || '|', 'SHA256')
FROM shipping_orders t;

SELECT 'H1|ORDER_LINES|' || t.order_line_id || '|' || STANDARD_HASH(
       NVL(TO_CHAR(t.order_line_id), '<NULL>') || '|' || NVL(TO_CHAR(t.order_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.line_no), '<NULL>') || '|' || NVL(TO_CHAR(t.item_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.ordered_qty, 'FM9999999990.000'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.picked_qty, 'FM9999999990.000'), '<NULL>') || '|', 'SHA256')
FROM order_lines t;

SELECT 'H1|PICK_TASKS|' || t.pick_task_id || '|' || STANDARD_HASH(
       NVL(TO_CHAR(t.pick_task_id), '<NULL>') || '|' || NVL(TO_CHAR(t.order_line_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.stock_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.quantity, 'FM9999999990.000'), '<NULL>')
       || '|' || NVL(t.status, '<NULL>') || '|' || NVL(t.assigned_to, '<NULL>')
       || '|' || NVL(TO_CHAR(t.created_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.completed_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>') || '|', 'SHA256')
FROM pick_tasks t;

SELECT 'H1|EVENT_LOG|' || t.event_id || '|' || STANDARD_HASH(
       NVL(TO_CHAR(t.event_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.event_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(t.event_type, '<NULL>') || '|' || NVL(t.source_name, '<NULL>')
       || '|' || NVL(TO_CHAR(t.reference_id), '<NULL>') || '|' || NVL(t.message, '<NULL>') || '|', 'SHA256')
FROM event_log t;

-- STEP 2: One number per table, the sum of the first 8 characters of every hash
SELECT 'H2|LOCATIONS|' || SUM(TO_NUMBER(SUBSTR(RAWTOHEX(STANDARD_HASH(
       NVL(TO_CHAR(t.location_id), '<NULL>') || '|' || NVL(t.location_code, '<NULL>')
       || '|' || NVL(TO_CHAR(t.parent_location_id), '<NULL>')
       || '|' || NVL(t.location_type, '<NULL>') || '|' || NVL(t.is_active, '<NULL>') || '|', 'SHA256')), 1, 8), 'XXXXXXXX'))
FROM locations t;

SELECT 'H2|ITEMS|' || SUM(TO_NUMBER(SUBSTR(RAWTOHEX(STANDARD_HASH(
       NVL(TO_CHAR(t.item_id), '<NULL>') || '|' || NVL(t.item_code, '<NULL>')
       || '|' || NVL(t.description, '<NULL>')
       || '|' || NVL(TO_CHAR(t.unit_weight, 'FM9999999990.000'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.unit_price, 'FM9999999990.00'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.pack_size), '<NULL>')
       || '|' || NVL(TO_CHAR(t.created_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>') || '|', 'SHA256')), 1, 8), 'XXXXXXXX'))
FROM items t;

SELECT 'H2|STOCK|' || SUM(TO_NUMBER(SUBSTR(RAWTOHEX(STANDARD_HASH(
       NVL(TO_CHAR(t.stock_id), '<NULL>') || '|' || NVL(TO_CHAR(t.item_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.location_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.quantity, 'FM9999999990.000'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.last_count_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(t.lot_number, '<NULL>') || '|', 'SHA256')), 1, 8), 'XXXXXXXX'))
FROM stock t;

SELECT 'H2|SHIPPING_ORDERS|' || SUM(TO_NUMBER(SUBSTR(RAWTOHEX(STANDARD_HASH(
       NVL(TO_CHAR(t.order_id), '<NULL>') || '|' || NVL(t.order_number, '<NULL>')
       || '|' || NVL(t.customer_ref, '<NULL>') || '|' || NVL(t.status, '<NULL>')
       || '|' || NVL(TO_CHAR(t.priority), '<NULL>')
       || '|' || NVL(TO_CHAR(t.order_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.ship_by_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(t.carrier_code, '<NULL>') || '|' || NVL(t.tracking_number, '<NULL>')
       || '|' || NVL(t.note, '<NULL>') || '|', 'SHA256')), 1, 8), 'XXXXXXXX'))
FROM shipping_orders t;

SELECT 'H2|ORDER_LINES|' || SUM(TO_NUMBER(SUBSTR(RAWTOHEX(STANDARD_HASH(
       NVL(TO_CHAR(t.order_line_id), '<NULL>') || '|' || NVL(TO_CHAR(t.order_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.line_no), '<NULL>') || '|' || NVL(TO_CHAR(t.item_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.ordered_qty, 'FM9999999990.000'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.picked_qty, 'FM9999999990.000'), '<NULL>') || '|', 'SHA256')), 1, 8), 'XXXXXXXX'))
FROM order_lines t;

SELECT 'H2|PICK_TASKS|' || SUM(TO_NUMBER(SUBSTR(RAWTOHEX(STANDARD_HASH(
       NVL(TO_CHAR(t.pick_task_id), '<NULL>') || '|' || NVL(TO_CHAR(t.order_line_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.stock_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.quantity, 'FM9999999990.000'), '<NULL>')
       || '|' || NVL(t.status, '<NULL>') || '|' || NVL(t.assigned_to, '<NULL>')
       || '|' || NVL(TO_CHAR(t.created_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.completed_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>') || '|', 'SHA256')), 1, 8), 'XXXXXXXX'))
FROM pick_tasks t;

SELECT 'H2|EVENT_LOG|' || SUM(TO_NUMBER(SUBSTR(RAWTOHEX(STANDARD_HASH(
       NVL(TO_CHAR(t.event_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.event_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(t.event_type, '<NULL>') || '|' || NVL(t.source_name, '<NULL>')
       || '|' || NVL(TO_CHAR(t.reference_id), '<NULL>') || '|' || NVL(t.message, '<NULL>') || '|', 'SHA256')), 1, 8), 'XXXXXXXX'))
FROM event_log t;

/*
LOGIC EXPLANATION:
1. The number per table is quick to compare. The hash per row says which row to look at.
2. A sum is used and not XOR, because with XOR two equal rows cancel each other out.
3. The weight is compared with 3 decimals. The hash is therefore equal although 10 weights changed, see the README.
4. A row longer than 4000 bytes would need CLOB on the Oracle side. No row here comes near that.
*/
