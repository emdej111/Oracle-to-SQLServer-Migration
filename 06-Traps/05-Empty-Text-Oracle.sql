/*
===============================================================================
FILE NAME:    05-Empty-Text-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  An empty text is stored as NULL or as a value of its own.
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

-- STEP 1: 30 notes were written as '' by the seed file
PROMPT == 1 How the notes can be found
SELECT SUM(CASE WHEN o.note IS NULL THEN 1 ELSE 0 END) AS IsNullFinds,
       SUM(CASE WHEN o.note = '' THEN 1 ELSE 0 END) AS EmptyFinds
FROM shipping_orders o;

/*
LOGIC EXPLANATION:
1. In Oracle '' is NULL. A comparison with '' is never true, not even for the rows that were written as ''.
*/
