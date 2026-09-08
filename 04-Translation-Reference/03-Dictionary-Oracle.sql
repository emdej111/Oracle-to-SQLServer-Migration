/*
===============================================================================
FILE NAME:    03-Dictionary-Oracle.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      Oracle
DESCRIPTION:  The dictionary views. Oracle side.
===============================================================================
1. GOAL:       Find the same information about the database itself.
2. TABLES:     USER_ dictionary views (read only).
3. LOGIC:      - Every topic has the same number in both files.
               - The results are compared in the README.
===============================================================================
*/

SET FEEDBACK OFF
SET SERVEROUTPUT ON
SET MARKUP CSV ON DELIMITER '|' QUOTE OFF
SET NULL NULL

-- STEP 1: Tables
PROMPT == 01 Tables
SELECT COUNT(*) AS TableCount FROM user_tables;

-- STEP 2: Columns and types
PROMPT == 02 Columns and types
SELECT c.column_name AS ColumnName, c.data_type AS DataType, c.nullable AS IsOptional
FROM user_tab_columns c
WHERE c.table_name = 'STOCK'
ORDER BY c.column_id;

-- STEP 3: Constraints
PROMPT == 03 Constraints
SELECT k.constraint_type AS ConstraintType, COUNT(*) AS HowMany
FROM user_constraints k
WHERE k.constraint_type <> 'C'
GROUP BY k.constraint_type
ORDER BY k.constraint_type;

-- STEP 4: Source code
PROMPT == 04 Source code
SELECT COUNT(DISTINCT s.name) AS ObjectsWithMerge
FROM user_source s
WHERE REGEXP_LIKE(s.text, '^\s*MERGE\s+INTO', 'i');

-- STEP 5: What depends on a table
PROMPT == 05 What depends on a table
SELECT d.name AS ObjectName, d.type AS ObjectType
FROM user_dependencies d
WHERE d.referenced_name = 'STOCK'
ORDER BY d.name, d.type;

-- STEP 6: Invalid objects
PROMPT == 06 Invalid objects
SELECT COUNT(*) AS InvalidObjects
FROM user_objects o
WHERE o.status = 'INVALID';

/*
LOGIC EXPLANATION:
1. Oracle has three levels: USER_, ALL_ and DBA_. SQL Server has one set of views and shows what the login may see.
*/
