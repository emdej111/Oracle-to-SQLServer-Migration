/*
===============================================================================
FILE NAME:    09-Integer-Division-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  1/2 is a half or zero.
===============================================================================
1. GOAL:       Show the behaviour of Oracle on the data of this repository.
2. TABLES:     ORDER_LINES, SHIPPING_ORDERS (read only).
3. LOGIC:      - The numbered results have the same number in the other file.
===============================================================================
*/

SET FEEDBACK OFF
SET SERVEROUTPUT ON
SET MARKUP CSV ON DELIMITER '|' QUOTE OFF
SET NULL NULL

-- STEP 1: Two whole numbers
PROMPT == 1 One divided by two
SELECT 1/2 AS Half FROM DUAL;

-- STEP 2: Orders that were shipped incomplete
PROMPT == 2 Share of picked pieces, incomplete orders
SELECT COUNT(*) AS Orders, SUM(CASE WHEN q.picked_share = 0 THEN 1 ELSE 0 END) AS ShownAsZero,
       ROUND(MIN(q.picked_share), 2) AS LowestShare
FROM (SELECT SUM(l.picked_qty) / SUM(l.ordered_qty) AS picked_share
      FROM shipping_orders o, order_lines l
      WHERE o.order_id = l.order_id AND o.status = 'SHIPPED'
      GROUP BY o.order_id
      HAVING SUM(l.picked_qty) < SUM(l.ordered_qty)) q;

-- STEP 3: Division by zero is loud
PROMPT == 3 Division by zero
DECLARE
    v_result  NUMBER;
BEGIN
    SELECT 1 / (COUNT(*) - COUNT(*)) INTO v_result FROM DUAL;
EXCEPTION
    WHEN ZERO_DIVIDE THEN
        DBMS_OUTPUT.PUT_LINE('ErrorText');
        DBMS_OUTPUT.PUT_LINE(SQLERRM);
END;
/

/*
LOGIC EXPLANATION:
1. NUMBER has no separate type for whole numbers, so every division keeps its decimals.
*/
