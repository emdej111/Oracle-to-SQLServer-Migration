/*
===============================================================================
FILE NAME:    01-Pattern-Scan.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
DESCRIPTION:  Counts the Oracle constructs that need attention.
===============================================================================
1. GOAL:       Find out how often each construct is used, before estimating the work.
2. TABLES:     USER_SOURCE, USER_VIEWS (Oracle dictionary, read only).
3. LOGIC:      - Read the source of the package, the triggers and the views.
               - Remove comments, so that only code is counted.
               - Count every construct with a regular expression.
===============================================================================
*/

SET FEEDBACK OFF
COLUMN Construct FORMAT A34
COLUMN PackageBody FORMAT 999999
COLUMN Triggers FORMAT 999999
COLUMN Views FORMAT 999999

-- STEP 1: Count the constructs in the stored code
WITH code AS (
    SELECT s.type AS code_type, REGEXP_REPLACE(s.text, '--.*$', '', 1, 0, 'm') AS text
    FROM user_source s
    WHERE s.type IN ('PACKAGE BODY', 'TRIGGER')
    UNION ALL
    SELECT 'VIEW', v.text_vc
    FROM user_views v
),
patterns AS (
    SELECT 1 AS sort_no, 'NVL' AS construct, '(^|\W)NVL\s*\(' AS pattern FROM DUAL UNION ALL
    SELECT 2, 'NVL2', '(^|\W)NVL2\s*\(' FROM DUAL UNION ALL
    SELECT 3, 'DECODE', '(^|\W)DECODE\s*\(' FROM DUAL UNION ALL
    SELECT 4, 'SYSDATE', '(^|\W)SYSDATE(\W|$)' FROM DUAL UNION ALL
    SELECT 5, 'FROM DUAL', 'FROM\s+DUAL' FROM DUAL UNION ALL
    SELECT 6, 'TRUNC', '(^|\W)TRUNC\s*\(' FROM DUAL UNION ALL
    SELECT 7, 'TO_CHAR', '(^|\W)TO_CHAR\s*\(' FROM DUAL UNION ALL
    SELECT 8, 'Outer join (+)', '\(\+\)' FROM DUAL UNION ALL
    SELECT 9, 'Joining text with ||', '\|\|' FROM DUAL UNION ALL
    SELECT 10, 'ROWNUM', '(^|\W)ROWNUM(\W|$)' FROM DUAL UNION ALL
    SELECT 11, 'CONNECT BY', '(^|\W)CONNECT\s+BY(\W|$)' FROM DUAL UNION ALL
    SELECT 12, 'sequence.NEXTVAL', '\.NEXTVAL' FROM DUAL UNION ALL
    SELECT 13, 'LOOP (start of a loop)', '(IN\s+c_\w+(\(.*\))?|p_max_orders\))\s+LOOP' FROM DUAL UNION ALL
    SELECT 14, 'ORDER BY', '(^|\W)ORDER\s+BY(\W|$)' FROM DUAL UNION ALL
    SELECT 15, 'WHEN NO_DATA_FOUND', 'WHEN\s+NO_DATA_FOUND' FROM DUAL UNION ALL
    SELECT 16, 'WHEN OTHERS', 'WHEN\s+OTHERS' FROM DUAL UNION ALL
    SELECT 17, 'RAISE_APPLICATION_ERROR', 'RAISE_APPLICATION_ERROR' FROM DUAL UNION ALL
    SELECT 18, 'FOR UPDATE', 'FOR\s+UPDATE' FROM DUAL UNION ALL
    SELECT 19, 'MERGE', '(^|\W)MERGE\s+INTO' FROM DUAL UNION ALL
    SELECT 20, 'AUTONOMOUS_TRANSACTION', 'AUTONOMOUS_TRANSACTION' FROM DUAL UNION ALL
    SELECT 21, '%TYPE and %ROWTYPE', '%(ROW)?TYPE' FROM DUAL
)
SELECT p.construct AS Construct,
       SUM(CASE WHEN c.code_type = 'PACKAGE BODY'
                THEN REGEXP_COUNT(c.text, p.pattern, 1, 'i') ELSE 0 END) AS PackageBody,
       SUM(CASE WHEN c.code_type = 'TRIGGER'
                THEN REGEXP_COUNT(c.text, p.pattern, 1, 'i') ELSE 0 END) AS Triggers,
       SUM(CASE WHEN c.code_type = 'VIEW'
                THEN REGEXP_COUNT(c.text, p.pattern, 1, 'i') ELSE 0 END) AS Views
FROM patterns p
CROSS JOIN code c
GROUP BY p.sort_no, p.construct
ORDER BY p.sort_no;

/*
LOGIC EXPLANATION:
1. The scan finds text, not meaning. It shows where to look, and it cannot see
   that a sort depends on the position of NULL.
2. USER_SOURCE has one row per line, so a construct split over two lines is not
   found. For views the whole text is one value.
3. The pattern for loops knows the naming style of this package. On another
   system it has to be adjusted.
*/
