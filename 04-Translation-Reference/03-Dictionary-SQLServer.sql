/*
===============================================================================
FILE NAME:    03-Dictionary-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  The dictionary views. SQL Server side.
===============================================================================
1. GOAL:       Find the same information about the database itself.
2. TABLES:     sys. catalog views (read only).
3. LOGIC:      - Every topic has the same number in both files.
               - The results are compared in the README.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: Tables
PRINT '== 01 Tables';
SELECT COUNT(*) AS TableCount FROM sys.tables;
GO

-- STEP 2: Columns and types
PRINT '== 02 Columns and types';
SELECT c.name AS ColumnName, TYPE_NAME(c.user_type_id) AS DataType,
       IIF(c.is_nullable = 1, 'Y', 'N') AS IsOptional
FROM sys.columns c
WHERE c.object_id = OBJECT_ID('dbo.Stock')
ORDER BY c.column_id;
GO

-- STEP 3: Constraints
PRINT '== 03 Constraints';
SELECT o.type AS ConstraintType, COUNT(*) AS HowMany
FROM sys.objects o
WHERE o.type IN ('PK', 'UQ', 'F')
GROUP BY o.type
ORDER BY o.type;
GO

-- STEP 4: Source code
PRINT '== 04 Source code';
SELECT COUNT(*) AS ObjectsWithMerge
FROM sys.sql_modules m
WHERE m.definition LIKE '%MERGE INTO%';
GO

-- STEP 5: What depends on a table
PRINT '== 05 What depends on a table';
SELECT OBJECT_NAME(d.referencing_id) AS ObjectName, o.type_desc AS ObjectType
FROM sys.sql_expression_dependencies d
JOIN sys.objects o
    ON d.referencing_id = o.object_id
WHERE d.referenced_id = OBJECT_ID('dbo.Stock')
  AND o.type IN ('V', 'P', 'FN', 'TR')
ORDER BY ObjectName;
GO

-- STEP 6: Invalid objects
PRINT '== 06 Invalid objects';
SELECT COUNT(*) AS UnresolvedReferences
FROM sys.sql_expression_dependencies d
WHERE d.referenced_id IS NULL
  AND d.referenced_schema_name IS NOT NULL
  AND d.referenced_schema_name <> 'sys';
GO

/*
LOGIC EXPLANATION:
1. Oracle has three levels: USER_, ALL_ and DBA_. SQL Server has one set of views and shows what the login may see.
*/
