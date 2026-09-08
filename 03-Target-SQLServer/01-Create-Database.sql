/*
===============================================================================
FILE NAME:    01-Create-Database.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
TRANSLATES:   Nothing, the Oracle container already had a database.
DESCRIPTION:  The database WarehouseOps with row versioning.
===============================================================================
1. GOAL:       Create the target database without touching any other.
2. TABLES:     None.
3. LOGIC:      - Create the database only if it is missing.
               - Turn on READ_COMMITTED_SNAPSHOT, to read as Oracle does.
               - Create the schema that replaces the package.
===============================================================================
*/

USE master;
GO

SET NOCOUNT ON;
GO

-- STEP 1: Create the database, an existing one is left as it is
IF DB_ID('WarehouseOps') IS NULL
    CREATE DATABASE WarehouseOps;
GO

-- STEP 2: Readers see the last committed version of a row, as in Oracle
-- Without this setting a report would wait for every open update.
IF EXISTS (SELECT 1 FROM sys.databases d
           WHERE d.name = 'WarehouseOps' AND d.is_read_committed_snapshot_on = 0)
    ALTER DATABASE WarehouseOps SET READ_COMMITTED_SNAPSHOT ON WITH ROLLBACK IMMEDIATE;
GO

USE WarehouseOps;
GO

-- STEP 3: The schema takes the place of the package PKG_WAREHOUSE
IF SCHEMA_ID('warehouse') IS NULL
    EXEC ('CREATE SCHEMA warehouse AUTHORIZATION dbo;');
GO

-- STEP 4: Check the result
SELECT d.name AS DatabaseName,
       d.collation_name AS CollationName,
       d.is_read_committed_snapshot_on AS ReadsRowVersions
FROM sys.databases d
WHERE d.name = 'WarehouseOps';
GO

/*
LOGIC EXPLANATION:
1. The collation of the database stays at the default of the server. A binary
   collation would also apply to the names of tables and columns, so dbo.items
   and dbo.Items would become two different names.
2. The columns that must be compared exactly get their own collation in the
   next file.
3. WITH ROLLBACK IMMEDIATE ends open transactions, but only in this database.
*/
