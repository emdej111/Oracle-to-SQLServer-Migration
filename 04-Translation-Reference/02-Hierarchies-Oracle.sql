/*
===============================================================================
FILE NAME:    02-Hierarchies-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  CONNECT BY and the recursive CTE. Oracle side.
===============================================================================
1. GOAL:       Translate the way of thinking, not only the syntax.
2. TABLES:     LOCATIONS, STOCK (read only).
3. LOGIC:      - Every topic has the same number in both files.
               - The results are compared in the README.
===============================================================================
*/

SET FEEDBACK OFF
SET SERVEROUTPUT ON
SET MARKUP CSV ON DELIMITER '|' QUOTE OFF
SET NULL NULL

-- STEP 1: From the root down
PROMPT == 01 From the root down
SELECT t.location_code AS LocationCode,
       LEVEL AS TreeLevel,
       SYS_CONNECT_BY_PATH(t.location_code, '/') AS TreePath,
       CONNECT_BY_ISLEAF AS IsLeaf
FROM locations t
WHERE t.location_type IN ('WAREHOUSE', 'ZONE')
   OR t.location_code = 'WH1-A-01'
START WITH t.parent_location_id IS NULL
CONNECT BY PRIOR t.location_id = t.parent_location_id
ORDER SIBLINGS BY t.location_code;

-- STEP 2: From a bin up to the root
PROMPT == 02 From a bin up to the root
SELECT LEVEL AS StepNo, t.location_code AS LocationCode, t.location_type AS LocationType
FROM locations t
START WITH t.location_code = 'WH1-B-03-007'
CONNECT BY t.location_id = PRIOR t.parent_location_id
ORDER BY LEVEL;

-- STEP 3: Totals per branch
PROMPT == 03 Totals per branch
SELECT q.zone_code AS ZoneCode, SUM(s.quantity) AS Quantity, COUNT(*) AS StockRows
FROM (SELECT CONNECT_BY_ROOT t.location_code AS zone_code, t.location_id
      FROM locations t
      START WITH t.location_type = 'ZONE'
      CONNECT BY PRIOR t.location_id = t.parent_location_id) q, stock s
WHERE s.location_id = q.location_id
GROUP BY q.zone_code
ORDER BY q.zone_code;

-- STEP 4: A circle in the data
PROMPT == 04 A circle in the data
BEGIN
    FOR r IN (WITH links AS (SELECT 1 AS id, 3 AS parent_id FROM DUAL UNION ALL
                             SELECT 2, 1 FROM DUAL UNION ALL
                             SELECT 3, 2 FROM DUAL)
              SELECT l.id FROM links l
              START WITH l.id = 1
              CONNECT BY PRIOR l.id = l.parent_id) LOOP
        NULL;
    END LOOP;
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('ErrorText');
        DBMS_OUTPUT.PUT_LINE(SQLERRM);
END;
/

-- STEP 5: A circle, stopped by hand
PROMPT == 05 A circle, stopped by hand
WITH links AS (SELECT 1 AS id, 3 AS parent_id FROM DUAL UNION ALL
               SELECT 2, 1 FROM DUAL UNION ALL
               SELECT 3, 2 FROM DUAL)
SELECT l.id AS Id, LEVEL AS TreeLevel, CONNECT_BY_ISCYCLE AS ClosesCircle
FROM links l
START WITH l.id = 1
CONNECT BY NOCYCLE PRIOR l.id = l.parent_id
ORDER BY LEVEL;

-- STEP 6: Generating rows
PROMPT == 06 Generating rows
SELECT LEVEL AS DayNo, TO_CHAR(DATE '2026-03-01' + LEVEL, 'YYYY-MM-DD') AS CalendarDay
FROM DUAL
CONNECT BY LEVEL <= 3;

/*
LOGIC EXPLANATION:
1. CONNECT BY describes a relation between a row and its parent. The database walks.
2. A recursive CTE describes one step. The first part gives the starting rows, the second part finds the next generation until none is left.
3. Everything Oracle gives ready made (LEVEL, path, root, circle) is carried along as a column.
*/
