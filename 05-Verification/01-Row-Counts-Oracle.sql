/*
===============================================================================
FILE NAME:    01-Row-Counts-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  Row counts of all tables.
===============================================================================
1. GOAL:       Find missing or doubled rows first, because every later check depends on it.
2. TABLES:     All seven permanent tables (read only).
3. LOGIC:      - Count the rows of every table.
               - The names are written the same way on both sides.
===============================================================================
*/

SET HEADING OFF
SET FEEDBACK OFF
SET PAGESIZE 0
SET LINESIZE 32767
SET TRIMOUT ON

-- STEP 1: One line per table
SELECT 'C1|LOCATIONS|' || COUNT(*) FROM locations UNION ALL
SELECT 'C1|ITEMS|' || COUNT(*) FROM items UNION ALL
SELECT 'C1|STOCK|' || COUNT(*) FROM stock UNION ALL
SELECT 'C1|SHIPPING_ORDERS|' || COUNT(*) FROM shipping_orders UNION ALL
SELECT 'C1|ORDER_LINES|' || COUNT(*) FROM order_lines UNION ALL
SELECT 'C1|PICK_TASKS|' || COUNT(*) FROM pick_tasks UNION ALL
SELECT 'C1|EVENT_LOG|' || COUNT(*) FROM event_log;

/*
LOGIC EXPLANATION:
1. Equal counts prove only that nothing is missing. A row with a wrong value is still counted.
*/
