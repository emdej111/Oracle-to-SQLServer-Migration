/*
===============================================================================
FILE NAME:    10-Date-With-Time-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  The same type name, with or without the time.
===============================================================================
1. GOAL:       Show the behaviour of Oracle on the data of this repository.
2. TABLES:     SHIPPING_ORDERS (read only).
3. LOGIC:      - The numbered results have the same number in the other file.
===============================================================================
*/

SET FEEDBACK OFF
SET SERVEROUTPUT ON
SET MARKUP CSV ON DELIMITER '|' QUOTE OFF
SET NULL NULL

-- STEP 1: One value
PROMPT == 1 Order 123
SELECT TO_CHAR(o.order_date, 'YYYY-MM-DD HH24:MI:SS') AS OrderDate
FROM shipping_orders o
WHERE o.order_id = 123;

-- STEP 2: Orders with exactly this date, only midnight matches
PROMPT == 2 Orders where order_date = March 6
SELECT COUNT(*) AS Orders FROM shipping_orders o WHERE o.order_date = DATE '2026-03-06';

-- STEP 3: What can be lost
PROMPT == 3 Orders that have a time
SELECT COUNT(*) AS Orders FROM shipping_orders o WHERE o.order_date <> TRUNC(o.order_date);

/*
LOGIC EXPLANATION:
1. DATE holds date, hours, minutes and seconds. The usual output format does not show the time, so many people do not know that it is there.
*/
