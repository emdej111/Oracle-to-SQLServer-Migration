/*
===============================================================================
FILE NAME:    01-Everyday-Syntax-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  The same tasks in both languages. Oracle side.
===============================================================================
1. GOAL:       Look up how an Oracle expression is written in T-SQL.
2. TABLES:     SHIPPING_ORDERS, ORDER_LINES, ITEMS (read only).
3. LOGIC:      - Every topic has the same number in both files.
               - The results are compared in the README.
===============================================================================
*/

SET FEEDBACK OFF
SET SERVEROUTPUT ON
SET MARKUP CSV ON DELIMITER '|' QUOTE OFF
SET NULL NULL

-- STEP 1: NVL
PROMPT == 01 NVL
SELECT o.order_number AS OrderNumber,
       NVL(o.carrier_code, 'NOT ASSIGNED YET') AS Carrier
FROM shipping_orders o
WHERE o.order_id IN (1, 5)
ORDER BY o.order_id;

-- STEP 2: NVL2
PROMPT == 02 NVL2
SELECT o.order_number AS OrderNumber,
       NVL2(o.tracking_number, 'sent', 'not sent') AS SendState
FROM shipping_orders o
WHERE o.order_id IN (1, 600)
ORDER BY o.order_id;

-- STEP 3: DECODE
PROMPT == 03 DECODE
SELECT o.order_number AS OrderNumber,
       DECODE(o.carrier_code, 'EXP', 'Express', NULL, 'Unassigned', 'Other') AS Carrier
FROM shipping_orders o
WHERE o.order_id IN (1, 2, 5)
ORDER BY o.order_id;

-- STEP 4: SYSDATE
PROMPT == 04 SYSDATE
SELECT CASE WHEN SYSDATE = CAST(SYSTIMESTAMP AS DATE)
            THEN 'whole seconds' END AS SysdatePrecision,
       TO_CHAR(SYSDATE + 1, 'YYYY-MM-DD') AS Tomorrow
FROM DUAL;

-- STEP 5: TRUNC on a date
PROMPT == 05 TRUNC on a date
SELECT TO_CHAR(TRUNC(o.order_date), 'YYYY-MM-DD HH24:MI') AS DayStart,
       TO_CHAR(TRUNC(o.order_date, 'MM'), 'YYYY-MM-DD') AS MonthStart,
       TO_CHAR(TRUNC(o.order_date, 'HH24'), 'HH24:MI') AS HourStart
FROM shipping_orders o
WHERE o.order_id = 123;

-- STEP 6: TO_CHAR
PROMPT == 06 TO_CHAR
SELECT TO_CHAR(o.order_date, 'YYYY-MM-DD HH24:MI:SS') AS IsoText,
       TO_CHAR(o.order_date, 'DD.MM.YYYY') AS LocalText,
       TO_CHAR(1234.5, 'FM9990.00') AS NumberText
FROM shipping_orders o
WHERE o.order_id = 123;

-- STEP 7: TO_DATE
PROMPT == 07 TO_DATE
SELECT TO_CHAR(TO_DATE('05.03.2026 14:30', 'DD.MM.YYYY HH24:MI'), 'YYYY-MM-DD HH24:MI') AS Parsed
FROM DUAL;

-- STEP 8: ROWNUM: the first rows
PROMPT == 08 ROWNUM: the first rows
SELECT q.item_code AS ItemCode, q.unit_price AS UnitPrice
FROM (SELECT i.item_code, i.unit_price
      FROM items i
      ORDER BY i.unit_price DESC) q
WHERE ROWNUM <= 3;

-- STEP 9: ROWNUM: a page
PROMPT == 09 ROWNUM: a page
SELECT p.item_code AS ItemCode, p.unit_price AS UnitPrice
FROM (SELECT q.item_code, q.unit_price, ROWNUM AS rn
      FROM (SELECT i.item_code, i.unit_price
            FROM items i
            ORDER BY i.unit_price DESC) q
      WHERE ROWNUM <= 6) p
WHERE p.rn > 3
ORDER BY p.rn;

-- STEP 10: Joining text
PROMPT == 10 Joining text
SELECT 'Order ' || o.order_number || ' by ' || o.carrier_code || '.' AS Label
FROM shipping_orders o
WHERE o.order_id IN (1, 5)
ORDER BY o.order_id;

-- STEP 11: DUAL
PROMPT == 11 DUAL
SELECT 40 + 2 AS Answer FROM DUAL;

-- STEP 12: SUBSTR
PROMPT == 12 SUBSTR
SELECT SUBSTR('WH1-A-01-007', 5, 1) AS ZoneCode,
       SUBSTR('WH1-A-01-007', 5) AS FromZone,
       SUBSTR('WH1-A-01-007', -3) AS BinCode
FROM DUAL;

-- STEP 13: INSTR
PROMPT == 13 INSTR
SELECT INSTR('WH1-A-01-007', '-') AS FirstDash,
       INSTR('WH1-A-01-007', '-', 1, 2) AS SecondDash,
       INSTR('WH1-A-01-007', '#') AS NotFound
FROM DUAL;

-- STEP 14: Sequences
PROMPT == 14 Sequences
CREATE SEQUENCE seq_reference_demo START WITH 100;
SELECT seq_reference_demo.NEXTVAL AS NewKey FROM DUAL;
SELECT seq_reference_demo.CURRVAL AS SameKeyAgain FROM DUAL;
DROP SEQUENCE seq_reference_demo;

-- STEP 15: LISTAGG
PROMPT == 15 LISTAGG
SELECT l.order_id AS OrderId,
       LISTAGG(i.item_code, ', ') WITHIN GROUP (ORDER BY i.item_code) AS ItemList
FROM order_lines l, items i
WHERE l.item_id = i.item_id
  AND l.order_id IN (2, 3)
GROUP BY l.order_id
ORDER BY l.order_id;

-- STEP 16: Analytic functions
PROMPT == 16 Analytic functions
SELECT o.order_number AS OrderNumber,
       ROW_NUMBER() OVER (ORDER BY o.order_date) AS RowNo,
       LAG(o.order_number) OVER (ORDER BY o.order_date) AS PreviousOrder,
       COUNT(*) OVER (PARTITION BY o.carrier_code) AS SameCarrier
FROM shipping_orders o
WHERE o.order_id BETWEEN 1 AND 6
ORDER BY o.order_date;

-- STEP 17: GREATEST and LEAST
PROMPT == 17 GREATEST and LEAST
SELECT GREATEST(3, 7) AS BothGiven,
       GREATEST(3, NULL) AS OneMissing
FROM DUAL;

-- STEP 18: ADD_MONTHS
PROMPT == 18 ADD_MONTHS
SELECT TO_CHAR(ADD_MONTHS(DATE '2026-02-28', 1), 'YYYY-MM-DD') AS OneMonthLater
FROM DUAL;

/*
LOGIC EXPLANATION:
1. Columns whose name starts with "Wrong" show the result of a literal translation.
2. The files only read, the demo sequence is dropped again.
*/
