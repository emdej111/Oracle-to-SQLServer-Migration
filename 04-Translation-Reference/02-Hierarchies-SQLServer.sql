/*
===============================================================================
FILE NAME:    02-Hierarchies-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  CONNECT BY and the recursive CTE. SQL Server side.
===============================================================================
1. GOAL:       Translate the way of thinking, not only the syntax.
2. TABLES:     dbo.Locations, dbo.Stock (read only).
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

-- STEP 1: From the root down
PRINT '== 01 From the root down';
WITH Tree AS (
    SELECT t.location_id, t.location_code, t.location_type, 1 AS TreeLevel,
           CAST('/' + t.location_code AS VARCHAR(4000)) AS TreePath,
           CAST('0001' AS VARCHAR(400)) AS SortKey
    FROM dbo.Locations t
    WHERE t.parent_location_id IS NULL

    UNION ALL

    SELECT c.location_id, c.location_code, c.location_type, p.TreeLevel + 1,
           CAST(p.TreePath + '/' + c.location_code AS VARCHAR(4000)),
           CAST(p.SortKey + FORMAT(ROW_NUMBER() OVER (PARTITION BY c.parent_location_id
                                                      ORDER BY c.location_code), '0000')
                AS VARCHAR(400))
    FROM dbo.Locations c
    JOIN Tree p
        ON c.parent_location_id = p.location_id
)
SELECT t.location_code AS LocationCode,
       t.TreeLevel,
       t.TreePath,
       IIF(EXISTS (SELECT 1 FROM dbo.Locations c
                   WHERE c.parent_location_id = t.location_id), 0, 1) AS IsLeaf
FROM Tree t
WHERE t.location_type IN ('WAREHOUSE', 'ZONE')
   OR t.location_code = 'WH1-A-01'
ORDER BY t.SortKey;
GO

-- STEP 2: From a bin up to the root
PRINT '== 02 From a bin up to the root';
WITH Ancestors AS (
    SELECT t.location_code, t.location_type, t.parent_location_id, 1 AS StepNo
    FROM dbo.Locations t
    WHERE t.location_code = 'WH1-B-03-007'

    UNION ALL

    SELECT p.location_code, p.location_type, p.parent_location_id, a.StepNo + 1
    FROM dbo.Locations p
    JOIN Ancestors a
        ON p.location_id = a.parent_location_id
)
SELECT a.StepNo, a.location_code AS LocationCode, a.location_type AS LocationType
FROM Ancestors a
ORDER BY a.StepNo;
GO

-- STEP 3: Totals per branch
PRINT '== 03 Totals per branch';
WITH Branch AS (
    SELECT t.location_id, t.location_code AS zone_code
    FROM dbo.Locations t
    WHERE t.location_type = 'ZONE'

    UNION ALL

    SELECT c.location_id, b.zone_code -- carried along unchanged, that is CONNECT_BY_ROOT
    FROM dbo.Locations c
    JOIN Branch b
        ON c.parent_location_id = b.location_id
)
SELECT b.zone_code AS ZoneCode, SUM(s.quantity) AS Quantity, COUNT(*) AS StockRows
FROM Branch b
JOIN dbo.Stock s
    ON s.location_id = b.location_id
GROUP BY b.zone_code
ORDER BY b.zone_code;
GO

-- STEP 4: A circle in the data
PRINT '== 04 A circle in the data';
BEGIN TRY
    DECLARE @Rows INT;
    WITH Links AS (SELECT v.id, v.parent_id FROM (VALUES (1, 3), (2, 1), (3, 2)) v (id, parent_id)),
    Tree AS (
        SELECT l.id FROM Links l WHERE l.id = 1
        UNION ALL
        SELECT l.id FROM Links l JOIN Tree t ON l.parent_id = t.id
    )
    SELECT @Rows = COUNT(*) FROM Tree;
END TRY
BEGIN CATCH
    SELECT CONCAT('Msg ', ERROR_NUMBER(), ': ', ERROR_MESSAGE()) AS ErrorText;
END CATCH;
GO

-- STEP 5: A circle, stopped by hand
PRINT '== 05 A circle, stopped by hand';
WITH Links AS (SELECT v.id, v.parent_id FROM (VALUES (1, 3), (2, 1), (3, 2)) v (id, parent_id)),
Tree AS (
    SELECT l.id, 1 AS TreeLevel, CAST(CONCAT('/', l.id, '/') AS VARCHAR(400)) AS Visited
    FROM Links l
    WHERE l.id = 1

    UNION ALL

    SELECT l.id, t.TreeLevel + 1, CAST(CONCAT(t.Visited, l.id, '/') AS VARCHAR(400))
    FROM Links l
    JOIN Tree t
        ON l.parent_id = t.id
    WHERE t.Visited NOT LIKE CONCAT('%/', l.id, '/%')
)
SELECT t.id AS Id, t.TreeLevel,
       IIF(EXISTS (SELECT 1 FROM Links l
                   WHERE l.parent_id = t.id
                     AND t.Visited LIKE CONCAT('%/', l.id, '/%')), 1, 0) AS ClosesCircle
FROM Tree t
ORDER BY t.TreeLevel;
GO

-- STEP 6: Generating rows
PRINT '== 06 Generating rows';
SELECT g.value AS DayNo,
       CONVERT(CHAR(10), DATEADD(DAY, g.value, CAST('2026-03-01' AS DATE)), 120) AS CalendarDay
FROM GENERATE_SERIES(1, 3) g
ORDER BY g.value;
GO

/*
LOGIC EXPLANATION:
1. CONNECT BY describes a relation between a row and its parent. The database walks.
2. A recursive CTE describes one step. The first part gives the starting rows, the second part finds the next generation until none is left.
3. Everything Oracle gives ready made (LEVEL, path, root, circle) is carried along as a column.
*/
