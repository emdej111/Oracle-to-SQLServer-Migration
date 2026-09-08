/*
===============================================================================
FILE NAME:    08-Restart-Sequences.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
TRANSLATES:   The current values of the sequences of 01-Source-Oracle/01-Create-Schema.sql.
DESCRIPTION:  Moves every sequence behind the loaded keys.
===============================================================================
1. GOAL:       Make sure that the first new row does not collide with a loaded one.
2. TABLES:     All seven tables.
3. LOGIC:      - Read the highest key of every table.
               - Restart the sequence at the next number.
               - Prove it: no sequence may stand inside the loaded keys.
===============================================================================
*/

USE WarehouseOps;
GO

-- The filtered index on tracking_number needs these two settings
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: RESTART WITH accepts only a constant, so the statement is built as text
DECLARE @Sql NVARCHAR(MAX) = N'';

SELECT @Sql = @Sql + N'ALTER SEQUENCE dbo.' + QUOTENAME(k.SequenceName)
                   + N' RESTART WITH ' + CAST(k.MaxKey + 1 AS NVARCHAR(20)) + N';'
FROM (SELECT 'SeqLocations' AS SequenceName, MAX(t.location_id) AS MaxKey FROM dbo.Locations t UNION ALL
      SELECT 'SeqItems', MAX(t.item_id) FROM dbo.Items t UNION ALL
      SELECT 'SeqStock', MAX(t.stock_id) FROM dbo.Stock t UNION ALL
      SELECT 'SeqShippingOrders', MAX(t.order_id) FROM dbo.ShippingOrders t UNION ALL
      SELECT 'SeqOrderLines', MAX(t.order_line_id) FROM dbo.OrderLines t UNION ALL
      SELECT 'SeqPickTasks', MAX(t.pick_task_id) FROM dbo.PickTasks t UNION ALL
      SELECT 'SeqEventLog', MAX(t.event_id) FROM dbo.EventLog t) k
WHERE k.MaxKey IS NOT NULL;

EXEC sys.sp_executesql @Sql;
GO

-- STEP 2: Rows and next key per table
SELECT s.name AS SequenceName, CAST(s.current_value AS INT) AS NextKey
FROM sys.sequences s
ORDER BY s.name;

SELECT t.name AS TableName, SUM(p.rows) AS RowsLoaded
FROM sys.tables t
JOIN sys.partitions p
    ON t.object_id = p.object_id
WHERE p.index_id IN (0, 1)
GROUP BY t.name
ORDER BY t.name;
GO

/*
LOGIC EXPLANATION:
1. This step is easy to forget, because the load itself succeeds without it. The
   error would come with the first new order, as a duplicate key.
2. In Oracle the sequence may be further ahead than the highest key. The new keys
   can therefore differ from the ones Oracle would have given. Nothing may
   depend on the value of a key.
*/
