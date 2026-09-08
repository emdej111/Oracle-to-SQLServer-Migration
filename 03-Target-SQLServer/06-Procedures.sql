/*
===============================================================================
FILE NAME:    06-Procedures.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
TRANSLATES:   01-Source-Oracle/04-Package-Specification.sql and 05-Package-Body.sql.
DESCRIPTION:  The procedures of the package in the schema warehouse.
===============================================================================
1. GOAL:       Do the same work, with transactions written out.
2. TABLES:     All tables of the schema.
3. LOGIC:      - The package becomes a schema: warehouse.usp_<Name>.
               - EXCEPTION becomes TRY/CATCH, loops become queries where possible.
               - MERGE becomes UPDATE, then INSERT.
===============================================================================
*/

USE WarehouseOps;
GO

-- The filtered index on tracking_number needs these two settings
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- WHY A SCHEMA: SQL Server has no packages. A schema keeps the procedures together,
-- and GRANT EXECUTE ON SCHEMA::warehouse replaces GRANT EXECUTE ON pkg_warehouse.
-- What is lost: private procedures, shared constants and overloading.
-- The status constants became literals. The CHECK constraints catch a wrong one.

-- WHY XACT_ABORT ON: a timeout or a lost connection does not run a CATCH block. This
-- setting makes sure that no half finished transaction stays open.

-- STEP 1: log_event
-- AUTONOMOUS_TRANSACTION does not exist. This insert belongs to the transaction of
-- the caller and disappears with it. That is why every CATCH block below first
-- rolls back and only then writes the log.
CREATE OR ALTER PROCEDURE warehouse.usp_LogEvent
    @EventType VARCHAR(20),
    @SourceName VARCHAR(30),
    @ReferenceId INT,
    @Message NVARCHAR(4000)
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.EventLog (event_type, source_name, reference_id, message)
    VALUES (@EventType, @SourceName, @ReferenceId, @Message);
END;
GO

-- STEP 2: create_order
CREATE OR ALTER PROCEDURE warehouse.usp_CreateOrder
    @OrderNumber VARCHAR(20),
    @CustomerRef VARCHAR(30),
    @CarrierCode VARCHAR(10),
    @Note NVARCHAR(400),
    @OrderId INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Now DATETIME2(0) = DATETRUNC(SECOND, SYSDATETIME());

    BEGIN TRY
        SET @OrderId = NEXT VALUE FOR dbo.SeqShippingOrders;

        -- Oracle turned '' into NULL by itself. NULLIF(@Note, '') is not the same,
        -- because it would also turn a text of only spaces into NULL.
        INSERT INTO dbo.ShippingOrders (order_id, order_number, customer_ref, status,
                                        order_date, ship_by_date, carrier_code, note)
        VALUES (@OrderId, @OrderNumber, @CustomerRef, 'NEW',
                @Now,
                DATEADD(HOUR, 16, DATEADD(DAY, 2, CAST(CAST(@Now AS DATE) AS DATETIME2(0)))),
                CASE WHEN DATALENGTH(@CarrierCode) > 0 THEN @CarrierCode END,
                CASE WHEN DATALENGTH(@Note) > 0 THEN @Note END);

        EXEC sys.sp_set_session_context @key = N'last_order_id', @value = @OrderId;
    END TRY
    BEGIN CATCH
        -- 2627 is a constraint and 2601 an index, Oracle has one error for both
        IF ERROR_NUMBER() IN (2627, 2601)
        BEGIN
            DECLARE @Text NVARCHAR(200) = CONCAT(N'Order number already exists: ', @OrderNumber);
            THROW 50003, @Text, 1;
        END;

        THROW;
    END CATCH;
END;
GO

-- STEP 3: add_order_line
CREATE OR ALTER PROCEDURE warehouse.usp_AddOrderLine
    @OrderId INT,
    @ItemCode VARCHAR(20),
    @Quantity DECIMAL(12, 3)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ItemId INT;

    SELECT @ItemId = i.item_id
    FROM dbo.Items i
    WHERE i.item_code = @ItemCode;

    -- Replaces WHEN NO_DATA_FOUND
    IF @ItemId IS NULL
    BEGIN
        DECLARE @Text NVARCHAR(200) = CONCAT(N'Item not found: ', @ItemCode);
        THROW 50004, @Text, 1;
    END;

    INSERT INTO dbo.OrderLines (order_id, line_no, item_id, ordered_qty)
    SELECT @OrderId, ISNULL(MAX(l.line_no), 0) + 1, @ItemId, @Quantity
    FROM dbo.OrderLines l
    WHERE l.order_id = @OrderId;
END;
GO

-- STEP 4: allocate_order, two nested cursor loops become one query
-- Demand and supply of an item are laid out as two rulers. A line needs the pieces
-- from DemandStart to DemandEnd, a bin offers those from SupplyStart to SupplyEnd.
-- Where the two overlap, a task is created with the length of the overlap.
CREATE OR ALTER PROCEDURE warehouse.usp_AllocateOrder
    @OrderId INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Status VARCHAR(10),
            @Text NVARCHAR(200),
            @OrderedQty DECIMAL(12, 3),
            @AllocatedQty DECIMAL(12, 3);

    BEGIN TRY
        BEGIN TRANSACTION;

        -- UPDLOCK replaces FOR UPDATE and holds the row until the end
        SELECT @Status = o.status
        FROM dbo.ShippingOrders o WITH (UPDLOCK)
        WHERE o.order_id = @OrderId;

        IF @Status IS NULL
        BEGIN
            SET @Text = CONCAT(N'Order not found: ', @OrderId);
            THROW 50001, @Text, 1;
        END;

        IF @Status <> 'NEW'
        BEGIN
            SET @Text = CONCAT(N'Order ', @OrderId, N' has status ', @Status);
            THROW 50002, @Text, 1;
        END;

        WITH Demand AS (
            SELECT l.order_line_id, l.item_id, l.line_no,
                   SUM(l.ordered_qty) OVER (PARTITION BY l.item_id ORDER BY l.line_no
                                            ROWS UNBOUNDED PRECEDING) - l.ordered_qty AS DemandStart,
                   SUM(l.ordered_qty) OVER (PARTITION BY l.item_id ORDER BY l.line_no
                                            ROWS UNBOUNDED PRECEDING) AS DemandEnd
            FROM dbo.OrderLines l
            WHERE l.order_id = @OrderId
        ),
        FreeStock AS (
            SELECT s.stock_id, s.item_id, s.last_count_date,
                   s.quantity - ISNULL((SELECT SUM(t.quantity)
                                        FROM dbo.PickTasks t
                                        WHERE t.stock_id = s.stock_id
                                          AND t.status = 'OPEN'), 0) AS free_qty
            FROM dbo.Stock s
            WHERE s.item_id IN (SELECT l.item_id
                                FROM dbo.OrderLines l
                                WHERE l.order_id = @OrderId)
        ),
        Ranked AS (
            -- Bins that were never counted come last, as in Oracle
            SELECT f.stock_id, f.item_id, f.free_qty,
                   ROW_NUMBER() OVER (PARTITION BY f.item_id
                                      ORDER BY CASE WHEN f.last_count_date IS NULL THEN 1 ELSE 0 END,
                                               f.last_count_date, f.stock_id) AS bin_rank
            FROM FreeStock f
            WHERE f.free_qty > 0
        ),
        Supply AS (
            SELECT r.stock_id, r.item_id,
                   SUM(r.free_qty) OVER (PARTITION BY r.item_id ORDER BY r.bin_rank
                                         ROWS UNBOUNDED PRECEDING) - r.free_qty AS SupplyStart,
                   SUM(r.free_qty) OVER (PARTITION BY r.item_id ORDER BY r.bin_rank
                                         ROWS UNBOUNDED PRECEDING) AS SupplyEnd
            FROM Ranked r
        )
        INSERT INTO dbo.PickTasks (pick_task_id, order_line_id, stock_id, quantity)
        SELECT NEXT VALUE FOR dbo.SeqPickTasks OVER (ORDER BY d.line_no, s.SupplyStart),
               d.order_line_id,
               s.stock_id,
               LEAST(d.DemandEnd, s.SupplyEnd) - GREATEST(d.DemandStart, s.SupplyStart)
        FROM Demand d
        JOIN Supply s
            ON d.item_id = s.item_id
           AND s.SupplyStart < d.DemandEnd
           AND d.DemandStart < s.SupplyEnd;

        SELECT @OrderedQty = SUM(l.ordered_qty)
        FROM dbo.OrderLines l
        WHERE l.order_id = @OrderId;

        SELECT @AllocatedQty = ISNULL(SUM(t.quantity), 0)
        FROM dbo.PickTasks t
        JOIN dbo.OrderLines l
            ON t.order_line_id = l.order_line_id
        WHERE l.order_id = @OrderId;

        -- An order without lines has @OrderedQty NULL, goes to ELSE and is PARTIAL
        UPDATE dbo.ShippingOrders
        SET status = CASE WHEN @AllocatedQty >= @OrderedQty THEN 'ALLOCATED' ELSE 'PARTIAL' END
        WHERE order_id = @OrderId;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        DECLARE @ErrorNumber INT = ERROR_NUMBER(),
                @ErrorMessage NVARCHAR(4000) = ERROR_MESSAGE();

        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        -- Only unexpected errors are logged, as WHEN OTHERS did
        IF @ErrorNumber NOT IN (50001, 50002)
            EXEC warehouse.usp_LogEvent 'ERROR', 'ALLOCATE_ORDER', @OrderId, @ErrorMessage;

        THROW;
    END CATCH;
END;
GO

-- STEP 5: allocate_open_orders, this loop stays a cursor
-- Every order takes stock that the next one can no longer use, and a failed order
-- must not stop the others. One query for all orders could do neither, because a
-- single statement succeeds or fails as a whole.
CREATE OR ALTER PROCEDURE warehouse.usp_AllocateOpenOrders
    @MaxOrders INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @OrderId INT,
            @ErrorMessage NVARCHAR(4000),
            @OuterTransaction INT = @@TRANCOUNT;

    -- STATIC fixes the list of orders when the cursor opens, as Oracle does
    DECLARE OrderCursor CURSOR LOCAL STATIC FORWARD_ONLY FOR
        SELECT TOP (@MaxOrders) o.order_id
        FROM dbo.ShippingOrders o
        WHERE o.status = 'NEW'
        ORDER BY CASE WHEN o.priority IS NULL THEN 1 ELSE 0 END,
                 o.priority, o.order_date, o.order_id;

    OPEN OrderCursor;
    FETCH NEXT FROM OrderCursor INTO @OrderId;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            EXEC warehouse.usp_AllocateOrder @OrderId = @OrderId;
        END TRY
        BEGIN CATCH
            -- The failed order rolled back everything, also the work of the caller.
            -- Going on would hide that, so the error is passed up in this case.
            IF @OuterTransaction > 0
                THROW;

            SET @ErrorMessage = ERROR_MESSAGE();
            EXEC warehouse.usp_LogEvent 'ERROR', 'ALLOCATE_OPEN_ORDERS', @OrderId, @ErrorMessage;
        END CATCH;

        FETCH NEXT FROM OrderCursor INTO @OrderId;
    END;

    CLOSE OrderCursor;
    DEALLOCATE OrderCursor;
END;
GO

-- STEP 6: confirm_pick
CREATE OR ALTER PROCEDURE warehouse.usp_ConfirmPick
    @PickTaskId INT,
    @UserName VARCHAR(30)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Status VARCHAR(10),
            @OrderLineId INT,
            @StockId INT,
            @Quantity DECIMAL(12, 3),
            @Text NVARCHAR(200);

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @Status = t.status,
               @OrderLineId = t.order_line_id,
               @StockId = t.stock_id,
               @Quantity = t.quantity
        FROM dbo.PickTasks t WITH (UPDLOCK)
        WHERE t.pick_task_id = @PickTaskId;

        -- Without this check @Status would be NULL, "NULL <> 'OPEN'" would not be
        -- true, three updates would find no row and the call would look successful
        IF @Status IS NULL
        BEGIN
            SET @Text = CONCAT(N'Pick task not found: ', @PickTaskId);
            THROW 50005, @Text, 1;
        END;

        IF @Status <> 'OPEN'
        BEGIN
            SET @Text = CONCAT(N'Pick task is not open: ', @PickTaskId);
            THROW 50006, @Text, 1;
        END;

        UPDATE dbo.Stock
        SET quantity = quantity - @Quantity
        WHERE stock_id = @StockId;

        UPDATE dbo.OrderLines
        SET picked_qty = ISNULL(picked_qty, 0) + @Quantity
        WHERE order_line_id = @OrderLineId;

        UPDATE dbo.PickTasks
        SET status = 'DONE',
            assigned_to = @UserName,
            completed_date = DATETRUNC(SECOND, SYSDATETIME())
        WHERE pick_task_id = @PickTaskId;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        DECLARE @ErrorNumber INT = ERROR_NUMBER(),
                @ErrorMessage NVARCHAR(4000) = ERROR_MESSAGE();

        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        IF @ErrorNumber NOT IN (50005, 50006)
            EXEC warehouse.usp_LogEvent 'ERROR', 'CONFIRM_PICK', @PickTaskId, @ErrorMessage;

        THROW;
    END CATCH;
END;
GO

-- STEP 7: upsert_stock, UPDATE and then INSERT instead of MERGE
-- SQL Server has MERGE, but it was not used here:
--   1. MERGE alone does not protect against two sessions. Both can find no row and
--      both insert. It needs the hint HOLDLOCK, and that is easy to forget.
--   2. Defects of MERGE were reported over the years, so its use needs checking.
--   3. For one row two short statements are easier to read and to test.
-- UPDLOCK and SERIALIZABLE lock the place of the row even if it does not exist yet.
CREATE OR ALTER PROCEDURE warehouse.usp_UpsertStock
    @ItemId INT,
    @LocationId INT,
    @LotNumber VARCHAR(30),
    @Quantity DECIMAL(12, 3)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF DATALENGTH(@LotNumber) = 0
        SET @LotNumber = NULL; -- Oracle did this by itself

    BEGIN TRANSACTION;

    -- The length is compared too, otherwise 'LOT-08' would find 'LOT-08 '
    UPDATE s
    SET s.quantity = s.quantity + @Quantity
    FROM dbo.Stock s WITH (UPDLOCK, SERIALIZABLE)
    WHERE s.item_id = @ItemId
      AND s.location_id = @LocationId
      AND ISNULL(s.lot_number, '-') = ISNULL(@LotNumber, '-')
      AND ISNULL(s.lot_length, 1) = ISNULL(DATALENGTH(@LotNumber), 1);

    IF @@ROWCOUNT = 0
        INSERT INTO dbo.Stock (item_id, location_id, lot_number, quantity)
        VALUES (@ItemId, @LocationId, @LotNumber, @Quantity);

    COMMIT TRANSACTION;
END;
GO

-- STEP 8: close_completed_orders, the loop becomes one UPDATE
CREATE OR ALTER PROCEDURE warehouse.usp_CloseCompletedOrders
    @ClosedCount INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE o
    SET o.status = 'SHIPPED'
    FROM dbo.ShippingOrders o
    WHERE o.status = 'ALLOCATED'
      AND NOT EXISTS (SELECT 1
                      FROM dbo.OrderLines l
                      WHERE l.order_id = o.order_id
                        AND ISNULL(l.picked_qty, 0) < l.ordered_qty);

    SET @ClosedCount = @@ROWCOUNT;
END;
GO

/*
LOGIC EXPLANATION:
1. WHEN OTHERS is not CATCH. In Oracle an exception leaves the transaction open and
   the work done so far stays. In T-SQL an error under XACT_ABORT ON makes the
   transaction unusable, the only way out is ROLLBACK. CATCH also does not see
   a timeout or a lost connection.
2. COMMIT is now inside the procedures. In Oracle the caller had to commit. In SQL
   Server every statement commits by itself, so a procedure with several
   statements needs its own transaction to stay "all or nothing".
3. If a caller opens a transaction, the inner COMMIT only lowers the counter and the
   caller still decides. An inner ROLLBACK however ends everything.
4. The error numbers -20001 to -20006 became 50001 to 50006, so the last digit
   stays the same for everybody who knows the old ones.
5. One weakness was taken over and not repaired: two sessions that allocate two
   different orders at the same time can promise the same stock. The source
   locks only the order and not the stock. Repairing it is a change of
   behaviour, and a migration should not hide one.
*/
