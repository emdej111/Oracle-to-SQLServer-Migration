/*
===============================================================================
FILE NAME:    03-Table-Hashes-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  SHA-256 over every row of every table.
===============================================================================
1. GOAL:       Prove that the loaded rows are equal, column by column.
2. TABLES:     All seven tables (read only).
3. LOGIC:      - Write every row in the format of round 9.
               - Compare the hash of every row, and one number per table.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: One hash per row
SELECT CONCAT('H1|LOCATIONS|', t.location_id, '|', CONVERT(CHAR(64), HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.location_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(t.location_code COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(CAST(t.parent_location_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(t.location_type COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.is_active COLLATE DATABASE_DEFAULT, '<NULL>'), '|') COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS VARCHAR(8000))), 2))
FROM dbo.Locations t;
GO

SELECT CONCAT('H1|ITEMS|', t.item_id, '|', CONVERT(CHAR(64), HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.item_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(t.item_code COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.description, '<NULL>')
       , '|', ISNULL(CAST(CAST(t.unit_weight AS DECIMAL(19, 3)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(CAST(t.unit_price AS DECIMAL(19, 2)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.pack_size AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CONVERT(VARCHAR(19), t.created_date, 120), '<NULL>'), '|') COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS VARCHAR(8000))), 2))
FROM dbo.Items t;
GO

SELECT CONCAT('H1|STOCK|', t.stock_id, '|', CONVERT(CHAR(64), HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.stock_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.item_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.location_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(CAST(t.quantity AS DECIMAL(19, 3)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CONVERT(VARCHAR(19), t.last_count_date, 120), '<NULL>')
       , '|', ISNULL(t.lot_number COLLATE DATABASE_DEFAULT, '<NULL>'), '|') COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS VARCHAR(8000))), 2))
FROM dbo.Stock t;
GO

SELECT CONCAT('H1|SHIPPING_ORDERS|', t.order_id, '|', CONVERT(CHAR(64), HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.order_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(t.order_number COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.customer_ref COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.status COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(CAST(t.priority AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CONVERT(VARCHAR(19), t.order_date, 120), '<NULL>')
       , '|', ISNULL(CONVERT(VARCHAR(19), t.ship_by_date, 120), '<NULL>')
       , '|', ISNULL(t.carrier_code COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.tracking_number COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.note, '<NULL>'), '|') COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS VARCHAR(8000))), 2))
FROM dbo.ShippingOrders t;
GO

SELECT CONCAT('H1|ORDER_LINES|', t.order_line_id, '|', CONVERT(CHAR(64), HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.order_line_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.order_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.line_no AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.item_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(CAST(t.ordered_qty AS DECIMAL(19, 3)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(CAST(t.picked_qty AS DECIMAL(19, 3)) AS VARCHAR(30)), '<NULL>'), '|') COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS VARCHAR(8000))), 2))
FROM dbo.OrderLines t;
GO

SELECT CONCAT('H1|PICK_TASKS|', t.pick_task_id, '|', CONVERT(CHAR(64), HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.pick_task_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.order_line_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.stock_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(CAST(t.quantity AS DECIMAL(19, 3)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(t.status COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.assigned_to COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(CONVERT(VARCHAR(19), t.created_date, 120), '<NULL>')
       , '|', ISNULL(CONVERT(VARCHAR(19), t.completed_date, 120), '<NULL>'), '|') COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS VARCHAR(8000))), 2))
FROM dbo.PickTasks t;
GO

SELECT CONCAT('H1|EVENT_LOG|', t.event_id, '|', CONVERT(CHAR(64), HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.event_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CONVERT(VARCHAR(19), t.event_date, 120), '<NULL>')
       , '|', ISNULL(t.event_type COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.source_name COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(CAST(t.reference_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(t.message, '<NULL>'), '|') COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS VARCHAR(8000))), 2))
FROM dbo.EventLog t;
GO

-- STEP 2: One number per table, the sum of the first 8 characters of every hash
SELECT CONCAT('H2|LOCATIONS|', SUM(CAST(CAST(SUBSTRING(HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.location_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(t.location_code COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(CAST(t.parent_location_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(t.location_type COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.is_active COLLATE DATABASE_DEFAULT, '<NULL>'), '|') COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS VARCHAR(8000))), 1, 4) AS BINARY(4)) AS BIGINT)))
FROM dbo.Locations t;
GO

SELECT CONCAT('H2|ITEMS|', SUM(CAST(CAST(SUBSTRING(HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.item_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(t.item_code COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.description, '<NULL>')
       , '|', ISNULL(CAST(CAST(t.unit_weight AS DECIMAL(19, 3)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(CAST(t.unit_price AS DECIMAL(19, 2)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.pack_size AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CONVERT(VARCHAR(19), t.created_date, 120), '<NULL>'), '|') COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS VARCHAR(8000))), 1, 4) AS BINARY(4)) AS BIGINT)))
FROM dbo.Items t;
GO

SELECT CONCAT('H2|STOCK|', SUM(CAST(CAST(SUBSTRING(HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.stock_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.item_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.location_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(CAST(t.quantity AS DECIMAL(19, 3)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CONVERT(VARCHAR(19), t.last_count_date, 120), '<NULL>')
       , '|', ISNULL(t.lot_number COLLATE DATABASE_DEFAULT, '<NULL>'), '|') COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS VARCHAR(8000))), 1, 4) AS BINARY(4)) AS BIGINT)))
FROM dbo.Stock t;
GO

SELECT CONCAT('H2|SHIPPING_ORDERS|', SUM(CAST(CAST(SUBSTRING(HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.order_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(t.order_number COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.customer_ref COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.status COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(CAST(t.priority AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CONVERT(VARCHAR(19), t.order_date, 120), '<NULL>')
       , '|', ISNULL(CONVERT(VARCHAR(19), t.ship_by_date, 120), '<NULL>')
       , '|', ISNULL(t.carrier_code COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.tracking_number COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.note, '<NULL>'), '|') COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS VARCHAR(8000))), 1, 4) AS BINARY(4)) AS BIGINT)))
FROM dbo.ShippingOrders t;
GO

SELECT CONCAT('H2|ORDER_LINES|', SUM(CAST(CAST(SUBSTRING(HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.order_line_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.order_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.line_no AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.item_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(CAST(t.ordered_qty AS DECIMAL(19, 3)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(CAST(t.picked_qty AS DECIMAL(19, 3)) AS VARCHAR(30)), '<NULL>'), '|') COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS VARCHAR(8000))), 1, 4) AS BINARY(4)) AS BIGINT)))
FROM dbo.OrderLines t;
GO

SELECT CONCAT('H2|PICK_TASKS|', SUM(CAST(CAST(SUBSTRING(HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.pick_task_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.order_line_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.stock_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(CAST(t.quantity AS DECIMAL(19, 3)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(t.status COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.assigned_to COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(CONVERT(VARCHAR(19), t.created_date, 120), '<NULL>')
       , '|', ISNULL(CONVERT(VARCHAR(19), t.completed_date, 120), '<NULL>'), '|') COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS VARCHAR(8000))), 1, 4) AS BINARY(4)) AS BIGINT)))
FROM dbo.PickTasks t;
GO

SELECT CONCAT('H2|EVENT_LOG|', SUM(CAST(CAST(SUBSTRING(HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.event_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CONVERT(VARCHAR(19), t.event_date, 120), '<NULL>')
       , '|', ISNULL(t.event_type COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.source_name COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(CAST(t.reference_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(t.message, '<NULL>'), '|') COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS VARCHAR(8000))), 1, 4) AS BINARY(4)) AS BIGINT)))
FROM dbo.EventLog t;
GO

/*
LOGIC EXPLANATION:
1. The number per table is quick to compare. The hash per row says which row to look at.
2. A sum is used and not XOR, because with XOR two equal rows cancel each other out.
3. The weight is compared with 3 decimals. The hash is therefore equal although 10 weights changed, see the README.
4. A row longer than 4000 bytes would need CLOB on the Oracle side. No row here comes near that.
*/
