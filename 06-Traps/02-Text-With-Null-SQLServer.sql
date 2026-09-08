/*
===============================================================================
FILE NAME:    02-Text-With-Null-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  Text joined with NULL stays a text or becomes NULL.
===============================================================================
1. GOAL:       Show the behaviour of SQL Server on the same data.
2. TABLES:     dbo.EventLog, dbo.ShippingOrders (read only).
3. LOGIC:      - The numbered results have the same number in the other file.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: The messages of the log, built again from the orders
PRINT '== 1 The 387 messages';
SELECT q.Method, COUNT(*) AS Messages,
       SUM(IIF(q.Message IS NULL, 1, 0)) AS MessagesNull,
       SUM(IIF(q.Message LIKE '% ', 1, 0)) AS EndWithSpace
FROM (SELECT 'with +' AS Method,
             'Order ' + o.order_number + ' shipped with ' + o.carrier_code AS Message
      FROM dbo.ShippingOrders o
      WHERE o.status = 'SHIPPED'
      UNION ALL
      SELECT 'with CONCAT',
             CONCAT('Order ', o.order_number, ' shipped with ', o.carrier_code)
      FROM dbo.ShippingOrders o
      WHERE o.status = 'SHIPPED') q
GROUP BY q.Method
ORDER BY q.Method;

-- STEP 2: Two examples, the second order has no carrier
PRINT '== 2 Two examples';
SELECT o.order_number AS OrderNumber,
       '[' + 'Order ' + o.order_number + ' shipped with ' + o.carrier_code + ']' AS WithPlus,
       CONCAT('[', 'Order ', o.order_number, ' shipped with ', o.carrier_code, ']') AS WithConcat
FROM dbo.ShippingOrders o
WHERE o.order_id IN (4, 5)
ORDER BY o.order_id;

-- STEP 3: CONCAT gives exactly the text that came from Oracle, also in length
PRINT '== 3 Compared with the loaded messages';
SELECT COUNT(*) AS EqualMessages
FROM dbo.EventLog e
JOIN dbo.ShippingOrders o
    ON e.reference_id = o.order_id
WHERE e.event_type = 'SHIPPED'
  AND e.message = CONCAT('Order ', o.order_number, ' shipped with ', o.carrier_code) COLLATE Latin1_General_100_BIN2
  AND DATALENGTH(e.message) = 2 * LEN(CONCAT('Order ', o.order_number, ' shipped with ', o.carrier_code, '.')) - 2;
GO

/*
LOGIC EXPLANATION:
1. In SQL Server + is an operator, and an operator with an unknown operand gives an unknown result. This is the rule of the SQL standard.
2. CONCAT is a function that turns every NULL into an empty text before it joins. That is exactly what || does in Oracle.
3. The setting CONCAT_NULL_YIELDS_NULL OFF would change + as well. It is deprecated and does not work with indexed views and filtered indexes.
*/
