/*
===============================================================================
FILE NAME:    02-Data-Profile.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
DESCRIPTION:  Measures what the columns really contain.
===============================================================================
1. GOAL:       Choose target data types from the data, because the schema does not say enough.
2. TABLES:     All seven permanent tables (read only).
3. LOGIC:      - Loop over the columns in the dictionary and measure each one.
               - Numbers: digits before and after the decimal point.
               - Dates: how many values have a time.
               - Text: spaces at the end, letters outside ASCII, differences only in case.
===============================================================================
*/

SET SERVEROUTPUT ON
SET FEEDBACK OFF

-- STEP 1: Numbers, dates and text, column by column
DECLARE
    v_a  NUMBER;
    v_b  NUMBER;
    v_c  NUMBER;
    v_d  NUMBER;

    PROCEDURE print_header(p_text IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) || p_text);
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 95, '-'));
    END print_header;
BEGIN
    print_header(RPAD('NUMBER COLUMN', 40) || LPAD('DIGITS BEFORE', 15) || LPAD('DECIMALS', 12)
                 || LPAD('NULLS', 10));
    FOR r IN (SELECT c.table_name, c.column_name
              FROM user_tab_columns c, user_tables t
              WHERE c.table_name = t.table_name
                AND t.temporary = 'N' AND c.data_type = 'NUMBER'
              ORDER BY c.table_name, c.column_id) LOOP
        -- TM9 writes the shortest exact form, without spaces and without zeros
        EXECUTE IMMEDIATE
            'SELECT MAX(LENGTH(TRUNC(ABS(x.v)))),
                    MAX(CASE WHEN x.v <> TRUNC(x.v)
                             THEN LENGTH(TO_CHAR(ABS(x.v), ''TM9''))
                                  - INSTR(TO_CHAR(ABS(x.v), ''TM9''), ''.'') ELSE 0 END),
                    COUNT(*) - COUNT(x.v)
             FROM (SELECT ' || r.column_name || ' AS v FROM ' || r.table_name || ') x'
            INTO v_a, v_b, v_c;
        DBMS_OUTPUT.PUT_LINE(RPAD(r.table_name || '.' || r.column_name, 40)
                             || LPAD(v_a, 15) || LPAD(v_b, 12) || LPAD(v_c, 10));
    END LOOP;

    print_header(RPAD('DATE COLUMN', 40) || LPAD('WITH TIME', 15) || LPAD('MIDNIGHT', 12)
                 || LPAD('NULLS', 10));
    FOR r IN (SELECT c.table_name, c.column_name
              FROM user_tab_columns c, user_tables t
              WHERE c.table_name = t.table_name
                AND t.temporary = 'N' AND c.data_type = 'DATE'
              ORDER BY c.table_name, c.column_id) LOOP
        EXECUTE IMMEDIATE
            'SELECT NVL(SUM(CASE WHEN x.v <> TRUNC(x.v) THEN 1 END), 0),
                    NVL(SUM(CASE WHEN x.v = TRUNC(x.v) THEN 1 END), 0),
                    COUNT(*) - COUNT(x.v)
             FROM (SELECT ' || r.column_name || ' AS v FROM ' || r.table_name || ') x'
            INTO v_a, v_b, v_c;
        DBMS_OUTPUT.PUT_LINE(RPAD(r.table_name || '.' || r.column_name, 40)
                             || LPAD(v_a, 15) || LPAD(v_b, 12) || LPAD(v_c, 10));
    END LOOP;

    print_header(RPAD('TEXT COLUMN', 40) || LPAD('SPACE AT END', 15) || LPAD('NOT ASCII', 12)
                 || LPAD('NULLS', 10) || LPAD('CASE TWINS', 14));
    FOR r IN (SELECT c.table_name, c.column_name
              FROM user_tab_columns c, user_tables t
              WHERE c.table_name = t.table_name
                AND t.temporary = 'N' AND c.data_type IN ('VARCHAR2', 'CHAR')
              ORDER BY c.table_name, c.column_id) LOOP
        EXECUTE IMMEDIATE
            'SELECT NVL(SUM(CASE WHEN x.v LIKE ''% '' THEN 1 END), 0),
                    NVL(SUM(CASE WHEN LENGTHB(x.v) <> LENGTH(x.v) THEN 1 END), 0),
                    COUNT(*) - COUNT(x.v),
                    COUNT(DISTINCT x.v) - COUNT(DISTINCT UPPER(x.v))
             FROM (SELECT ' || r.column_name || ' AS v FROM ' || r.table_name || ') x'
            INTO v_a, v_b, v_c, v_d;
        DBMS_OUTPUT.PUT_LINE(RPAD(r.table_name || '.' || r.column_name, 40)
                             || LPAD(v_a, 15) || LPAD(v_b, 12) || LPAD(v_c, 10) || LPAD(v_d, 14));
    END LOOP;
END;
/

-- STEP 2: Unique constraints on one optional column
-- Oracle allows many NULL values there, SQL Server only one, so the load would fail.
COLUMN ConstraintName FORMAT A30
COLUMN ColumnName FORMAT A40
SELECT k.constraint_name AS ConstraintName,
       MAX(kc.table_name || '.' || kc.column_name) AS ColumnName
FROM user_constraints k, user_cons_columns kc, user_tab_columns c
WHERE k.constraint_name = kc.constraint_name
  AND kc.table_name = c.table_name
  AND kc.column_name = c.column_name
  AND k.constraint_type = 'U'
GROUP BY k.constraint_name
HAVING COUNT(*) = 1 AND MAX(c.nullable) = 'Y';

/*
LOGIC EXPLANATION:
1. A profile shows what is in the data today, not what the application may write
   tomorrow. The type chosen from it still needs a confirmation from the owner
   of the data.
2. CASE TWINS counts values that differ only in upper and lower case. SQL Server
   treats them as equal with its usual collation.
3. The names in the dynamic SQL come from the dictionary and not from a user,
   so nothing foreign can be injected.
*/
