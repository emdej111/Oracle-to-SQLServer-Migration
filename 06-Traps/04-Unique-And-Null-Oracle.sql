/*
===============================================================================
FILE NAME:    04-Unique-And-Null-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  A unique column with several NULL values.
===============================================================================
1. GOAL:       Show the behaviour of Oracle on the data of this repository.
2. TABLES:     SHIPPING_ORDERS.
3. LOGIC:      - The numbered results have the same number in the other file.
===============================================================================
*/

SET FEEDBACK OFF
SET SERVEROUTPUT ON
SET MARKUP CSV ON DELIMITER '|' QUOTE OFF
SET NULL NULL

-- STEP 1: The constraint and the rows it accepts
PROMPT == 1 Orders without a tracking number, under a UNIQUE constraint
SELECT k.status AS ConstraintStatus,
       (SELECT COUNT(*) FROM shipping_orders o WHERE o.tracking_number IS NULL) AS OrdersWithoutNumber
FROM user_constraints k
WHERE k.constraint_name = 'UQ_SHIPPING_ORDERS_TRACKING'
  AND k.constraint_type = 'U';

-- STEP 2: A real duplicate is refused
PROMPT == 2 The same number twice
BEGIN
    UPDATE shipping_orders o SET o.tracking_number = 'TRK00000001' WHERE o.order_id = 2;
EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
        DBMS_OUTPUT.PUT_LINE('ErrorText');
        DBMS_OUTPUT.PUT_LINE(REGEXP_SUBSTR(SQLERRM, '^ORA-\d+'));
END;
/
ROLLBACK;

/*
LOGIC EXPLANATION:
1. Oracle does not write a row into the index if all its columns are NULL. What is not in the index cannot be a duplicate.
*/
