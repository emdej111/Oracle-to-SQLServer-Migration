/*
===============================================================================
FILE NAME:    02-Check-Target-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server, after the migration
DESCRIPTION:  One check per trap, on the migrated database.
===============================================================================
1. GOAL:       Find a trap that slipped through, or prove that it did not.
2. TABLES:     All tables and modules of WarehouseOps (read only).
3. LOGIC:      - The number of each step is the number of the trap in folder 06.
               - Most steps read only the catalog, so they are cheap enough for production.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: Values that are equal for SQL Server and have different lengths
PRINT '== 1 Lots that differ only by a space';
SELECT s.lot_number AS LotNumber, COUNT(DISTINCT DATALENGTH(s.lot_number)) AS Lengths, COUNT(*) AS StockRows
FROM dbo.Stock s
GROUP BY s.lot_number
HAVING COUNT(DISTINCT DATALENGTH(s.lot_number)) > 1
ORDER BY s.lot_number;
GO

-- STEP 2: Log entries without a text, by day
PRINT '== 2 Messages that are NULL';
SELECT COUNT(*) AS Messages, SUM(IIF(e.message IS NULL, 1, 0)) AS MessagesNull
FROM dbo.EventLog e;
GO

-- STEP 3: Code that joins or adds with + instead of CONCAT
PRINT '== 3 Modules with + next to an optional column';
SELECT DISTINCT OBJECT_NAME(m.object_id) AS ObjectName, c.name AS ColumnName
FROM sys.sql_modules m
JOIN sys.sql_expression_dependencies d
    ON d.referencing_id = m.object_id
JOIN sys.columns c
    ON c.object_id = d.referenced_id AND c.is_nullable = 1 AND c.is_computed = 0
WHERE m.definition LIKE '%+ [a-z].' + c.name + '%'
   OR m.definition LIKE '%.' + c.name + ' +%'
ORDER BY ObjectName;
GO

-- STEP 4: Unique indexes on optional columns without a filter
PRINT '== 4 Unique, optional and not filtered';
SELECT i.name AS IndexName, COUNT(*) AS Columns, SUM(IIF(c.is_nullable = 1, 1, 0)) AS OptionalColumns
FROM sys.indexes i
JOIN sys.index_columns ic ON i.object_id = ic.object_id AND i.index_id = ic.index_id
JOIN sys.columns c ON ic.object_id = c.object_id AND ic.column_id = c.column_id
JOIN sys.tables t ON i.object_id = t.object_id
WHERE i.is_unique = 1 AND i.has_filter = 0
GROUP BY i.name
HAVING SUM(IIF(c.is_nullable = 1, 1, 0)) > 0;
GO

-- STEP 5: Optional text columns that nothing protects against ''
PRINT '== 5 Optional text without a CHECK on its length';
SELECT OBJECT_NAME(c.object_id) AS TableName, c.name AS ColumnName
FROM sys.columns c
JOIN sys.tables t ON c.object_id = t.object_id
WHERE c.is_nullable = 1
  AND TYPE_NAME(c.user_type_id) IN ('varchar', 'nvarchar', 'char', 'nchar')
  AND NOT EXISTS (SELECT 1 FROM sys.check_constraints k
                  WHERE k.parent_object_id = c.object_id
                    AND k.definition LIKE '%datalength(_' + c.name + '_)%')
ORDER BY TableName, ColumnName;
GO

-- STEP 6: Procedures that can end the transaction of their caller
PRINT '== 6 Procedures with ROLLBACK';
SELECT OBJECT_NAME(m.object_id) AS ObjectName,
       IIF(m.definition LIKE '%XACT_ABORT ON%', 'yes', 'no') AS XactAbort
FROM sys.sql_modules m
WHERE m.definition LIKE '%ROLLBACK TRANSACTION%'
ORDER BY ObjectName;
GO

-- STEP 7: Sorting on an optional column, to be read one by one
PRINT '== 7 ORDER BY and the rule for NULL';
SELECT OBJECT_NAME(m.object_id) AS ObjectName,
       IIF(m.definition LIKE '%IS NULL THEN 1 ELSE 0 END%', 'yes', 'no') AS HasRuleForNull
FROM sys.sql_modules m
WHERE m.definition LIKE '%ORDER BY%'
ORDER BY ObjectName;
GO

-- STEP 8: Code columns with the usual collation
PRINT '== 8 Text columns by collation';
SELECT c.collation_name AS CollationName, COUNT(*) AS Columns
FROM sys.columns c
JOIN sys.tables t ON c.object_id = t.object_id
WHERE c.collation_name IS NOT NULL
GROUP BY c.collation_name
ORDER BY c.collation_name;
GO

-- STEP 9: Whole number columns in tables whose code contains a division
PRINT '== 9 Modules with a division';
SELECT OBJECT_NAME(m.object_id) AS ObjectName
FROM sys.sql_modules m
WHERE m.definition LIKE '%[a-z0-9)] / [a-z0-9(]%'
ORDER BY ObjectName;
GO

-- STEP 10: Columns that cannot hold a time
PRINT '== 10 Date columns by type';
SELECT TYPE_NAME(c.user_type_id) AS DataType, COUNT(*) AS Columns
FROM sys.columns c
JOIN sys.tables t ON c.object_id = t.object_id
WHERE TYPE_NAME(c.user_type_id) IN ('date', 'datetime', 'smalldatetime', 'datetime2')
GROUP BY TYPE_NAME(c.user_type_id);
GO

-- STEP 11: Who is connected with the wrong setting, and which code has it
PRINT '== 11 QUOTED_IDENTIFIER';
SELECT (SELECT COUNT(*) FROM sys.sql_modules m WHERE m.uses_quoted_identifier = 0) AS ModulesOff,
       (SELECT COUNT(*) FROM sys.dm_exec_sessions s
        WHERE s.is_user_process = 1 AND s.quoted_identifier = 0
          AND s.database_id = DB_ID()) AS SessionsOff;
GO

-- STEP 12: Several changes without a transaction
PRINT '== 12 Modules with several changes and no transaction';
SELECT q.ObjectName, q.Changes
FROM (SELECT OBJECT_NAME(m.object_id) AS ObjectName,
             (LEN(m.definition) - LEN(REPLACE(m.definition, 'INSERT INTO dbo.', ''))) / LEN('INSERT INTO dbo.')
             + (LEN(m.definition) - LEN(REPLACE(m.definition, 'UPDATE dbo.', ''))) / LEN('UPDATE dbo.')
             + (LEN(m.definition) - LEN(REPLACE(m.definition, 'DELETE FROM dbo.', ''))) / LEN('DELETE FROM dbo.') AS Changes
      FROM sys.sql_modules m
      WHERE m.definition NOT LIKE '%BEGIN TRAN%') q
WHERE q.Changes > 1
ORDER BY q.ObjectName;
GO

-- STEP 13: Do readers wait, and does code read uncommitted data?
PRINT '== 13 Row versions and NOLOCK';
SELECT d.is_read_committed_snapshot_on AS ReadsRowVersions,
       (SELECT COUNT(*) FROM sys.sql_modules m
        WHERE m.definition LIKE '%NOLOCK%' OR m.definition LIKE '%READ UNCOMMITTED%') AS ModulesWithNolock
FROM sys.databases d
WHERE d.database_id = DB_ID();
GO

/*
LOGIC EXPLANATION:
1. Steps 1 and 2 use names of this schema, the other steps work on every database.
2. LIKE on the text of a module is a rough search. It says where to read, not what is wrong.
3. A comment in the code can be found as well as a statement.
*/
