/*
===============================================================================
FILE NAME:    11-Quoted-Identifier-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  A setting of the connection that decides whether an UPDATE works.
===============================================================================
1. GOAL:       Show the behaviour of Oracle on the data of this repository.
2. TABLES:     SHIPPING_ORDERS, STOCK. Everything is rolled back.
3. LOGIC:      - The numbered results have the same number in the other file.
===============================================================================
*/

SET FEEDBACK OFF
SET SERVEROUTPUT ON
SET MARKUP CSV ON DELIMITER '|' QUOTE OFF
SET NULL NULL

-- STEP 1: Oracle has no such setting, double quotes always mean a name
PROMPT == 1 Double quotes
SELECT o."ORDER_NUMBER" AS OrderNumber FROM shipping_orders o WHERE o.order_id = 1;

-- STEP 2: An update works from every tool, whatever indexes exist
PROMPT == 2 Update of a table with a unique index on an optional column
BEGIN
    UPDATE shipping_orders o SET o.priority = o.priority WHERE o.order_id = 1;
    DBMS_OUTPUT.PUT_LINE('RowsUpdated');
    DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT);
END;
/
ROLLBACK;

/*
LOGIC EXPLANATION:
1. There is nothing to translate here. The trap belongs to the target and cannot be found by reading the source.
*/
