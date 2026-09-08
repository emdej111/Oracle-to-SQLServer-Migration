/*
===============================================================================
FILE NAME:    01-Trailing-Space-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  A space at the end of a text is compared or ignored.
===============================================================================
1. GOAL:       Show the behaviour of Oracle on the data of this repository.
2. TABLES:     SHIPPING_ORDERS, STOCK (read only).
3. LOGIC:      - The numbered results have the same number in the other file.
===============================================================================
*/

SET FEEDBACK OFF
SET SERVEROUTPUT ON
SET MARKUP CSV ON DELIMITER '|' QUOTE OFF
SET NULL NULL

-- STEP 1: Search with a space that does not belong there
PROMPT == 1 Search for 'SO-000401 '
SELECT COUNT(*) AS RowsFound
FROM shipping_orders o
WHERE o.order_number = 'SO-000401 ';

-- STEP 2: Different lots
PROMPT == 2 Stock of the lots 04
SELECT '[' || s.lot_number || ']' AS Lot, LENGTH(s.lot_number) AS TextLength, COUNT(*) AS StockRows
FROM stock s
WHERE s.lot_number LIKE 'LOT-04%'
GROUP BY s.lot_number
ORDER BY s.lot_number;

/*
LOGIC EXPLANATION:
1. Oracle compares VARCHAR2 exactly, a space is a character like any other.
*/
