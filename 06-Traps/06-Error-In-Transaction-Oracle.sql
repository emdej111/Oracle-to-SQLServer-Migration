/*
===============================================================================
FILE NAME:    06-Error-In-Transaction-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  What is left of the work of the caller after a failed call.
===============================================================================
1. GOAL:       Show the behaviour of Oracle on the data of this repository.
2. TABLES:     ITEMS. Everything is rolled back.
3. LOGIC:      - The numbered results have the same number in the other file.
===============================================================================
*/

SET FEEDBACK OFF
SET SERVEROUTPUT ON
SET MARKUP CSV ON DELIMITER '|' QUOTE OFF
SET NULL NULL

-- STEP 1: The caller works, a call fails, the caller goes on
PROMPT == 1 The caller after a failed call
UPDATE items i SET i.pack_size = 99 WHERE i.item_id = 1;

DECLARE
    v_pack_size  NUMBER;
    v_code       NUMBER;
BEGIN
    BEGIN
        pkg_warehouse.allocate_order(-1);
    EXCEPTION
        WHEN OTHERS THEN v_code := SQLCODE;
    END;

    SELECT i.pack_size INTO v_pack_size FROM items i WHERE i.item_id = 1;
    DBMS_OUTPUT.PUT_LINE('ErrorNumber|PackSize|TransactionOpen');
    DBMS_OUTPUT.PUT_LINE(v_code || '|' || v_pack_size || '|'
        || CASE WHEN DBMS_TRANSACTION.LOCAL_TRANSACTION_ID IS NULL THEN 'no' ELSE 'yes' END);
END;
/
ROLLBACK;

/*
LOGIC EXPLANATION:
1. An exception undoes only the statement that failed. The transaction and everything before it stay.
*/
