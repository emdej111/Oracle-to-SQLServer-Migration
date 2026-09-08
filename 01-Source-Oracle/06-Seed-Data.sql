/*
===============================================================================
FILE NAME:    06-Seed-Data.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
DESCRIPTION:  Invented data, calculated from row numbers.
===============================================================================
1. GOAL:       Fill the schema with the same rows on every run.
2. TABLES:     All seven permanent tables.
3. LOGIC:      - Generate rows with CONNECT BY LEVEL.
               - Include on purpose the values that cause trouble in a migration.
               - Return the row counts.
===============================================================================
*/

-- STEP 1: Location tree: 1 warehouse, 4 zones, 20 aisles, 200 bins
INSERT INTO locations (location_code, location_type) VALUES ('WH1', 'WAREHOUSE');

INSERT INTO locations (location_code, parent_location_id, location_type)
SELECT p.location_code || '-' || CHR(64 + n.rn), p.location_id, 'ZONE'
FROM locations p,
     (SELECT LEVEL AS rn FROM DUAL CONNECT BY LEVEL <= 4) n
WHERE p.location_type = 'WAREHOUSE'
ORDER BY n.rn;

INSERT INTO locations (location_code, parent_location_id, location_type)
SELECT p.location_code || '-' || LPAD(n.rn, 2, '0'), p.location_id, 'AISLE'
FROM locations p,
     (SELECT LEVEL AS rn FROM DUAL CONNECT BY LEVEL <= 5) n
WHERE p.location_type = 'ZONE'
ORDER BY p.location_code, n.rn;

INSERT INTO locations (location_code, parent_location_id, location_type)
SELECT p.location_code || '-' || LPAD(n.rn, 3, '0'), p.location_id, 'BIN'
FROM locations p,
     (SELECT LEVEL AS rn FROM DUAL CONNECT BY LEVEL <= 10) n
WHERE p.location_type = 'AISLE'
ORDER BY p.location_code, n.rn;

-- STEP 2: 120 items
-- Every 8th weight is a division by 3. Unless the result is whole, its decimals
-- never end. Every 10th description has a letter outside ASCII.
-- The NULL needs its own branch, because NULL || 5 is '5' in Oracle and not NULL.
INSERT INTO items (item_code, description, unit_weight, unit_price, pack_size, created_date)
SELECT 'ITM-' || LPAD(n.rn, 4, '0'),
       CASE MOD(n.rn, 10) WHEN 0 THEN 'Décor panel ' || n.rn
                          WHEN 5 THEN NULL
                          ELSE 'Storage box ' || n.rn END,
       CASE WHEN MOD(n.rn, 8) = 0 THEN n.rn / 3 ELSE ROUND(n.rn * 0.37, 3) END,
       ROUND(5 + n.rn * 1.115, 2),
       DECODE(MOD(n.rn, 3), 0, 1, 1, 6, 12),
       DATE '2025-01-15' + n.rn + 9/24
FROM (SELECT LEVEL AS rn FROM DUAL CONNECT BY LEVEL <= 120) n
ORDER BY n.rn;

-- STEP 3: 360 stock rows, 3 bins per item
-- Every 15th item is almost sold out, so some orders cannot be filled.
-- Some lots end with a space and some are missing, as in manual data entry.
INSERT INTO stock (item_id, location_id, lot_number, quantity, last_count_date)
SELECT i.item_id,
       b.location_id,
       CASE k.rn
           WHEN 1 THEN 'LOT-' || LPAD(MOD(i.item_id, 12), 2, '0')
           WHEN 2 THEN 'LOT-' || LPAD(MOD(i.item_id, 12), 2, '0')
                       || CASE WHEN MOD(i.item_id, 4) = 0 THEN ' ' END
       END,
       CASE WHEN MOD(i.item_id, 15) = 0 THEN 2
            WHEN MOD(i.item_id, 9) = 0 THEN 37.5 + k.rn
            ELSE 40 + MOD(i.item_id * k.rn * 13, 200) END,
       CASE WHEN MOD(i.item_id + k.rn, 5) <> 0
            THEN DATE '2026-02-01' + MOD(i.item_id * k.rn, 28) + MOD(i.item_id * 17, 24)/24 END
FROM items i,
     (SELECT LEVEL AS rn FROM DUAL CONNECT BY LEVEL <= 3) k,
     (SELECT l.location_id, ROW_NUMBER() OVER (ORDER BY l.location_code) AS bin_no
      FROM locations l
      WHERE l.location_type = 'BIN') b
WHERE b.bin_no = 1 + MOD(i.item_id * 7 + k.rn * 61, 200)
ORDER BY i.item_id, k.rn;

-- STEP 4: 600 orders, 10 per day
-- 1 to 400 are finished, 401 to 430 are being picked, the rest are new.
-- Every 50th order has the time 00:00:00, exactly on the border of a day.
-- The note '' is written on purpose: Oracle stores it as NULL.
INSERT INTO shipping_orders (order_number, customer_ref, status, priority, order_date,
                             ship_by_date, carrier_code, tracking_number, note)
SELECT 'SO-' || LPAD(q.rn, 6, '0'),
       CASE WHEN MOD(q.rn, 23) = 0 THEN 'cust-' ELSE 'CUST-' END || LPAD(1 + MOD(q.rn, 40), 3, '0'),
       q.status,
       DECODE(MOD(q.rn, 7), 0, NULL, 1 + MOD(q.rn, 3)),
       q.order_date,
       TRUNC(q.order_date) + 2 + 16/24,
       DECODE(MOD(q.rn, 5), 0, NULL, 1, 'EXP', 3, 'PAL', 'STD'),
       CASE WHEN q.status = 'SHIPPED' THEN 'TRK' || LPAD(q.rn, 8, '0') END,
       CASE WHEN MOD(q.rn, 11) = 0 THEN 'Leave at gate 3'
            WHEN MOD(q.rn, 13) = 0 THEN 'Call before delivery '
            WHEN MOD(q.rn, 17) = 0 THEN '' END
FROM (SELECT n.rn,
             CASE WHEN n.rn <= 400 AND MOD(n.rn, 30) = 0 THEN 'CANCELLED'
                  WHEN n.rn <= 400 THEN 'SHIPPED'
                  WHEN n.rn <= 430 THEN 'ALLOCATED'
                  ELSE 'NEW' END AS status,
             DATE '2026-03-02' + TRUNC((n.rn - 1) / 10)
                 + CASE WHEN MOD(n.rn, 50) = 0 THEN 0 ELSE MOD(n.rn * 37, 1440) / 1440 END AS order_date
      FROM (SELECT LEVEL AS rn FROM DUAL CONNECT BY LEVEL <= 600) n) q
ORDER BY q.rn;

-- STEP 5: 1 to 4 lines per order
-- Orders that are being picked avoid the items that are almost sold out.
-- Every 29th order was shipped with one piece less on the lines above 1 piece.
INSERT INTO order_lines (order_id, line_no, item_id, ordered_qty, picked_qty)
SELECT q.order_id, q.line_no,
       CASE WHEN q.status = 'ALLOCATED' AND MOD(q.item_no, 15) = 0
            THEN q.item_no + 1 - DECODE(q.item_no, 120, 120, 0)
            ELSE q.item_no END,
       q.ordered_qty,
       CASE WHEN q.status = 'SHIPPED'
            THEN q.ordered_qty - CASE WHEN MOD(q.order_id, 29) = 0 AND q.ordered_qty > 1
                                      THEN 1 ELSE 0 END END
FROM (SELECT o.order_id, o.status, k.rn AS line_no,
             1 + MOD(o.order_id * 7 + k.rn * 31, 120) AS item_no,
             1 + MOD(o.order_id * k.rn + o.order_id, 12) AS ordered_qty
      FROM shipping_orders o,
           (SELECT LEVEL AS rn FROM DUAL CONNECT BY LEVEL <= 4) k
      WHERE k.rn <= 1 + MOD(o.order_id, 4)) q
ORDER BY q.order_id, q.line_no;

-- STEP 6: Picking tasks, finished for shipped orders and open for allocated ones
INSERT INTO pick_tasks (order_line_id, stock_id, quantity, status, assigned_to,
                        created_date, completed_date)
SELECT l.order_line_id,
       (SELECT MIN(s.stock_id) FROM stock s WHERE s.item_id = l.item_id),
       NVL(l.picked_qty, l.ordered_qty),
       DECODE(o.status, 'SHIPPED', 'DONE', 'OPEN'),
       DECODE(o.status, 'SHIPPED', 'PICKER' || LPAD(1 + MOD(l.order_line_id, 6), 2, '0')),
       o.order_date + 1/24,
       DECODE(o.status, 'SHIPPED', o.order_date + 3/24)
FROM order_lines l, shipping_orders o
WHERE l.order_id = o.order_id
  AND o.status IN ('SHIPPED', 'ALLOCATED')
ORDER BY l.order_line_id;

-- STEP 7: One event per shipped order
INSERT INTO event_log (event_date, event_type, source_name, reference_id, message)
SELECT o.order_date + 4/24, 'SHIPPED', 'SEED', o.order_id,
       'Order ' || o.order_number || ' shipped with ' || o.carrier_code
FROM shipping_orders o
WHERE o.status = 'SHIPPED'
ORDER BY o.order_id;

COMMIT;

-- STEP 8: Row counts
SELECT 'LOCATIONS' AS TableName, COUNT(*) AS RowsInTable FROM locations UNION ALL
SELECT 'ITEMS', COUNT(*) FROM items UNION ALL
SELECT 'STOCK', COUNT(*) FROM stock UNION ALL
SELECT 'SHIPPING_ORDERS', COUNT(*) FROM shipping_orders UNION ALL
SELECT 'ORDER_LINES', COUNT(*) FROM order_lines UNION ALL
SELECT 'PICK_TASKS', COUNT(*) FROM pick_tasks UNION ALL
SELECT 'EVENT_LOG', COUNT(*) FROM event_log;

/*
LOGIC EXPLANATION:
1. Nothing is random, so results can be compared between runs and between the
   two databases.
2. The difficult values are planted: numbers without an end, letters outside
   ASCII, spaces at the end, mixed case, NULL in columns used for sorting and
   times exactly at midnight.
3. All values are invented.
*/
