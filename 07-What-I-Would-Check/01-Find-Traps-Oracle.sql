/*
===============================================================================
FILE NAME:    01-Find-Traps-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle, before the migration
DESCRIPTION:  One search per trap, for a schema that nobody knows yet.
===============================================================================
1. GOAL:       Know before the migration which traps are waiting, and where.
2. TABLES:     All tables and all stored code of the user (read only).
3. LOGIC:      - The number of each step is the number of the trap in folder 06.
               - Columns are found through the dictionary, so no name of this schema is written here.
               - Traps in the data are counted, traps in the code are listed with their line.
===============================================================================
*/

SET FEEDBACK OFF
SET SERVEROUTPUT ON
SET MARKUP CSV ON DELIMITER '|' QUOTE OFF
SET NULL NULL

-- STEP 1: Text that ends with a space
PROMPT == 1 Space at the end
DECLARE
    v_count  NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('ColumnName|RowsFound');
    FOR r IN (SELECT c.table_name, c.column_name
              FROM user_tab_columns c, user_tables t
              WHERE c.table_name = t.table_name AND t.temporary = 'N'
                AND c.data_type IN ('VARCHAR2', 'CHAR')
              ORDER BY c.table_name, c.column_id) LOOP
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ' || r.table_name || ' x WHERE x.' || r.column_name || ' LIKE ''% ''' INTO v_count;
        IF v_count > 0 THEN
            DBMS_OUTPUT.PUT_LINE(r.table_name || '.' || r.column_name || '|' || v_count);
        END IF;
    END LOOP;
END;
/

-- STEP 2: An optional column directly next to || in stored code
PROMPT == 2 Optional text joined with ||
WITH code AS (
    SELECT s.name, s.line, REGEXP_REPLACE(s.text, '--.*$', '', 1, 0, 'm') AS text
    FROM user_source s
    WHERE s.type NOT IN ('PACKAGE')
    UNION ALL
    SELECT v.view_name, 0, v.text_vc
    FROM user_views v
),
optional AS (
    SELECT DISTINCT c.column_name
    FROM user_tab_columns c
    WHERE c.nullable = 'Y' AND c.data_type IN ('VARCHAR2', 'CHAR')
)
SELECT c.name AS ObjectName, c.line AS LineNo, o.column_name AS ColumnName
FROM code c
JOIN optional o
    ON REGEXP_LIKE(c.text, '\|\|\s*(\w+\.)?' || o.column_name || '(\W|$)', 'i')
    OR REGEXP_LIKE(c.text, '(\W)' || o.column_name || '\s*\|\|', 'i')
WHERE c.name NOT LIKE 'VW\_MIGRATION%' ESCAPE '\'
ORDER BY c.name, c.line;

-- STEP 3: The same for optional numbers
PROMPT == 3 Optional number joined with ||
WITH code AS (
    SELECT s.name, s.line, REGEXP_REPLACE(s.text, '--.*$', '', 1, 0, 'm') AS text
    FROM user_source s
    WHERE s.type NOT IN ('PACKAGE')
    UNION ALL
    SELECT v.view_name, 0, v.text_vc
    FROM user_views v
),
optional AS (
    SELECT DISTINCT c.column_name
    FROM user_tab_columns c
    WHERE c.nullable = 'Y' AND c.data_type = 'NUMBER'
)
SELECT c.name AS ObjectName, c.line AS LineNo, o.column_name AS ColumnName
FROM code c
JOIN optional o
    ON REGEXP_LIKE(c.text, '\|\|\s*(\w+\.)?' || o.column_name || '(\W|$)', 'i')
    OR REGEXP_LIKE(c.text, '(\W)' || o.column_name || '\s*\|\|', 'i')
ORDER BY c.name, c.line;

-- STEP 4: Unique constraints with more than one row that is NULL in every column
PROMPT == 4 Unique and more than one NULL
DECLARE
    v_count  NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('ConstraintName|NullRows');
    FOR r IN (SELECT k.constraint_name, k.table_name,
                     LISTAGG('x.' || kc.column_name || ' IS NULL', ' AND ')
                         WITHIN GROUP (ORDER BY kc.position) AS all_null
              FROM user_constraints k, user_cons_columns kc
              WHERE k.constraint_name = kc.constraint_name AND k.constraint_type = 'U'
              GROUP BY k.constraint_name, k.table_name) LOOP
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ' || r.table_name || ' x WHERE ' || r.all_null INTO v_count;
        IF v_count > 1 THEN
            DBMS_OUTPUT.PUT_LINE(r.constraint_name || '|' || v_count);
        END IF;
    END LOOP;
END;
/

-- STEP 5: Optional text columns, each of them can receive '' after the migration
PROMPT == 5 Text columns with NULL
DECLARE
    v_count  NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('ColumnName|NullRows');
    FOR r IN (SELECT c.table_name, c.column_name
              FROM user_tab_columns c, user_tables t
              WHERE c.table_name = t.table_name AND t.temporary = 'N'
                AND c.data_type IN ('VARCHAR2', 'CHAR')
              ORDER BY c.table_name, c.column_id) LOOP
        EXECUTE IMMEDIATE 'SELECT COUNT(*) - COUNT(x.' || r.column_name || ') FROM ' || r.table_name || ' x' INTO v_count;
        IF v_count > 0 THEN
            DBMS_OUTPUT.PUT_LINE(r.table_name || '.' || r.column_name || '|' || v_count);
        END IF;
    END LOOP;
END;
/

-- STEP 6: Code that catches errors, and code that ends transactions
PROMPT == 6 Error handling and transactions
SELECT s.name AS ObjectName,
       SUM(REGEXP_COUNT(s.text, 'WHEN\s+OTHERS', 1, 'i')) AS WhenOthers,
       SUM(REGEXP_COUNT(s.text, '(^|\W)RAISE\s*;', 1, 'i')) AS RaisedAgain,
       SUM(REGEXP_COUNT(s.text, '(^|\W)(COMMIT|ROLLBACK|SAVEPOINT)(\W|$)', 1, 'i')) AS TransactionEnds,
       SUM(REGEXP_COUNT(s.text, 'AUTONOMOUS_TRANSACTION', 1, 'i')) AS Autonomous
FROM (SELECT u.name, REGEXP_REPLACE(u.text, '--.*$', '', 1, 0, 'm') AS text FROM user_source u) s
GROUP BY s.name
HAVING SUM(REGEXP_COUNT(s.text, 'WHEN\s+OTHERS|COMMIT|ROLLBACK|AUTONOMOUS', 1, 'i')) > 0
ORDER BY s.name;

-- STEP 7: A sort by an optional column without NULLS FIRST or NULLS LAST
PROMPT == 7 Sort by an optional column
WITH code AS (
    SELECT s.name, s.line, REGEXP_REPLACE(s.text, '--.*$', '', 1, 0, 'm') AS text
    FROM user_source s
    WHERE s.type NOT IN ('PACKAGE')
    UNION ALL
    SELECT v.view_name, 0, v.text_vc
    FROM user_views v
),
optional AS (
    SELECT DISTINCT c.column_name FROM user_tab_columns c WHERE c.nullable = 'Y'
)
SELECT c.name AS ObjectName, c.line AS LineNo, o.column_name AS ColumnName
FROM code c
JOIN optional o
    ON REGEXP_LIKE(c.text, 'ORDER\s+BY[^)]*\W' || o.column_name || '(\W|$)', 'i')
WHERE NOT REGEXP_LIKE(c.text, 'NULLS\s+(FIRST|LAST)', 'i')
ORDER BY c.name, c.line;

-- STEP 8: Values that differ only in case
PROMPT == 8 Case twins
DECLARE
    v_count  NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('ColumnName|Twins');
    FOR r IN (SELECT c.table_name, c.column_name
              FROM user_tab_columns c, user_tables t
              WHERE c.table_name = t.table_name AND t.temporary = 'N'
                AND c.data_type IN ('VARCHAR2', 'CHAR')
              ORDER BY c.table_name, c.column_id) LOOP
        EXECUTE IMMEDIATE 'SELECT COUNT(DISTINCT x.' || r.column_name || ') - COUNT(DISTINCT UPPER(x.' || r.column_name || ')) FROM ' || r.table_name || ' x' INTO v_count;
        IF v_count > 0 THEN
            DBMS_OUTPUT.PUT_LINE(r.table_name || '.' || r.column_name || '|' || v_count);
        END IF;
    END LOOP;
END;
/

-- STEP 9: Divisions in stored code
PROMPT == 9 Divisions
WITH code AS (
    SELECT s.name, s.line, REGEXP_REPLACE(s.text, '--.*$', '', 1, 0, 'm') AS text
    FROM user_source s
    WHERE s.type NOT IN ('PACKAGE')
    UNION ALL
    SELECT v.view_name, 0, v.text_vc
    FROM user_views v
),
hits AS (
    SELECT c.name, c.line, REGEXP_SUBSTR(c.text, '[A-Za-z0-9_.)]+\s*/\s*[A-Za-z0-9_(.]+') AS division
    FROM code c
)
SELECT h.name AS ObjectName, h.line AS LineNo, h.division AS Division
FROM hits h
WHERE h.division IS NOT NULL
ORDER BY h.name, h.line;

-- STEP 10: DATE columns that hold a time
PROMPT == 10 Dates with a time
DECLARE
    v_count  NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('ColumnName|RowsWithTime');
    FOR r IN (SELECT c.table_name, c.column_name
              FROM user_tab_columns c, user_tables t
              WHERE c.table_name = t.table_name AND t.temporary = 'N'
                AND c.data_type IN ('DATE')
              ORDER BY c.table_name, c.column_id) LOOP
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ' || r.table_name || ' x WHERE x.' || r.column_name || ' <> TRUNC(x.' || r.column_name || ')' INTO v_count;
        IF v_count > 0 THEN
            DBMS_OUTPUT.PUT_LINE(r.table_name || '.' || r.column_name || '|' || v_count);
        END IF;
    END LOOP;
END;
/

-- STEP 11: What will need QUOTED_IDENTIFIER ON in the target
PROMPT == 11 Candidates for special indexes
SELECT 'Unique constraint on optional columns' AS Candidate, COUNT(*) AS HowMany
FROM (SELECT k.constraint_name
      FROM user_constraints k, user_cons_columns kc, user_tab_columns c
      WHERE k.constraint_name = kc.constraint_name AND k.constraint_type = 'U'
        AND c.table_name = kc.table_name AND c.column_name = kc.column_name
      GROUP BY k.constraint_name
      HAVING MIN(c.nullable) = 'Y')
UNION ALL
SELECT 'Function based index', COUNT(DISTINCT x.index_name) FROM user_ind_expressions x
UNION ALL
SELECT 'Materialized view', COUNT(*) FROM user_mviews;

-- STEP 12: Code that changes data and leaves the COMMIT to its caller
PROMPT == 12 Changes and commits per object
SELECT s.name AS ObjectName,
       SUM(REGEXP_COUNT(s.text, '^\s*(INSERT\s+INTO|UPDATE\s+\w|DELETE\s+FROM|MERGE\s+INTO)', 1, 'i')) AS Changes,
       SUM(REGEXP_COUNT(s.text, '^\s*COMMIT\s*;', 1, 'i')) AS Commits
FROM user_source s
GROUP BY s.name
HAVING SUM(REGEXP_COUNT(s.text, '^\s*(INSERT\s+INTO|UPDATE\s+\w|DELETE\s+FROM|MERGE\s+INTO)', 1, 'i')) > 0
ORDER BY s.name;

-- STEP 13: Code that already knows about simultaneous access
PROMPT == 13 Explicit locks
SELECT s.name AS ObjectName, s.line AS LineNo, TRIM(REPLACE(s.text, CHR(10))) AS LockText
FROM user_source s
WHERE REGEXP_LIKE(s.text, 'FOR\s+UPDATE|LOCK\s+TABLE|SERIALIZABLE', 'i')
ORDER BY s.name, s.line;

/*
LOGIC EXPLANATION:
1. Every step reads whole tables. On a large system it belongs on a copy or outside working hours.
2. A search in the code finds only what is stored in the database. Queries inside an application have to be searched there, with the same patterns.
3. USER_SOURCE has one row per line, so an ORDER BY whose column stands on the next line is missed. For views line 0 means the whole view.
4. No result means that the search found nothing, not that the trap is absent.
*/
