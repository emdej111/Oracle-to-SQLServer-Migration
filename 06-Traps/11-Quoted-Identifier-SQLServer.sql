/*
===============================================================================
FILE NAME:    11-Quoted-Identifier-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  A setting of the connection that decides whether an UPDATE works.
===============================================================================
1. GOAL:       Show the behaviour of SQL Server on the same data.
2. TABLES:     dbo.ShippingOrders, dbo.Stock, dbo.Locations.
3. LOGIC:      - The numbered results have the same number in the other file.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: An indexed view for the demonstration, dropped at the end
DROP VIEW IF EXISTS dbo.vw_DemoIndexed;
GO
CREATE VIEW dbo.vw_DemoIndexed WITH SCHEMABINDING AS
SELECT l.location_type, COUNT_BIG(*) AS Locations
FROM dbo.Locations l
GROUP BY l.location_type;
GO
CREATE UNIQUE CLUSTERED INDEX ux_DemoIndexed ON dbo.vw_DemoIndexed (location_type);
GO

-- STEP 2: The setting as sqlcmd has it, unless it is started with -I
SET QUOTED_IDENTIFIER OFF;
GO

PRINT '== 1 Three updates that change nothing, with the setting OFF';
CREATE TABLE #Result (UpdatedTable VARCHAR(40), Reason VARCHAR(40), ErrorNumber INT);

BEGIN TRY
    EXEC ('UPDATE dbo.ShippingOrders SET priority = priority WHERE order_id = 1;');
    INSERT INTO #Result VALUES ('ShippingOrders', 'filtered index', 0);
END TRY
BEGIN CATCH
    INSERT INTO #Result VALUES ('ShippingOrders', 'filtered index', ERROR_NUMBER());
END CATCH;

BEGIN TRY
    EXEC ('UPDATE dbo.Stock SET quantity = quantity WHERE stock_id = 1;');
    INSERT INTO #Result VALUES ('Stock', 'index on a computed column', 0);
END TRY
BEGIN CATCH
    INSERT INTO #Result VALUES ('Stock', 'index on a computed column', ERROR_NUMBER());
END CATCH;

BEGIN TRY
    EXEC ('UPDATE dbo.Locations SET location_type = location_type WHERE location_id = 1;');
    INSERT INTO #Result VALUES ('Locations', 'indexed view', 0);
END TRY
BEGIN CATCH
    INSERT INTO #Result VALUES ('Locations', 'indexed view', ERROR_NUMBER());
END CATCH;

SELECT r.UpdatedTable, r.Reason, r.ErrorNumber FROM #Result r;
GO

-- STEP 3: A procedure remembers the setting of the moment when it was created
CREATE OR ALTER PROCEDURE dbo.usp_DemoSetting
AS
    UPDATE dbo.ShippingOrders SET priority = priority WHERE order_id = 1;
GO

SET QUOTED_IDENTIFIER ON;
GO

PRINT '== 2 The procedure, called by a session with the setting ON';
BEGIN TRY
    EXEC dbo.usp_DemoSetting;
    SELECT 0 AS ErrorNumber, 'works' AS Result;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS ErrorNumber, 'the setting of the procedure counts' AS Result;
END CATCH;

PRINT '== 3 How such a procedure is found';
SELECT OBJECT_NAME(m.object_id) AS ObjectName, m.uses_quoted_identifier AS QuotedIdentifier
FROM sys.sql_modules m
WHERE m.uses_quoted_identifier = 0;
GO

DROP PROCEDURE dbo.usp_DemoSetting;
DROP VIEW dbo.vw_DemoIndexed;
GO

/*
LOGIC EXPLANATION:
1. This is a difference of the environment and not of the language. The same statement works in one tool and fails in another.
2. sqlcmd starts with the setting OFF, SQL Server Management Studio with ON.
3. Filtered indexes, indexed views and indexes on computed columns all need ON, not only to create them but also to change their tables.
4. An UPDATE of a column that the indexed view does not use went through in a test. The error can therefore appear only in some statements.
*/
