/*
===============================================================================
FILE NAME:    09-Smoke-Test.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
TRANSLATES:   01-Source-Oracle/07-Smoke-Test.sql, with additional checks.
DESCRIPTION:  Calls every routine once and checks the result.
===============================================================================
1. GOAL:       Prove that the translated code behaves like the source.
2. TABLES:     All tables of the schema.
3. LOGIC:      - The same checks as in Oracle, in the same order.
               - Additional checks for rules that were rebuilt by hand.
               - Everything is rolled back at the end.
===============================================================================
*/

USE WarehouseOps;
GO

-- The filtered index on tracking_number needs these two settings
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: A helper that stops the test at the first wrong result
CREATE OR ALTER PROCEDURE #CheckThat
    @Name VARCHAR(100),
    @Ok BIT
AS
BEGIN
    -- NULL counts as failed, otherwise it would pass unnoticed
    IF ISNULL(@Ok, 0) = 1
        PRINT CONCAT('OK      ', @Name);
    ELSE
    BEGIN
        DECLARE @Text NVARCHAR(200) = CONCAT(N'FAILED: ', @Name);
        THROW 50999, @Text, 1;
    END;
END;
GO

-- STEP 2: Error cases, outside of a transaction, because an error would end it
DECLARE @Ok BIT, @Error INT, @OrderId INT;

SET @Error = 0;
BEGIN TRY EXEC warehouse.usp_AllocateOrder @OrderId = 401; END TRY
BEGIN CATCH SET @Error = ERROR_NUMBER(); END CATCH;
SET @Ok = IIF(@Error = 50002, 1, 0);
EXEC #CheckThat 'allocate_order refuses a second run', @Ok;

SET @Error = 0;
BEGIN TRY EXEC warehouse.usp_AllocateOrder @OrderId = -1; END TRY
BEGIN CATCH SET @Error = ERROR_NUMBER(); END CATCH;
SET @Ok = IIF(@Error = 50001, 1, 0);
EXEC #CheckThat 'allocate_order, unknown order', @Ok;

SET @Error = 0;
BEGIN TRY EXEC warehouse.usp_ConfirmPick @PickTaskId = -1, @UserName = 'PICKER01'; END TRY
BEGIN CATCH SET @Error = ERROR_NUMBER(); END CATCH;
SET @Ok = IIF(@Error = 50005, 1, 0);
EXEC #CheckThat 'confirm_pick, unknown task', @Ok;

SET @Error = 0;
BEGIN TRY EXEC warehouse.usp_AddOrderLine @OrderId = 401, @ItemCode = 'NOTHING', @Quantity = 1; END TRY
BEGIN CATCH SET @Error = ERROR_NUMBER(); END CATCH;
SET @Ok = IIF(@Error = 50004, 1, 0);
EXEC #CheckThat 'add_order_line, unknown item', @Ok;

SET @Error = 0;
BEGIN TRY EXEC warehouse.usp_CreateOrder 'SO-000001', 'CUST-001', 'EXP', NULL, @OrderId OUTPUT; END TRY
BEGIN CATCH SET @Error = ERROR_NUMBER(); END CATCH;
SET @Ok = IIF(@Error = 50003, 1, 0);
EXEC #CheckThat 'create_order, number already exists', @Ok;

SET @Ok = IIF(@@TRANCOUNT = 0, 1, 0);
EXEC #CheckThat 'no error left a transaction open', @Ok;
GO

-- STEP 3: The error log must survive the rollback
-- The stock is emptied first, so the CHECK constraint stops the picking. The
-- procedure rolls everything back, also this update, and logs only after that.
DECLARE @Ok BIT, @TaskId INT, @StockId INT, @Before DECIMAL(12, 3), @After DECIMAL(12, 3),
        @FirstEvent INT = (SELECT MAX(e.event_id) FROM dbo.EventLog e);

SELECT TOP (1) @TaskId = t.pick_task_id, @StockId = t.stock_id
FROM dbo.PickTasks t WHERE t.status = 'OPEN' ORDER BY t.pick_task_id;
SELECT @Before = s.quantity FROM dbo.Stock s WHERE s.stock_id = @StockId;

BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Stock SET quantity = 0 WHERE stock_id = @StockId;
    EXEC warehouse.usp_ConfirmPick @PickTaskId = @TaskId, @UserName = 'PICKER01';
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
END CATCH;

SELECT @After = s.quantity FROM dbo.Stock s WHERE s.stock_id = @StockId;
SET @Ok = IIF(@After = @Before, 1, 0);
EXEC #CheckThat 'a failed pick changes no stock', @Ok;

SET @Ok = IIF((SELECT COUNT(*) FROM dbo.EventLog e
               WHERE e.event_id > @FirstEvent AND e.source_name = 'CONFIRM_PICK') = 1, 1, 0);
EXEC #CheckThat 'the error log survives the rollback', @Ok;

DELETE FROM dbo.EventLog WHERE event_id > @FirstEvent; -- only the entry of this test
GO

-- STEP 4: The normal path, inside one transaction that is rolled back
DECLARE @Ok BIT, @OrderId INT, @ItemId INT, @LocationId INT, @TaskId INT, @Count INT,
        @Before DECIMAL(12, 3), @After DECIMAL(12, 3), @Qty DECIMAL(12, 3), @EventCount INT;

BEGIN TRANSACTION;

SELECT @ItemId = i.item_id FROM dbo.Items i WHERE i.item_code = 'ITM-0001';
SELECT @LocationId = MIN(s.location_id) FROM dbo.Stock s WHERE s.item_id = @ItemId;

EXEC warehouse.usp_CreateOrder 'SO-TEST', 'CUST-001', 'EXP', '', @OrderId OUTPUT;
SET @Ok = IIF((SELECT o.note FROM dbo.ShippingOrders o WHERE o.order_id = @OrderId) IS NULL, 1, 0);
EXEC #CheckThat 'create_order, empty note is stored as NULL', @Ok;

SET @Ok = IIF(warehouse.fn_GetLastOrderId() = @OrderId, 1, 0);
EXEC #CheckThat 'get_last_order_id', @Ok;
SET @Ok = IIF(warehouse.fn_GetOrderStatus('SO-TEST') = 'NEW', 1, 0);
EXEC #CheckThat 'get_order_status', @Ok;
SET @Ok = IIF(warehouse.fn_GetOrderStatus('NOTHING') = 'UNKNOWN', 1, 0);
EXEC #CheckThat 'get_order_status, unknown order', @Ok;

SET @Before = warehouse.fn_GetAvailableQty(@ItemId);
SET @Qty = @Before - 1;
EXEC warehouse.usp_AddOrderLine @OrderId, 'ITM-0001', @Qty;
EXEC warehouse.usp_AddOrderLine @OrderId, 'ITM-0001', 5;
EXEC warehouse.usp_AllocateOrder @OrderId;
SET @Ok = IIF(warehouse.fn_GetAvailableQty(@ItemId) = 0, 1, 0);
EXEC #CheckThat 'allocate_order, no stock left and none promised twice', @Ok;
SET @Ok = IIF(warehouse.fn_GetOrderStatus('SO-TEST') = 'PARTIAL', 1, 0);
EXEC #CheckThat 'allocate_order, shortage gives PARTIAL', @Ok;

SET @TaskId = warehouse.fn_GetNextTask('PICKER01');
EXEC warehouse.usp_ConfirmPick @TaskId, 'PICKER01';
SET @Ok = IIF(EXISTS (SELECT 1 FROM dbo.PickTasks t WHERE t.pick_task_id = @TaskId
                      AND t.status = 'DONE' AND t.completed_date IS NOT NULL), 1, 0);
EXEC #CheckThat 'get_next_task and confirm_pick', @Ok;

SELECT @Before = SUM(s.quantity) FROM dbo.Stock s WHERE s.item_id = @ItemId;
EXEC warehouse.usp_UpsertStock @ItemId, @LocationId, 'LOT-NEW', 7;
EXEC warehouse.usp_UpsertStock @ItemId, @LocationId, 'LOT-NEW', 3;
SELECT @After = SUM(s.quantity) FROM dbo.Stock s WHERE s.item_id = @ItemId;
SELECT @Count = COUNT(*) FROM dbo.Stock s WHERE s.item_id = @ItemId AND s.lot_number = 'LOT-NEW';
SET @Ok = IIF(@Count = 1 AND @After = @Before + 10, 1, 0);
EXEC #CheckThat 'upsert_stock inserts once, then updates', @Ok;

EXEC warehouse.usp_UpsertStock @ItemId, @LocationId, 'LOT-NEW ', 1;
SELECT @Count = COUNT(*) FROM dbo.Stock s WHERE s.item_id = @ItemId AND s.lot_number = 'LOT-NEW';
SET @Ok = IIF(@Count = 2, 1, 0);
EXEC #CheckThat 'upsert_stock keeps a lot with a space at the end apart', @Ok;

SELECT @Before = COUNT(*) FROM dbo.ShippingOrders o WHERE o.status = 'NEW';
EXEC warehouse.usp_AllocateOpenOrders @MaxOrders = 10;
SELECT @After = COUNT(*) FROM dbo.ShippingOrders o WHERE o.status = 'NEW';
SET @Ok = IIF(@Before - @After = 10, 1, 0);
EXEC #CheckThat 'allocate_open_orders takes exactly 10', @Ok;

DECLARE TaskCursor CURSOR LOCAL STATIC FOR
    SELECT t.pick_task_id
    FROM dbo.PickTasks t
    JOIN dbo.OrderLines l ON t.order_line_id = l.order_line_id
    JOIN dbo.ShippingOrders o ON l.order_id = o.order_id
    WHERE o.order_number = 'SO-000401' AND t.status = 'OPEN';
OPEN TaskCursor;
FETCH NEXT FROM TaskCursor INTO @TaskId;
WHILE @@FETCH_STATUS = 0
BEGIN
    EXEC warehouse.usp_ConfirmPick @TaskId, 'PICKER02';
    FETCH NEXT FROM TaskCursor INTO @TaskId;
END;
CLOSE TaskCursor;
DEALLOCATE TaskCursor;

EXEC warehouse.usp_CloseCompletedOrders @ClosedCount = @Count OUTPUT;
SET @Ok = IIF(@Count >= 1 AND warehouse.fn_GetOrderStatus('SO-000401') = 'SHIPPED', 1, 0);
EXEC #CheckThat 'close_completed_orders', @Ok;

-- One statement changes many orders, so the trigger must log every one of them
SELECT @EventCount = COUNT(*) FROM dbo.EventLog e WHERE e.event_type = 'STATUS';
UPDATE dbo.ShippingOrders SET status = 'CANCELLED' WHERE status = 'NEW';
SET @Count = @@ROWCOUNT;
SET @Ok = IIF(@Count > 1 AND (SELECT COUNT(*) FROM dbo.EventLog e WHERE e.event_type = 'STATUS')
              = @EventCount + @Count, 1, 0);
EXEC #CheckThat 'the status trigger logs every row of one update', @Ok;

ROLLBACK TRANSACTION;

SET @Ok = IIF(warehouse.fn_GetOrderStatus('SO-TEST') = 'UNKNOWN', 1, 0);
EXEC #CheckThat 'the rollback removed the test order', @Ok;
GO

-- STEP 5: Rules of the tables
DECLARE @Ok BIT, @Error INT = 0;

SET @Ok = IIF((SELECT COUNT(*) FROM dbo.ShippingOrders o WHERE o.tracking_number IS NULL) > 1, 1, 0);
EXEC #CheckThat 'many orders without a tracking number are allowed', @Ok;

BEGIN TRY
    UPDATE dbo.ShippingOrders SET tracking_number = 'TRK00000001' WHERE order_id = 2;
END TRY
BEGIN CATCH SET @Error = ERROR_NUMBER(); END CATCH;
SET @Ok = IIF(@Error = 2601, 1, 0);
EXEC #CheckThat 'the same tracking number twice is refused', @Ok;

SET @Error = 0;
BEGIN TRY
    UPDATE dbo.ShippingOrders SET note = '' WHERE order_id = 2;
END TRY
BEGIN CATCH SET @Error = ERROR_NUMBER(); END CATCH;
SET @Ok = IIF(@Error = 547, 1, 0);
EXEC #CheckThat 'an empty note written past the procedure is refused', @Ok;
GO

-- STEP 6: Every view must return rows
SELECT 'vw_OrderOverview' AS ViewName, COUNT(*) AS RowsReturned FROM dbo.vw_OrderOverview UNION ALL
SELECT 'vw_StockByLocation', COUNT(*) FROM dbo.vw_StockByLocation UNION ALL
SELECT 'vw_LocationTree', COUNT(*) FROM dbo.vw_LocationTree UNION ALL
SELECT 'vw_LateOrders', COUNT(*) FROM dbo.vw_LateOrders;
GO

/*
LOGIC EXPLANATION:
1. The error cases run without an open transaction. In Oracle they ran in the middle
   of it, because an exception there does not end the transaction.
2. A passed test shows that the routines work. It does not show that they give the
   same results as Oracle. That is the task of folder 05.
*/
