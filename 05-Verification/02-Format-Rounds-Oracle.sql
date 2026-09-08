/*
===============================================================================
FILE NAME:    02-Format-Rounds-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  The way to equally formatted rows, round by round.
===============================================================================
1. GOAL:       Show how many rows differ only because they are written differently.
2. TABLES:     ITEMS, STOCK, SHIPPING_ORDERS (read only).
3. LOGIC:      - Every round repairs one cause of difference.
               - Rounds 1 to 5 compare readable text, rounds 6 to 9 compare hashes.
               - compare.py counts the rows that still differ after each round.
===============================================================================
*/

SET HEADING OFF
SET FEEDBACK OFF
SET PAGESIZE 0
SET LINESIZE 32767
SET TRIMOUT ON

-- STEP 1: Round 1. Literal translation: || becomes +, every value in its default format
SELECT 'R1|ITEMS|' || t.item_id || '|' ||
       t.item_id || '|' || t.item_code || '|' || t.description || '|' || t.unit_weight
       || '|' || t.unit_price || '|' || t.pack_size || '|' || t.created_date
FROM items t;

SELECT 'R1|STOCK|' || t.stock_id || '|' ||
       t.stock_id || '|' || t.item_id || '|' || t.location_id || '|' || t.quantity
       || '|' || t.last_count_date || '|' || t.lot_number
FROM stock t;

SELECT 'R1|SHIPPING_ORDERS|' || t.order_id || '|' ||
       t.order_id || '|' || t.order_number || '|' || t.customer_ref || '|' || t.status
       || '|' || t.priority || '|' || t.order_date || '|' || t.ship_by_date
       || '|' || t.carrier_code || '|' || t.tracking_number || '|' || t.note
FROM shipping_orders t;

-- STEP 2: Round 2. CONCAT instead of +
SELECT 'R2|ITEMS|' || t.item_id || '|' ||
       t.item_id || '|' || t.item_code || '|' || t.description || '|' || t.unit_weight
       || '|' || t.unit_price || '|' || t.pack_size || '|' || t.created_date
FROM items t;

SELECT 'R2|STOCK|' || t.stock_id || '|' ||
       t.stock_id || '|' || t.item_id || '|' || t.location_id || '|' || t.quantity
       || '|' || t.last_count_date || '|' || t.lot_number
FROM stock t;

SELECT 'R2|SHIPPING_ORDERS|' || t.order_id || '|' ||
       t.order_id || '|' || t.order_number || '|' || t.customer_ref || '|' || t.status
       || '|' || t.priority || '|' || t.order_date || '|' || t.ship_by_date
       || '|' || t.carrier_code || '|' || t.tracking_number || '|' || t.note
FROM shipping_orders t;

-- STEP 3: Round 3. One format for dates
SELECT 'R3|ITEMS|' || t.item_id || '|' ||
       t.item_id || '|' || t.item_code || '|' || t.description || '|' || t.unit_weight
       || '|' || t.unit_price || '|' || t.pack_size
       || '|' || TO_CHAR(t.created_date, 'YYYY-MM-DD HH24:MI:SS')
FROM items t;

SELECT 'R3|STOCK|' || t.stock_id || '|' ||
       t.stock_id || '|' || t.item_id || '|' || t.location_id || '|' || t.quantity
       || '|' || TO_CHAR(t.last_count_date, 'YYYY-MM-DD HH24:MI:SS') || '|' || t.lot_number
FROM stock t;

SELECT 'R3|SHIPPING_ORDERS|' || t.order_id || '|' ||
       t.order_id || '|' || t.order_number || '|' || t.customer_ref || '|' || t.status
       || '|' || t.priority || '|' || TO_CHAR(t.order_date, 'YYYY-MM-DD HH24:MI:SS')
       || '|' || TO_CHAR(t.ship_by_date, 'YYYY-MM-DD HH24:MI:SS') || '|' || t.carrier_code
       || '|' || t.tracking_number || '|' || t.note
FROM shipping_orders t;

-- STEP 4: Round 4. One format for numbers, 6 decimals everywhere
SELECT 'R4|ITEMS|' || t.item_id || '|' ||
       t.item_id || '|' || t.item_code || '|' || t.description
       || '|' || TO_CHAR(t.unit_weight, 'FM9999999990.000000')
       || '|' || TO_CHAR(t.unit_price, 'FM9999999990.000000') || '|' || t.pack_size
       || '|' || TO_CHAR(t.created_date, 'YYYY-MM-DD HH24:MI:SS')
FROM items t;

SELECT 'R4|STOCK|' || t.stock_id || '|' ||
       t.stock_id || '|' || t.item_id || '|' || t.location_id
       || '|' || TO_CHAR(t.quantity, 'FM9999999990.000000')
       || '|' || TO_CHAR(t.last_count_date, 'YYYY-MM-DD HH24:MI:SS') || '|' || t.lot_number
FROM stock t;

SELECT 'R4|SHIPPING_ORDERS|' || t.order_id || '|' ||
       t.order_id || '|' || t.order_number || '|' || t.customer_ref || '|' || t.status
       || '|' || t.priority || '|' || TO_CHAR(t.order_date, 'YYYY-MM-DD HH24:MI:SS')
       || '|' || TO_CHAR(t.ship_by_date, 'YYYY-MM-DD HH24:MI:SS') || '|' || t.carrier_code
       || '|' || t.tracking_number || '|' || t.note
FROM shipping_orders t;

-- STEP 5: Round 5. The decimals that were agreed on for each column
SELECT 'R5|ITEMS|' || t.item_id || '|' ||
       t.item_id || '|' || t.item_code || '|' || t.description
       || '|' || TO_CHAR(t.unit_weight, 'FM9999999990.000')
       || '|' || TO_CHAR(t.unit_price, 'FM9999999990.00') || '|' || t.pack_size
       || '|' || TO_CHAR(t.created_date, 'YYYY-MM-DD HH24:MI:SS')
FROM items t;

SELECT 'R5|STOCK|' || t.stock_id || '|' ||
       t.stock_id || '|' || t.item_id || '|' || t.location_id
       || '|' || TO_CHAR(t.quantity, 'FM9999999990.000')
       || '|' || TO_CHAR(t.last_count_date, 'YYYY-MM-DD HH24:MI:SS') || '|' || t.lot_number
FROM stock t;

SELECT 'R5|SHIPPING_ORDERS|' || t.order_id || '|' ||
       t.order_id || '|' || t.order_number || '|' || t.customer_ref || '|' || t.status
       || '|' || t.priority || '|' || TO_CHAR(t.order_date, 'YYYY-MM-DD HH24:MI:SS')
       || '|' || TO_CHAR(t.ship_by_date, 'YYYY-MM-DD HH24:MI:SS') || '|' || t.carrier_code
       || '|' || t.tracking_number || '|' || t.note
FROM shipping_orders t;

-- STEP 6: Round 6. NULL and the end of the row are marked, hash over NVARCHAR
SELECT 'R6|ITEMS|' || t.item_id || '|' || STANDARD_HASH(
       NVL(TO_CHAR(t.item_id), '<NULL>') || '|' || NVL(t.item_code, '<NULL>')
       || '|' || NVL(t.description, '<NULL>')
       || '|' || NVL(TO_CHAR(t.unit_weight, 'FM9999999990.000'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.unit_price, 'FM9999999990.00'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.pack_size), '<NULL>')
       || '|' || NVL(TO_CHAR(t.created_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>') || '|', 'SHA256')
FROM items t;

SELECT 'R6|STOCK|' || t.stock_id || '|' || STANDARD_HASH(
       NVL(TO_CHAR(t.stock_id), '<NULL>') || '|' || NVL(TO_CHAR(t.item_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.location_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.quantity, 'FM9999999990.000'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.last_count_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(t.lot_number, '<NULL>') || '|', 'SHA256')
FROM stock t;

SELECT 'R6|SHIPPING_ORDERS|' || t.order_id || '|' || STANDARD_HASH(
       NVL(TO_CHAR(t.order_id), '<NULL>') || '|' || NVL(t.order_number, '<NULL>')
       || '|' || NVL(t.customer_ref, '<NULL>') || '|' || NVL(t.status, '<NULL>')
       || '|' || NVL(TO_CHAR(t.priority), '<NULL>')
       || '|' || NVL(TO_CHAR(t.order_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.ship_by_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(t.carrier_code, '<NULL>') || '|' || NVL(t.tracking_number, '<NULL>')
       || '|' || NVL(t.note, '<NULL>') || '|', 'SHA256')
FROM shipping_orders t;

-- STEP 7: Round 7. Hash over VARCHAR in the code page of the database
SELECT 'R7|ITEMS|' || t.item_id || '|' || STANDARD_HASH(
       NVL(TO_CHAR(t.item_id), '<NULL>') || '|' || NVL(t.item_code, '<NULL>')
       || '|' || NVL(t.description, '<NULL>')
       || '|' || NVL(TO_CHAR(t.unit_weight, 'FM9999999990.000'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.unit_price, 'FM9999999990.00'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.pack_size), '<NULL>')
       || '|' || NVL(TO_CHAR(t.created_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>') || '|', 'SHA256')
FROM items t;

SELECT 'R7|STOCK|' || t.stock_id || '|' || STANDARD_HASH(
       NVL(TO_CHAR(t.stock_id), '<NULL>') || '|' || NVL(TO_CHAR(t.item_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.location_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.quantity, 'FM9999999990.000'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.last_count_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(t.lot_number, '<NULL>') || '|', 'SHA256')
FROM stock t;

SELECT 'R7|SHIPPING_ORDERS|' || t.order_id || '|' || STANDARD_HASH(
       NVL(TO_CHAR(t.order_id), '<NULL>') || '|' || NVL(t.order_number, '<NULL>')
       || '|' || NVL(t.customer_ref, '<NULL>') || '|' || NVL(t.status, '<NULL>')
       || '|' || NVL(TO_CHAR(t.priority), '<NULL>')
       || '|' || NVL(TO_CHAR(t.order_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.ship_by_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(t.carrier_code, '<NULL>') || '|' || NVL(t.tracking_number, '<NULL>')
       || '|' || NVL(t.note, '<NULL>') || '|', 'SHA256')
FROM shipping_orders t;

-- STEP 8: Round 8. Hash over VARCHAR in UTF-8, the encoding of the Oracle database
SELECT 'R8|ITEMS|' || t.item_id || '|' || STANDARD_HASH(
       NVL(TO_CHAR(t.item_id), '<NULL>') || '|' || NVL(t.item_code, '<NULL>')
       || '|' || NVL(t.description, '<NULL>')
       || '|' || NVL(TO_CHAR(t.unit_weight, 'FM9999999990.000'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.unit_price, 'FM9999999990.00'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.pack_size), '<NULL>')
       || '|' || NVL(TO_CHAR(t.created_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>') || '|', 'SHA256')
FROM items t;

SELECT 'R8|STOCK|' || t.stock_id || '|' || STANDARD_HASH(
       NVL(TO_CHAR(t.stock_id), '<NULL>') || '|' || NVL(TO_CHAR(t.item_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.location_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.quantity, 'FM9999999990.000'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.last_count_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(t.lot_number, '<NULL>') || '|', 'SHA256')
FROM stock t;

SELECT 'R8|SHIPPING_ORDERS|' || t.order_id || '|' || STANDARD_HASH(
       NVL(TO_CHAR(t.order_id), '<NULL>') || '|' || NVL(t.order_number, '<NULL>')
       || '|' || NVL(t.customer_ref, '<NULL>') || '|' || NVL(t.status, '<NULL>')
       || '|' || NVL(TO_CHAR(t.priority), '<NULL>')
       || '|' || NVL(TO_CHAR(t.order_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.ship_by_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(t.carrier_code, '<NULL>') || '|' || NVL(t.tracking_number, '<NULL>')
       || '|' || NVL(t.note, '<NULL>') || '|', 'SHA256')
FROM shipping_orders t;

-- STEP 9: Round 9. Dates as VARCHAR(19), because CHAR(19) fills the marker <NULL> with spaces
SELECT 'R9|ITEMS|' || t.item_id || '|' || STANDARD_HASH(
       NVL(TO_CHAR(t.item_id), '<NULL>') || '|' || NVL(t.item_code, '<NULL>')
       || '|' || NVL(t.description, '<NULL>')
       || '|' || NVL(TO_CHAR(t.unit_weight, 'FM9999999990.000'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.unit_price, 'FM9999999990.00'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.pack_size), '<NULL>')
       || '|' || NVL(TO_CHAR(t.created_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>') || '|', 'SHA256')
FROM items t;

SELECT 'R9|STOCK|' || t.stock_id || '|' || STANDARD_HASH(
       NVL(TO_CHAR(t.stock_id), '<NULL>') || '|' || NVL(TO_CHAR(t.item_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.location_id), '<NULL>')
       || '|' || NVL(TO_CHAR(t.quantity, 'FM9999999990.000'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.last_count_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(t.lot_number, '<NULL>') || '|', 'SHA256')
FROM stock t;

SELECT 'R9|SHIPPING_ORDERS|' || t.order_id || '|' || STANDARD_HASH(
       NVL(TO_CHAR(t.order_id), '<NULL>') || '|' || NVL(t.order_number, '<NULL>')
       || '|' || NVL(t.customer_ref, '<NULL>') || '|' || NVL(t.status, '<NULL>')
       || '|' || NVL(TO_CHAR(t.priority), '<NULL>')
       || '|' || NVL(TO_CHAR(t.order_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(TO_CHAR(t.ship_by_date, 'YYYY-MM-DD HH24:MI:SS'), '<NULL>')
       || '|' || NVL(t.carrier_code, '<NULL>') || '|' || NVL(t.tracking_number, '<NULL>')
       || '|' || NVL(t.note, '<NULL>') || '|', 'SHA256')
FROM shipping_orders t;

/*
LOGIC EXPLANATION:
1. The three tables contain every difficult case: endless decimals, dates, letters outside ASCII, spaces at the end, NULL and mixed case.
2. The hash comes last on purpose. A hash only says that two rows differ, never why.
3. <NULL> is a marker that must not occur in the data. It keeps NULL and an empty text apart.
4. The sign | at the end of the row protects a space at the end. Without it SQL*Plus cuts the space off and sqlcmd does not, so equal rows look different.
*/
