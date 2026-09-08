/*
===============================================================================
FILE NAME:    02-Format-Rounds-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  The way to equally formatted rows, round by round.
===============================================================================
1. GOAL:       Show how many rows differ only because they are written differently.
2. TABLES:     dbo.Items, dbo.Stock, dbo.ShippingOrders (read only).
3. LOGIC:      - Every round repairs one cause of difference.
               - Rounds 1 to 5 compare readable text, rounds 6 to 9 compare hashes.
               - compare.py counts the rows that still differ after each round.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: Round 1. Literal translation: || becomes +, every value in its default format
SELECT CONCAT('R1|ITEMS|', t.item_id, '|', ISNULL(
       CAST(t.item_id AS NVARCHAR(400))
       + '|' + CAST(t.item_code COLLATE DATABASE_DEFAULT AS NVARCHAR(400))
       + '|' + CAST(t.description AS NVARCHAR(400))
       + '|' + CAST(t.unit_weight AS NVARCHAR(400)) + '|' + CAST(t.unit_price AS NVARCHAR(400))
       + '|' + CAST(t.pack_size AS NVARCHAR(400)) + '|' + CAST(t.created_date AS NVARCHAR(400)), '(whole row is NULL)'))
FROM dbo.Items t;

SELECT CONCAT('R1|STOCK|', t.stock_id, '|', ISNULL(
       CAST(t.stock_id AS NVARCHAR(400)) + '|' + CAST(t.item_id AS NVARCHAR(400))
       + '|' + CAST(t.location_id AS NVARCHAR(400)) + '|' + CAST(t.quantity AS NVARCHAR(400))
       + '|' + CAST(t.last_count_date AS NVARCHAR(400))
       + '|' + CAST(t.lot_number COLLATE DATABASE_DEFAULT AS NVARCHAR(400)), '(whole row is NULL)'))
FROM dbo.Stock t;

SELECT CONCAT('R1|SHIPPING_ORDERS|', t.order_id, '|', ISNULL(
       CAST(t.order_id AS NVARCHAR(400))
       + '|' + CAST(t.order_number COLLATE DATABASE_DEFAULT AS NVARCHAR(400))
       + '|' + CAST(t.customer_ref COLLATE DATABASE_DEFAULT AS NVARCHAR(400))
       + '|' + CAST(t.status COLLATE DATABASE_DEFAULT AS NVARCHAR(400))
       + '|' + CAST(t.priority AS NVARCHAR(400)) + '|' + CAST(t.order_date AS NVARCHAR(400))
       + '|' + CAST(t.ship_by_date AS NVARCHAR(400))
       + '|' + CAST(t.carrier_code COLLATE DATABASE_DEFAULT AS NVARCHAR(400))
       + '|' + CAST(t.tracking_number COLLATE DATABASE_DEFAULT AS NVARCHAR(400))
       + '|' + CAST(t.note AS NVARCHAR(400)), '(whole row is NULL)'))
FROM dbo.ShippingOrders t;

GO

-- STEP 2: Round 2. CONCAT instead of +
SELECT CONCAT('R2|ITEMS|', t.item_id, '|', ISNULL(
       CONCAT(t.item_id, '|', t.item_code COLLATE DATABASE_DEFAULT, '|', t.description
       , '|', t.unit_weight, '|', t.unit_price, '|', t.pack_size, '|', t.created_date), '(whole row is NULL)'))
FROM dbo.Items t;

SELECT CONCAT('R2|STOCK|', t.stock_id, '|', ISNULL(
       CONCAT(t.stock_id, '|', t.item_id, '|', t.location_id, '|', t.quantity, '|', t.last_count_date
       , '|', t.lot_number COLLATE DATABASE_DEFAULT), '(whole row is NULL)'))
FROM dbo.Stock t;

SELECT CONCAT('R2|SHIPPING_ORDERS|', t.order_id, '|', ISNULL(
       CONCAT(t.order_id, '|', t.order_number COLLATE DATABASE_DEFAULT
       , '|', t.customer_ref COLLATE DATABASE_DEFAULT, '|', t.status COLLATE DATABASE_DEFAULT
       , '|', t.priority, '|', t.order_date, '|', t.ship_by_date
       , '|', t.carrier_code COLLATE DATABASE_DEFAULT
       , '|', t.tracking_number COLLATE DATABASE_DEFAULT, '|', t.note), '(whole row is NULL)'))
FROM dbo.ShippingOrders t;

GO

-- STEP 3: Round 3. One format for dates
SELECT CONCAT('R3|ITEMS|', t.item_id, '|', ISNULL(
       CONCAT(t.item_id, '|', t.item_code COLLATE DATABASE_DEFAULT, '|', t.description
       , '|', t.unit_weight, '|', t.unit_price, '|', t.pack_size
       , '|', CONVERT(CHAR(19), t.created_date, 120)), '(whole row is NULL)'))
FROM dbo.Items t;

SELECT CONCAT('R3|STOCK|', t.stock_id, '|', ISNULL(
       CONCAT(t.stock_id, '|', t.item_id, '|', t.location_id, '|', t.quantity
       , '|', CONVERT(CHAR(19), t.last_count_date, 120)
       , '|', t.lot_number COLLATE DATABASE_DEFAULT), '(whole row is NULL)'))
FROM dbo.Stock t;

SELECT CONCAT('R3|SHIPPING_ORDERS|', t.order_id, '|', ISNULL(
       CONCAT(t.order_id, '|', t.order_number COLLATE DATABASE_DEFAULT
       , '|', t.customer_ref COLLATE DATABASE_DEFAULT, '|', t.status COLLATE DATABASE_DEFAULT
       , '|', t.priority, '|', CONVERT(CHAR(19), t.order_date, 120)
       , '|', CONVERT(CHAR(19), t.ship_by_date, 120)
       , '|', t.carrier_code COLLATE DATABASE_DEFAULT
       , '|', t.tracking_number COLLATE DATABASE_DEFAULT, '|', t.note), '(whole row is NULL)'))
FROM dbo.ShippingOrders t;

GO

-- STEP 4: Round 4. One format for numbers, 6 decimals everywhere
SELECT CONCAT('R4|ITEMS|', t.item_id, '|', ISNULL(
       CONCAT(t.item_id, '|', t.item_code COLLATE DATABASE_DEFAULT, '|', t.description
       , '|', CAST(t.unit_weight AS DECIMAL(19, 6)), '|', CAST(t.unit_price AS DECIMAL(19, 6))
       , '|', t.pack_size, '|', CONVERT(CHAR(19), t.created_date, 120)), '(whole row is NULL)'))
FROM dbo.Items t;

SELECT CONCAT('R4|STOCK|', t.stock_id, '|', ISNULL(
       CONCAT(t.stock_id, '|', t.item_id, '|', t.location_id, '|', CAST(t.quantity AS DECIMAL(19, 6))
       , '|', CONVERT(CHAR(19), t.last_count_date, 120)
       , '|', t.lot_number COLLATE DATABASE_DEFAULT), '(whole row is NULL)'))
FROM dbo.Stock t;

SELECT CONCAT('R4|SHIPPING_ORDERS|', t.order_id, '|', ISNULL(
       CONCAT(t.order_id, '|', t.order_number COLLATE DATABASE_DEFAULT
       , '|', t.customer_ref COLLATE DATABASE_DEFAULT, '|', t.status COLLATE DATABASE_DEFAULT
       , '|', t.priority, '|', CONVERT(CHAR(19), t.order_date, 120)
       , '|', CONVERT(CHAR(19), t.ship_by_date, 120)
       , '|', t.carrier_code COLLATE DATABASE_DEFAULT
       , '|', t.tracking_number COLLATE DATABASE_DEFAULT, '|', t.note), '(whole row is NULL)'))
FROM dbo.ShippingOrders t;

GO

-- STEP 5: Round 5. The decimals that were agreed on for each column
SELECT CONCAT('R5|ITEMS|', t.item_id, '|', ISNULL(
       CONCAT(t.item_id, '|', t.item_code COLLATE DATABASE_DEFAULT, '|', t.description
       , '|', CAST(t.unit_weight AS DECIMAL(19, 3)), '|', CAST(t.unit_price AS DECIMAL(19, 2))
       , '|', t.pack_size, '|', CONVERT(CHAR(19), t.created_date, 120)), '(whole row is NULL)'))
FROM dbo.Items t;

SELECT CONCAT('R5|STOCK|', t.stock_id, '|', ISNULL(
       CONCAT(t.stock_id, '|', t.item_id, '|', t.location_id, '|', CAST(t.quantity AS DECIMAL(19, 3))
       , '|', CONVERT(CHAR(19), t.last_count_date, 120)
       , '|', t.lot_number COLLATE DATABASE_DEFAULT), '(whole row is NULL)'))
FROM dbo.Stock t;

SELECT CONCAT('R5|SHIPPING_ORDERS|', t.order_id, '|', ISNULL(
       CONCAT(t.order_id, '|', t.order_number COLLATE DATABASE_DEFAULT
       , '|', t.customer_ref COLLATE DATABASE_DEFAULT, '|', t.status COLLATE DATABASE_DEFAULT
       , '|', t.priority, '|', CONVERT(CHAR(19), t.order_date, 120)
       , '|', CONVERT(CHAR(19), t.ship_by_date, 120)
       , '|', t.carrier_code COLLATE DATABASE_DEFAULT
       , '|', t.tracking_number COLLATE DATABASE_DEFAULT, '|', t.note), '(whole row is NULL)'))
FROM dbo.ShippingOrders t;

GO

-- STEP 6: Round 6. NULL and the end of the row are marked, hash over NVARCHAR
SELECT CONCAT('R6|ITEMS|', t.item_id, '|', CONVERT(CHAR(64), HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.item_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(t.item_code COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.description, '<NULL>')
       , '|', ISNULL(CAST(CAST(t.unit_weight AS DECIMAL(19, 3)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(CAST(t.unit_price AS DECIMAL(19, 2)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.pack_size AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CONVERT(CHAR(19), t.created_date, 120), '<NULL>'), '|') AS NVARCHAR(4000))), 2))
FROM dbo.Items t;

SELECT CONCAT('R6|STOCK|', t.stock_id, '|', CONVERT(CHAR(64), HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.stock_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.item_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.location_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(CAST(t.quantity AS DECIMAL(19, 3)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CONVERT(CHAR(19), t.last_count_date, 120), '<NULL>')
       , '|', ISNULL(t.lot_number COLLATE DATABASE_DEFAULT, '<NULL>'), '|') AS NVARCHAR(4000))), 2))
FROM dbo.Stock t;

SELECT CONCAT('R6|SHIPPING_ORDERS|', t.order_id, '|', CONVERT(CHAR(64), HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.order_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(t.order_number COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.customer_ref COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.status COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(CAST(t.priority AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CONVERT(CHAR(19), t.order_date, 120), '<NULL>')
       , '|', ISNULL(CONVERT(CHAR(19), t.ship_by_date, 120), '<NULL>')
       , '|', ISNULL(t.carrier_code COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.tracking_number COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.note, '<NULL>'), '|') AS NVARCHAR(4000))), 2))
FROM dbo.ShippingOrders t;

GO

-- STEP 7: Round 7. Hash over VARCHAR in the code page of the database
SELECT CONCAT('R7|ITEMS|', t.item_id, '|', CONVERT(CHAR(64), HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.item_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(t.item_code COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.description, '<NULL>')
       , '|', ISNULL(CAST(CAST(t.unit_weight AS DECIMAL(19, 3)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(CAST(t.unit_price AS DECIMAL(19, 2)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.pack_size AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CONVERT(CHAR(19), t.created_date, 120), '<NULL>'), '|') AS VARCHAR(8000))), 2))
FROM dbo.Items t;

SELECT CONCAT('R7|STOCK|', t.stock_id, '|', CONVERT(CHAR(64), HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.stock_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.item_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.location_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(CAST(t.quantity AS DECIMAL(19, 3)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CONVERT(CHAR(19), t.last_count_date, 120), '<NULL>')
       , '|', ISNULL(t.lot_number COLLATE DATABASE_DEFAULT, '<NULL>'), '|') AS VARCHAR(8000))), 2))
FROM dbo.Stock t;

SELECT CONCAT('R7|SHIPPING_ORDERS|', t.order_id, '|', CONVERT(CHAR(64), HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.order_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(t.order_number COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.customer_ref COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.status COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(CAST(t.priority AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CONVERT(CHAR(19), t.order_date, 120), '<NULL>')
       , '|', ISNULL(CONVERT(CHAR(19), t.ship_by_date, 120), '<NULL>')
       , '|', ISNULL(t.carrier_code COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.tracking_number COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.note, '<NULL>'), '|') AS VARCHAR(8000))), 2))
FROM dbo.ShippingOrders t;

GO

-- STEP 8: Round 8. Hash over VARCHAR in UTF-8, the encoding of the Oracle database
SELECT CONCAT('R8|ITEMS|', t.item_id, '|', CONVERT(CHAR(64), HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.item_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(t.item_code COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.description, '<NULL>')
       , '|', ISNULL(CAST(CAST(t.unit_weight AS DECIMAL(19, 3)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(CAST(t.unit_price AS DECIMAL(19, 2)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.pack_size AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CONVERT(CHAR(19), t.created_date, 120), '<NULL>'), '|') COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS VARCHAR(8000))), 2))
FROM dbo.Items t;

SELECT CONCAT('R8|STOCK|', t.stock_id, '|', CONVERT(CHAR(64), HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.stock_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.item_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.location_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(CAST(t.quantity AS DECIMAL(19, 3)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CONVERT(CHAR(19), t.last_count_date, 120), '<NULL>')
       , '|', ISNULL(t.lot_number COLLATE DATABASE_DEFAULT, '<NULL>'), '|') COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS VARCHAR(8000))), 2))
FROM dbo.Stock t;

SELECT CONCAT('R8|SHIPPING_ORDERS|', t.order_id, '|', CONVERT(CHAR(64), HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.order_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(t.order_number COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.customer_ref COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.status COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(CAST(t.priority AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CONVERT(CHAR(19), t.order_date, 120), '<NULL>')
       , '|', ISNULL(CONVERT(CHAR(19), t.ship_by_date, 120), '<NULL>')
       , '|', ISNULL(t.carrier_code COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.tracking_number COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.note, '<NULL>'), '|') COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS VARCHAR(8000))), 2))
FROM dbo.ShippingOrders t;

GO

-- STEP 9: Round 9. Dates as VARCHAR(19), because CHAR(19) fills the marker <NULL> with spaces
SELECT CONCAT('R9|ITEMS|', t.item_id, '|', CONVERT(CHAR(64), HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.item_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(t.item_code COLLATE DATABASE_DEFAULT, '<NULL>')
       , '|', ISNULL(t.description, '<NULL>')
       , '|', ISNULL(CAST(CAST(t.unit_weight AS DECIMAL(19, 3)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(CAST(t.unit_price AS DECIMAL(19, 2)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.pack_size AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CONVERT(VARCHAR(19), t.created_date, 120), '<NULL>'), '|') COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS VARCHAR(8000))), 2))
FROM dbo.Items t;

SELECT CONCAT('R9|STOCK|', t.stock_id, '|', CONVERT(CHAR(64), HASHBYTES('SHA2_256',
       CAST(CONCAT(ISNULL(CAST(t.stock_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.item_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(t.location_id AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CAST(CAST(t.quantity AS DECIMAL(19, 3)) AS VARCHAR(30)), '<NULL>')
       , '|', ISNULL(CONVERT(VARCHAR(19), t.last_count_date, 120), '<NULL>')
       , '|', ISNULL(t.lot_number COLLATE DATABASE_DEFAULT, '<NULL>'), '|') COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS VARCHAR(8000))), 2))
FROM dbo.Stock t;

SELECT CONCAT('R9|SHIPPING_ORDERS|', t.order_id, '|', CONVERT(CHAR(64), HASHBYTES('SHA2_256',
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

/*
LOGIC EXPLANATION:
1. The three tables contain every difficult case: endless decimals, dates, letters outside ASCII, spaces at the end, NULL and mixed case.
2. The hash comes last on purpose. A hash only says that two rows differ, never why.
3. <NULL> is a marker that must not occur in the data. It keeps NULL and an empty text apart.
4. The sign | at the end of the row protects a space at the end. Without it SQL*Plus cuts the space off and sqlcmd does not, so equal rows look different.
*/
