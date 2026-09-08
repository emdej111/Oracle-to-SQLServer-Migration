/*
===============================================================================
FILE NAME:    Reader-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle, only through run.sh
DESCRIPTION:  Session B: reads the row that session A is changing.
===============================================================================
1. GOAL:       Show that a reader does not wait in Oracle, but a second writer does.
2. TABLES:     SHIPPING_ORDERS (read only).
3. LOGIC:      - run.sh starts this file and its partner at the same time.
               - Try to lock the row.
               - Read the row and measure the time.
===============================================================================
*/

SET FEEDBACK OFF
SET SERVEROUTPUT ON
SET MARKUP CSV ON DELIMITER '|' QUOTE OFF
SET NULL NULL

DECLARE
    v_start     TIMESTAMP := SYSTIMESTAMP;
    v_priority  NUMBER;
    v_wait      INTERVAL DAY TO SECOND;
    v_result    VARCHAR2(100);
BEGIN
    DBMS_OUTPUT.PUT_LINE('Action|Result|WaitedMs');

    -- STEP 1: A second writer that does not want to wait
    BEGIN
        SELECT o.priority INTO v_priority FROM shipping_orders o WHERE o.order_id = 1 FOR UPDATE WAIT 1;
        v_result := 'got the row, session A was not running';
        ROLLBACK;
    EXCEPTION
        WHEN OTHERS THEN v_result := REGEXP_SUBSTR(SQLERRM, '^ORA-\d+');
    END;
    v_wait := SYSTIMESTAMP - v_start;
    DBMS_OUTPUT.PUT_LINE('Second writer, waits at most 1 second|' || v_result || '|'
        || ROUND(EXTRACT(SECOND FROM v_wait) * 1000));

    -- STEP 2: A normal reader
    v_start := SYSTIMESTAMP;
    SELECT o.priority INTO v_priority FROM shipping_orders o WHERE o.order_id = 1;
    v_wait := SYSTIMESTAMP - v_start;
    DBMS_OUTPUT.PUT_LINE('Normal reader|priority ' || v_priority || '|'
        || ROUND(EXTRACT(SECOND FROM v_wait) * 1000));
END;
/

/*
LOGIC EXPLANATION:
1. Oracle rebuilds the last committed version of the row from the undo data. The reader needs no lock.
2. Two writers of the same row always exclude each other, in every database.
*/
