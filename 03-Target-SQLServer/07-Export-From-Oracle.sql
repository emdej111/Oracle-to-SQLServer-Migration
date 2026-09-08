/*
===============================================================================
FILE NAME:    07-Export-From-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
TRANSLATES:   Nothing, it reads the data of 01-Source-Oracle/06-Seed-Data.sql.
              RUNS ON ORACLE, not on SQL Server.
DESCRIPTION:  Writes the rows of the source as T-SQL.
===============================================================================
1. GOAL:       Move the real rows instead of generating them a second time.
2. TABLES:     All seven permanent tables (read only).
3. LOGIC:      - Every row becomes one INSERT with an explicit format.
               - Dates, numbers, NULL and letters are written so that no setting matters.
               - The expected number of rows travels with the data and is checked at the end.
===============================================================================
*/

SET HEADING OFF
SET FEEDBACK OFF
SET PAGESIZE 0
SET LINESIZE 32767
SET TRIMOUT ON

-- STEP 1: Everything is one transaction, a failed load leaves the tables empty
SELECT 'USE WarehouseOps;' || CHR(10) || 'GO' || CHR(10)
       || 'SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;'
       || CHR(10) || 'BEGIN TRANSACTION;' || CHR(10) || 'GO' FROM DUAL;

-- STEP 2: Parents before children, because the foreign keys are already active
-- A GO after every 200 rows keeps the batches small.
SELECT 'INSERT INTO dbo.Locations (location_id, location_code, parent_location_id, location_type, is_active) VALUES ('
       || q.location_id || ',''' || q.location_code || ''','
       || NVL(TO_CHAR(q.parent_location_id), 'NULL') || ','''
       || q.location_type || ''',''' || q.is_active || ''');'
       || CASE WHEN MOD(ROWNUM, 200) = 0 THEN CHR(10) || 'GO' END
FROM (SELECT l.* FROM locations l ORDER BY l.location_id) q;

-- The weight is rounded here, visibly, and not by a silent conversion in the target
SELECT 'INSERT INTO dbo.Items (item_id, item_code, description, unit_weight, unit_price, pack_size, created_date) VALUES ('
       || q.item_id || ',''' || q.item_code || ''','
       || NVL2(q.description, 'N''' || REPLACE(q.description, '''', '''''') || '''', 'NULL') || ','
       || NVL(TO_CHAR(ROUND(q.unit_weight, 3), 'TM9'), 'NULL') || ','
       || NVL(TO_CHAR(q.unit_price, 'TM9'), 'NULL') || ',' || q.pack_size || ','''
       || TO_CHAR(q.created_date, 'YYYY-MM-DD"T"HH24:MI:SS') || ''');'
       || CASE WHEN MOD(ROWNUM, 200) = 0 THEN CHR(10) || 'GO' END
FROM (SELECT i.* FROM items i ORDER BY i.item_id) q;

SELECT 'INSERT INTO dbo.Stock (stock_id, item_id, location_id, lot_number, quantity, last_count_date) VALUES ('
       || q.stock_id || ',' || q.item_id || ',' || q.location_id || ','
       || NVL2(q.lot_number, '''' || REPLACE(q.lot_number, '''', '''''') || '''', 'NULL') || ','
       || TO_CHAR(q.quantity, 'TM9') || ','
       || NVL2(q.last_count_date, '''' || TO_CHAR(q.last_count_date, 'YYYY-MM-DD"T"HH24:MI:SS') || '''', 'NULL')
       || ');' || CASE WHEN MOD(ROWNUM, 200) = 0 THEN CHR(10) || 'GO' END
FROM (SELECT s.* FROM stock s ORDER BY s.stock_id) q;

SELECT 'INSERT INTO dbo.ShippingOrders (order_id, order_number, customer_ref, status, priority, order_date, ship_by_date, carrier_code, tracking_number, note) VALUES ('
       || q.order_id || ',''' || q.order_number || ''',''' || REPLACE(q.customer_ref, '''', '''''') || ''','''
       || q.status || ''',' || NVL(TO_CHAR(q.priority), 'NULL') || ','''
       || TO_CHAR(q.order_date, 'YYYY-MM-DD"T"HH24:MI:SS') || ''','
       || NVL2(q.ship_by_date, '''' || TO_CHAR(q.ship_by_date, 'YYYY-MM-DD"T"HH24:MI:SS') || '''', 'NULL') || ','
       || NVL2(q.carrier_code, '''' || q.carrier_code || '''', 'NULL') || ','
       || NVL2(q.tracking_number, '''' || q.tracking_number || '''', 'NULL') || ','
       || NVL2(q.note, 'N''' || REPLACE(q.note, '''', '''''') || '''', 'NULL') || ');'
       || CASE WHEN MOD(ROWNUM, 200) = 0 THEN CHR(10) || 'GO' END
FROM (SELECT o.* FROM shipping_orders o ORDER BY o.order_id) q;

SELECT 'INSERT INTO dbo.OrderLines (order_line_id, order_id, line_no, item_id, ordered_qty, picked_qty) VALUES ('
       || q.order_line_id || ',' || q.order_id || ',' || q.line_no || ',' || q.item_id || ','
       || TO_CHAR(q.ordered_qty, 'TM9') || ',' || NVL(TO_CHAR(q.picked_qty, 'TM9'), 'NULL') || ');'
       || CASE WHEN MOD(ROWNUM, 200) = 0 THEN CHR(10) || 'GO' END
FROM (SELECT l.* FROM order_lines l ORDER BY l.order_line_id) q;

SELECT 'INSERT INTO dbo.PickTasks (pick_task_id, order_line_id, stock_id, quantity, status, assigned_to, created_date, completed_date) VALUES ('
       || q.pick_task_id || ',' || q.order_line_id || ',' || q.stock_id || ','
       || TO_CHAR(q.quantity, 'TM9') || ',''' || q.status || ''','
       || NVL2(q.assigned_to, '''' || REPLACE(q.assigned_to, '''', '''''') || '''', 'NULL') || ','''
       || TO_CHAR(q.created_date, 'YYYY-MM-DD"T"HH24:MI:SS') || ''','
       || NVL2(q.completed_date, '''' || TO_CHAR(q.completed_date, 'YYYY-MM-DD"T"HH24:MI:SS') || '''', 'NULL') || ');'
       || CASE WHEN MOD(ROWNUM, 200) = 0 THEN CHR(10) || 'GO' END
FROM (SELECT t.* FROM pick_tasks t ORDER BY t.pick_task_id) q;

SELECT 'INSERT INTO dbo.EventLog (event_id, event_date, event_type, source_name, reference_id, message) VALUES ('
       || q.event_id || ',''' || TO_CHAR(q.event_date, 'YYYY-MM-DD"T"HH24:MI:SS') || ''','''
       || q.event_type || ''',' || NVL2(q.source_name, '''' || q.source_name || '''', 'NULL') || ','
       || NVL(TO_CHAR(q.reference_id), 'NULL') || ','
       || NVL2(q.message, 'N''' || REPLACE(q.message, '''', '''''') || '''', 'NULL') || ');'
       || CASE WHEN MOD(ROWNUM, 200) = 0 THEN CHR(10) || 'GO' END
FROM (SELECT e.* FROM event_log e ORDER BY e.event_id) q;

SELECT 'GO' FROM DUAL;

-- STEP 3: The counts of the source, checked in the target before the commit
SELECT 'IF (SELECT COUNT(*) FROM dbo.' || c.target_name || ') <> ' || c.row_count
       || ' THROW 50100, ''Wrong number of rows in ' || c.target_name || ''', 1;'
FROM (SELECT 'Locations' AS target_name, COUNT(*) AS row_count FROM locations UNION ALL
      SELECT 'Items', COUNT(*) FROM items UNION ALL
      SELECT 'Stock', COUNT(*) FROM stock UNION ALL
      SELECT 'ShippingOrders', COUNT(*) FROM shipping_orders UNION ALL
      SELECT 'OrderLines', COUNT(*) FROM order_lines UNION ALL
      SELECT 'PickTasks', COUNT(*) FROM pick_tasks UNION ALL
      SELECT 'EventLog', COUNT(*) FROM event_log) c;

SELECT 'COMMIT TRANSACTION;' || CHR(10) || 'GO' FROM DUAL;

/*
LOGIC EXPLANATION:
1. The format YYYY-MM-DDTHH:MI:SS is read the same way under every language setting
   of SQL Server. DD-MON-RR, the default of Oracle, is not.
2. N'...' keeps letters outside ASCII. Without the N they depend on the code page.
3. One INSERT per row is slow and is fine for 4240 rows. For millions of rows
   the way is bcp, BULK INSERT or SSIS.
*/
