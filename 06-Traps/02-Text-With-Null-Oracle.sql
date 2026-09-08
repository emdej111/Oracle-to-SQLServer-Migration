/*
===============================================================================
FILE NAME:    02-Text-With-Null-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  Text joined with NULL stays a text or becomes NULL.
===============================================================================
1. GOAL:       Show the behaviour of Oracle on the data of this repository.
2. TABLES:     EVENT_LOG, SHIPPING_ORDERS (read only).
3. LOGIC:      - The numbered results have the same number in the other file.
===============================================================================
*/

SET FEEDBACK OFF
SET SERVEROUTPUT ON
SET MARKUP CSV ON DELIMITER '|' QUOTE OFF
SET NULL NULL

-- STEP 1: The messages of the log, built again from the orders
PROMPT == 1 The 387 messages
SELECT COUNT(*) AS Messages,
       SUM(CASE WHEN q.message IS NULL THEN 1 ELSE 0 END) AS MessagesNull,
       SUM(CASE WHEN q.message LIKE '% ' THEN 1 ELSE 0 END) AS EndWithSpace
FROM (SELECT 'Order ' || o.order_number || ' shipped with ' || o.carrier_code AS message
      FROM shipping_orders o
      WHERE o.status = 'SHIPPED') q;

-- STEP 2: Two examples, the second order has no carrier
PROMPT == 2 Two examples
SELECT o.order_number AS OrderNumber,
       '[' || ('Order ' || o.order_number || ' shipped with ' || o.carrier_code) || ']' AS Message
FROM shipping_orders o
WHERE o.order_id IN (4, 5)
ORDER BY o.order_id;

/*
LOGIC EXPLANATION:
1. Oracle does not distinguish NULL from an empty text. Joining an empty text changes nothing, so the rest of the message stays.
*/
