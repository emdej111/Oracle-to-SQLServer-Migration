/*
===============================================================================
FILE NAME:    08-Upper-And-Lower-Case-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  Two references that differ only in case.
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

-- STEP 1: One customer
PROMPT == 1 Orders of CUST-024
SELECT COUNT(*) AS Orders FROM shipping_orders o WHERE o.customer_ref = 'CUST-024';

-- STEP 2: All customers
PROMPT == 2 Different customer references
SELECT COUNT(DISTINCT o.customer_ref) AS CustomerRefs FROM shipping_orders o;

/*
LOGIC EXPLANATION:
1. Oracle compares bytes, unless NLS_COMP and NLS_SORT were changed.
*/
