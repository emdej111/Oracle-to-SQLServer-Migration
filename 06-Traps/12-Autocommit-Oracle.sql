/*
===============================================================================
FILE NAME:    12-Autocommit-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  A DELETE without WHERE, and the attempt to undo it.
===============================================================================
1. GOAL:       Show the behaviour of Oracle on the data of this repository.
2. TABLES:     DEMO_ORDER_LINES, a copy of ORDER_LINES that is dropped at the end.
3. LOGIC:      - The numbered results have the same number in the other file.
===============================================================================
*/

SET FEEDBACK OFF
SET SERVEROUTPUT ON
SET MARKUP CSV ON DELIMITER '|' QUOTE OFF
SET NULL NULL

CREATE TABLE demo_order_lines AS SELECT * FROM order_lines;

-- STEP 1: DELETE without WHERE, then ROLLBACK
PROMPT == 1 DELETE and ROLLBACK
VARIABLE v_before NUMBER
VARIABLE v_deleted NUMBER
EXEC SELECT COUNT(*) INTO :v_before FROM demo_order_lines;
DELETE FROM demo_order_lines;
EXEC SELECT COUNT(*) INTO :v_deleted FROM demo_order_lines;
ROLLBACK;
SELECT :v_before AS RowsBefore, :v_deleted AS RowsAfterDelete, COUNT(*) AS RowsAfterRollback
FROM demo_order_lines;

-- STEP 2: A statement that changes a table commits everything before it
PROMPT == 2 DELETE, then ALTER TABLE, then ROLLBACK
DELETE FROM demo_order_lines WHERE order_id <= 100;
ALTER TABLE demo_order_lines ADD (checked CHAR(1));
ROLLBACK;
SELECT COUNT(*) AS RowsAfterRollback FROM demo_order_lines;

-- STEP 3: The client can commit by itself, then Oracle does not save the rows either
PROMPT == 3 DELETE and ROLLBACK with SET AUTOCOMMIT ON
SET AUTOCOMMIT ON
DELETE FROM demo_order_lines;
SET AUTOCOMMIT OFF
ROLLBACK;
SELECT COUNT(*) AS RowsAfterRollback FROM demo_order_lines;

DROP TABLE demo_order_lines PURGE;

/*
LOGIC EXPLANATION:
1. The first change starts a transaction, and it stays open until COMMIT or ROLLBACK.
2. CREATE, ALTER and DROP commit by themselves, before and after they run. A ROLLBACK after them saves nothing.
3. Whether a statement commits by itself is decided by the client. SQL*Plus does not do it by default, other tools and drivers may.
*/
