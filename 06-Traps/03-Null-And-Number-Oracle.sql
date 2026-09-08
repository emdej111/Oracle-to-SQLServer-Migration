/*
===============================================================================
FILE NAME:    03-Null-And-Number-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  A number joined with NULL, and a number joined with a text.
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

-- STEP 1: NULL disappears, and || always makes a text
PROMPT == 1 Fixed values
SELECT NULL || 5 AS NullAndFive, '7' || 5 AS SevenAndFive, 2 || 1 AS TwoAndOne FROM DUAL;

-- STEP 2: A sort key from the priority and a digit
PROMPT == 2 Priority joined with a digit from 0 to 6
SELECT COUNT(*) AS Orders,
       SUM(CASE WHEN q.sort_key IS NULL THEN 1 ELSE 0 END) AS KeysNull,
       MIN(q.sort_key) AS Lowest, MAX(q.sort_key) AS Highest
FROM (SELECT o.priority || MOD(o.order_id, 7) AS sort_key FROM shipping_orders o) q;

/*
LOGIC EXPLANATION:
1. || is always an operation on text. A number is converted first.
2. A NULL priority leaves a key with one digit less. It looks valid, so this is also a weakness of the source.
*/
