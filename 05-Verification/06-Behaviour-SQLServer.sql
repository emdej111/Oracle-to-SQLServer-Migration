/*
===============================================================================
FILE NAME:    06-Behaviour-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  The same working day on both sides, through the procedures.
===============================================================================
1. GOAL:       Compare what the code does, not only what the tables contain.
2. TABLES:     All tables. Everything is rolled back.
3. LOGIC:      - Create an order, allocate all orders, pick, close and restock.
               - Print the resulting tables with business keys.
               - Roll everything back, so the check can be repeated.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: A new order that cannot be filled completely, two lines with the same item
BEGIN TRANSACTION;

DECLARE @OrderId INT;
EXEC warehouse.usp_CreateOrder 'SO-900001', 'CUST-777', 'EXP', '', @OrderId OUTPUT;
EXEC warehouse.usp_AddOrderLine @OrderId, 'ITM-0015', 5;
EXEC warehouse.usp_AddOrderLine @OrderId, 'ITM-0001', 3;
EXEC warehouse.usp_AddOrderLine @OrderId, 'ITM-0015', 4;

-- STEP 2: Allocate all waiting orders
EXEC warehouse.usp_AllocateOpenOrders @MaxOrders = 1000;

SELECT CONCAT('A01|', o.order_number, '|', o.status)
FROM dbo.ShippingOrders o
ORDER BY o.order_number;

SELECT CONCAT('A02|', o.order_number, '|', l.line_no, '|', b.location_code, '|[',
              s.lot_number, ']|', t.quantity)
FROM dbo.PickTasks t
JOIN dbo.OrderLines l ON t.order_line_id = l.order_line_id
JOIN dbo.ShippingOrders o ON l.order_id = o.order_id
JOIN dbo.Stock s ON t.stock_id = s.stock_id
JOIN dbo.Locations b ON s.location_id = b.location_id
WHERE t.status = 'OPEN'
ORDER BY o.order_number, l.line_no, t.stock_id;

SELECT CONCAT('A03|', o.order_number, '|', l.line_no, '|', t.stock_id)
FROM dbo.PickTasks t
JOIN dbo.OrderLines l ON t.order_line_id = l.order_line_id
JOIN dbo.ShippingOrders o ON l.order_id = o.order_id
WHERE t.pick_task_id = warehouse.fn_GetNextTask('PICKER01');

-- STEP 3: Confirm 150 tasks and close the finished orders
DECLARE @TaskId INT, @Closed INT;

DECLARE TaskCursor CURSOR LOCAL STATIC FOR
    SELECT TOP (150) t.pick_task_id
    FROM dbo.PickTasks t
    JOIN dbo.OrderLines l ON t.order_line_id = l.order_line_id
    WHERE t.status = 'OPEN'
    ORDER BY l.order_id, l.line_no, t.stock_id;
OPEN TaskCursor;
FETCH NEXT FROM TaskCursor INTO @TaskId;
WHILE @@FETCH_STATUS = 0
BEGIN
    EXEC warehouse.usp_ConfirmPick @TaskId, 'PICKER01';
    FETCH NEXT FROM TaskCursor INTO @TaskId;
END;
CLOSE TaskCursor;
DEALLOCATE TaskCursor;

EXEC warehouse.usp_CloseCompletedOrders @Closed OUTPUT;
SELECT CONCAT('A04|closed|', @Closed);

-- STEP 4: Put stock back, with and without a space at the end of the lot
DECLARE @LocationId INT = (SELECT s.location_id FROM dbo.Stock s
                           WHERE s.item_id = 8 AND s.lot_number LIKE 'LOT-08 %');

EXEC warehouse.usp_UpsertStock 8, @LocationId, 'LOT-08', 10;
EXEC warehouse.usp_UpsertStock 8, @LocationId, 'LOT-08 ', 5;
EXEC warehouse.usp_UpsertStock 8, @LocationId, NULL, 1;
EXEC warehouse.usp_UpsertStock 8, @LocationId, '', 2;

SELECT CONCAT('A05|', s.item_id, '|', s.location_id, '|[', s.lot_number, ']|', s.quantity)
FROM dbo.Stock s
ORDER BY s.item_id, s.location_id, IIF(s.lot_number IS NULL, 1, 0), s.lot_number, s.lot_length;

SELECT CONCAT('A06|', o.order_number, '|', l.line_no, '|', ISNULL(CAST(l.picked_qty AS VARCHAR(30)), '<NULL>'))
FROM dbo.OrderLines l
JOIN dbo.ShippingOrders o ON l.order_id = o.order_id
ORDER BY o.order_number, l.line_no;

-- STEP 5: The log that the trigger wrote, and errors nobody expected
SELECT CONCAT('A07|', o.order_number COLLATE DATABASE_DEFAULT, '|', e.message)
FROM dbo.EventLog e
JOIN dbo.ShippingOrders o ON e.reference_id = o.order_id
WHERE e.event_type = 'STATUS'
ORDER BY o.order_number, e.event_id;

SELECT CONCAT('A08|errors|', COUNT(*)) FROM dbo.EventLog e WHERE e.event_type = 'ERROR';

ROLLBACK TRANSACTION;

-- STEP 6: The caller changes something, then a call fails
BEGIN TRANSACTION;
UPDATE dbo.Items SET pack_size = 99 WHERE item_id = 1;

BEGIN TRY
    EXEC warehouse.usp_AllocateOrder -1;
END TRY
BEGIN CATCH
    -- only this test ignores the error
END CATCH;

SELECT CONCAT('A09|pack size after the failed call|', i.pack_size) FROM dbo.Items i WHERE i.item_id = 1;

IF @@TRANCOUNT > 0
    ROLLBACK TRANSACTION;

-- STEP 7: The key of the next order
SELECT CONCAT('A10|new order id|', @OrderId);
GO

/*
LOGIC EXPLANATION:
1. Tasks are compared by order, line and bin. Their own ids come from a sequence and may differ.
2. A09 is expected to differ, because an error in SQL Server ends the transaction of the caller.
3. A10 may differ. A sequence never rolls back, so it depends on how often tests ran before.
*/
