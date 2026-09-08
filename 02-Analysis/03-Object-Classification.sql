/*
===============================================================================
FILE NAME:    03-Object-Classification.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
DESCRIPTION:  Every object with its group and the reason.
===============================================================================
1. GOAL:       Count how many objects are mechanical, a decision or dangerous.
2. TABLES:     USER_OBJECTS, USER_INDEXES, USER_PROCEDURES (Oracle dictionary).
3. LOGIC:      - Write down the group of every object.
               - Compare the list with the dictionary, so nothing is forgotten.
               - Count the objects per group.
===============================================================================
*/

SET FEEDBACK OFF
SET PAGESIZE 200
COLUMN ObjectType FORMAT A10
COLUMN ObjectName FORMAT A28
COLUMN Category FORMAT A12
COLUMN Reason FORMAT A52
COLUMN Problem FORMAT A40

-- STEP 1: The classification, one row per object
-- An object goes into the highest group that any part of it belongs to.
CREATE OR REPLACE VIEW vw_migration_plan AS
    SELECT 'TABLE' AS object_type, 'ITEMS' AS object_name,
           'DANGEROUS' AS category, 'Endless decimals are rounded, DATE holds a time' AS reason FROM DUAL UNION ALL
    SELECT 'TABLE', 'STOCK', 'DANGEROUS',
           'DATE holds a time, lots end with spaces' FROM DUAL UNION ALL
    SELECT 'TABLE', 'SHIPPING_ORDERS', 'DANGEROUS',
           'DATE holds a time, empty note means NULL' FROM DUAL UNION ALL
    SELECT 'TABLE', 'PICK_TASKS', 'DANGEROUS',
           'DATE holds a time' FROM DUAL UNION ALL
    SELECT 'TABLE', 'EVENT_LOG', 'DANGEROUS',
           'DATE holds a time' FROM DUAL UNION ALL
    SELECT 'TABLE', 'LOCATIONS', 'DECISION',
           'NUMBER needs a real type' FROM DUAL UNION ALL
    SELECT 'TABLE', 'ORDER_LINES', 'DECISION',
           'NUMBER needs a real type' FROM DUAL UNION ALL
    SELECT 'TABLE', 'GTT_PICK_CANDIDATES', 'DECISION',
           'Local temporary table, or not needed at all' FROM DUAL UNION ALL
    SELECT 'SEQUENCE', 'SEQ_LOCATIONS', 'DECISION',
           'IDENTITY or SEQUENCE' FROM DUAL UNION ALL
    SELECT 'SEQUENCE', 'SEQ_ITEMS', 'DECISION',
           'IDENTITY or SEQUENCE' FROM DUAL UNION ALL
    SELECT 'SEQUENCE', 'SEQ_STOCK', 'DECISION',
           'IDENTITY or SEQUENCE' FROM DUAL UNION ALL
    SELECT 'SEQUENCE', 'SEQ_SHIPPING_ORDERS', 'DECISION',
           'IDENTITY or SEQUENCE' FROM DUAL UNION ALL
    SELECT 'SEQUENCE', 'SEQ_ORDER_LINES', 'DECISION',
           'IDENTITY or SEQUENCE' FROM DUAL UNION ALL
    SELECT 'SEQUENCE', 'SEQ_PICK_TASKS', 'DECISION',
           'IDENTITY or SEQUENCE' FROM DUAL UNION ALL
    SELECT 'SEQUENCE', 'SEQ_EVENT_LOG', 'DECISION',
           'IDENTITY or SEQUENCE' FROM DUAL UNION ALL
    SELECT 'TRIGGER', 'TRG_LOCATIONS_BI', 'MECHANICAL',
           'Dropped once the key is decided' FROM DUAL UNION ALL
    SELECT 'TRIGGER', 'TRG_ITEMS_BI', 'MECHANICAL',
           'Dropped once the key is decided' FROM DUAL UNION ALL
    SELECT 'TRIGGER', 'TRG_STOCK_BI', 'MECHANICAL',
           'Dropped once the key is decided' FROM DUAL UNION ALL
    SELECT 'TRIGGER', 'TRG_SHIPPING_ORDERS_BI', 'MECHANICAL',
           'Dropped once the key is decided' FROM DUAL UNION ALL
    SELECT 'TRIGGER', 'TRG_ORDER_LINES_BI', 'MECHANICAL',
           'Dropped once the key is decided' FROM DUAL UNION ALL
    SELECT 'TRIGGER', 'TRG_PICK_TASKS_BI', 'MECHANICAL',
           'Dropped once the key is decided' FROM DUAL UNION ALL
    SELECT 'TRIGGER', 'TRG_EVENT_LOG_BI', 'MECHANICAL',
           'Dropped once the key is decided' FROM DUAL UNION ALL
    SELECT 'TRIGGER', 'TRG_SHIPPING_ORDERS_STATUS', 'DANGEROUS',
           'Runs per statement, not per row' FROM DUAL UNION ALL
    SELECT 'INDEX', 'IX_ORDER_LINES_ITEM', 'MECHANICAL',
           'Same syntax' FROM DUAL UNION ALL
    SELECT 'INDEX', 'IX_PICK_TASKS_LINE', 'MECHANICAL',
           'Same syntax' FROM DUAL UNION ALL
    SELECT 'INDEX', 'IX_PICK_TASKS_STOCK', 'MECHANICAL',
           'Same syntax' FROM DUAL UNION ALL
    SELECT 'INDEX', 'IX_SHIPPING_ORDERS_STATUS', 'MECHANICAL',
           'Same syntax' FROM DUAL UNION ALL
    SELECT 'VIEW', 'VW_ORDER_OVERVIEW', 'DANGEROUS',
           'DECODE finds NULL, CASE does not' FROM DUAL UNION ALL
    SELECT 'VIEW', 'VW_STOCK_BY_LOCATION', 'DANGEROUS',
           'Text joined with NULL becomes NULL' FROM DUAL UNION ALL
    SELECT 'VIEW', 'VW_LOCATION_TREE', 'DECISION',
           'CONNECT BY becomes a recursive CTE' FROM DUAL UNION ALL
    SELECT 'VIEW', 'VW_LATE_ORDERS', 'MECHANICAL',
           'Date functions, one to one' FROM DUAL UNION ALL
    SELECT 'PACKAGE', 'PKG_WAREHOUSE', 'DECISION',
           'No packages and no shared constants' FROM DUAL UNION ALL
    SELECT 'ROUTINE', 'GET_AVAILABLE_QTY', 'MECHANICAL',
           'NVL becomes ISNULL' FROM DUAL UNION ALL
    SELECT 'ROUTINE', 'GET_ORDER_STATUS', 'DANGEROUS',
           'A missing row raises no error' FROM DUAL UNION ALL
    SELECT 'ROUTINE', 'GET_LAST_ORDER_ID', 'DECISION',
           'Package variable needs another place' FROM DUAL UNION ALL
    SELECT 'ROUTINE', 'GET_NEXT_TASK', 'DANGEROUS',
           'NULL priority is sorted first' FROM DUAL UNION ALL
    SELECT 'ROUTINE', 'LOG_EVENT', 'DANGEROUS',
           'Log entry is lost with the rollback' FROM DUAL UNION ALL
    SELECT 'ROUTINE', 'CREATE_ORDER', 'DANGEROUS',
           'Empty text is no longer NULL' FROM DUAL UNION ALL
    SELECT 'ROUTINE', 'ADD_ORDER_LINE', 'DECISION',
           'A missing row needs its own check' FROM DUAL UNION ALL
    SELECT 'ROUTINE', 'ALLOCATE_ORDER', 'DANGEROUS',
           'NULL date is sorted first, other bins are picked' FROM DUAL UNION ALL
    SELECT 'ROUTINE', 'ALLOCATE_OPEN_ORDERS', 'DANGEROUS',
           'NULL priority is sorted first' FROM DUAL UNION ALL
    SELECT 'ROUTINE', 'CONFIRM_PICK', 'DANGEROUS',
           'A missing task looks like a success' FROM DUAL UNION ALL
    SELECT 'ROUTINE', 'UPSERT_STOCK', 'DANGEROUS',
           'Lots that differ only by a space are mixed' FROM DUAL UNION ALL
    SELECT 'ROUTINE', 'CLOSE_COMPLETED_ORDERS', 'DECISION',
           'Loop becomes one UPDATE' FROM DUAL;

-- STEP 2: What really exists in the schema
-- The package body is not counted, its routines are. Indexes that belong to a
-- constraint are created together with the table.
CREATE OR REPLACE VIEW vw_migration_scope AS
SELECT o.object_type, o.object_name
FROM user_objects o
WHERE o.object_type IN ('TABLE', 'SEQUENCE', 'TRIGGER', 'VIEW', 'PACKAGE')
  AND o.object_name NOT LIKE 'VW\_MIGRATION\_%' ESCAPE '\'
UNION ALL
SELECT 'INDEX', i.index_name
FROM user_indexes i
WHERE NOT EXISTS (SELECT 1 FROM user_constraints k WHERE k.index_name = i.index_name)
UNION ALL
SELECT 'ROUTINE', p.procedure_name
FROM user_procedures p
WHERE p.object_name = 'PKG_WAREHOUSE'
  AND p.procedure_name IS NOT NULL;

-- STEP 3: Nothing may be missing on either side, this must return no rows
SELECT NVL(p.object_name, s.object_name) AS ObjectName,
       CASE WHEN p.object_name IS NULL THEN 'Exists, but is not classified'
            ELSE 'Classified, but does not exist' END AS Problem
FROM vw_migration_plan p
FULL OUTER JOIN vw_migration_scope s
    ON p.object_type = s.object_type
   AND p.object_name = s.object_name
WHERE p.object_name IS NULL
   OR s.object_name IS NULL;

-- STEP 4: The numbers for the estimate
SELECT p.object_type AS ObjectType,
       SUM(DECODE(p.category, 'MECHANICAL', 1, 0)) AS Mechanical,
       SUM(DECODE(p.category, 'DECISION', 1, 0)) AS Decision,
       SUM(DECODE(p.category, 'DANGEROUS', 1, 0)) AS Dangerous,
       COUNT(*) AS Total
FROM vw_migration_plan p
GROUP BY ROLLUP (p.object_type)
ORDER BY GROUPING(p.object_type), p.object_type;

-- STEP 5: The full list
SELECT p.object_type AS ObjectType, p.object_name AS ObjectName,
       p.category AS Category, p.reason AS Reason
FROM vw_migration_plan p
ORDER BY DECODE(p.category, 'DANGEROUS', 1, 'DECISION', 2, 3), p.object_type, p.object_name;

-- STEP 6: The source schema stays as it was
DROP VIEW vw_migration_plan;
DROP VIEW vw_migration_scope;

/*
LOGIC EXPLANATION:
1. The category is a judgement, the list of objects is not. STEP 3 compares the
   judgement with the dictionary, so no object can be forgotten.
2. An object is DANGEROUS if an obvious translation runs without an error and
   gives another result. A translation that fails loudly is not dangerous.
3. The number of objects is not the number of hours. Seven sequences need one
   decision, ALLOCATE_ORDER alone needs more work than all of them.
*/
