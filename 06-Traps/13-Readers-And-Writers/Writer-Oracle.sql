/*
===============================================================================
FILE NAME:    Writer-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle, only through run.sh
DESCRIPTION:  Session A: changes a row and does not finish.
===============================================================================
1. GOAL:       Hold a change open while another session reads.
2. TABLES:     SHIPPING_ORDERS. The change is rolled back.
3. LOGIC:      - run.sh starts this file and its partner at the same time.
               - Change a row, wait, roll back.
===============================================================================
*/

SET FEEDBACK OFF
SET SERVEROUTPUT ON
SET MARKUP CSV ON DELIMITER '|' QUOTE OFF
SET NULL NULL

-- STEP 1: Change one row and keep the transaction open for 6 seconds
UPDATE shipping_orders o SET o.priority = 99 WHERE o.order_id = 1;
EXEC DBMS_SESSION.SLEEP(6);
ROLLBACK;

/*
LOGIC EXPLANATION:
1. In production this is a long update, or a user who went for a coffee with an open transaction.
*/
