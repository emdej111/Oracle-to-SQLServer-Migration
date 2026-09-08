/*
===============================================================================
FILE NAME:    05-Functions.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
TRANSLATES:   01-Source-Oracle/05-Package-Body.sql, the four functions.
DESCRIPTION:  The functions of the package in the schema warehouse.
===============================================================================
1. GOAL:       Answer the same questions with the same values.
2. TABLES:     dbo.Stock, dbo.PickTasks, dbo.OrderLines, dbo.ShippingOrders.
3. LOGIC:      - An empty result is handled with ISNULL, not with an exception.
               - ROWNUM becomes TOP, with an explicit place for NULL.
               - The package variable becomes SESSION_CONTEXT.
===============================================================================
*/

USE WarehouseOps;
GO

-- The filtered index on tracking_number needs these two settings
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: get_available_qty
CREATE OR ALTER FUNCTION warehouse.fn_GetAvailableQty (@ItemId INT)
RETURNS DECIMAL(12, 3)
AS
BEGIN
    DECLARE @StockQty DECIMAL(12, 3),
            @ReservedQty DECIMAL(12, 3);

    SELECT @StockQty = ISNULL(SUM(s.quantity), 0)
    FROM dbo.Stock s
    WHERE s.item_id = @ItemId;

    SELECT @ReservedQty = ISNULL(SUM(t.quantity), 0)
    FROM dbo.PickTasks t
    JOIN dbo.Stock s
        ON t.stock_id = s.stock_id
    WHERE s.item_id = @ItemId
      AND t.status = 'OPEN';

    RETURN @StockQty - @ReservedQty;
END;
GO

-- STEP 2: get_order_status
-- Oracle raised NO_DATA_FOUND for an unknown order. Here the SELECT simply assigns
-- nothing and the variable stays NULL, so the case has to be handled by hand.
CREATE OR ALTER FUNCTION warehouse.fn_GetOrderStatus (@OrderNumber VARCHAR(20))
RETURNS VARCHAR(10)
AS
BEGIN
    DECLARE @Status VARCHAR(10);

    SELECT @Status = o.status
    FROM dbo.ShippingOrders o
    WHERE o.order_number = @OrderNumber;

    RETURN ISNULL(@Status, 'UNKNOWN');
END;
GO

-- STEP 3: get_last_order_id
-- A package variable lives as long as the session. SESSION_CONTEXT is the closest
-- thing in SQL Server. usp_CreateOrder writes it.
CREATE OR ALTER FUNCTION warehouse.fn_GetLastOrderId ()
RETURNS INT
AS
BEGIN
    RETURN CAST(SESSION_CONTEXT(N'last_order_id') AS INT);
END;
GO

-- STEP 4: get_next_task
-- TOP belongs to the ORDER BY of the same query, so the extra subquery that
-- ROWNUM needed is gone. TOP is right for "the first n". For "page 3" the choice
-- would be OFFSET ... FETCH, which can also skip rows and requires an ORDER BY.
CREATE OR ALTER FUNCTION warehouse.fn_GetNextTask (@UserName VARCHAR(30))
RETURNS INT
AS
BEGIN
    RETURN (
        SELECT TOP (1) t.pick_task_id
        FROM dbo.PickTasks t
        JOIN dbo.OrderLines l
            ON t.order_line_id = l.order_line_id
        JOIN dbo.ShippingOrders o
            ON l.order_id = o.order_id
        WHERE t.status = 'OPEN'
          AND ISNULL(t.assigned_to, @UserName) = @UserName
        ORDER BY CASE WHEN o.priority IS NULL THEN 1 ELSE 0 END, -- NULL last, as in Oracle
                 o.priority, t.created_date, t.pick_task_id
    );
END;
GO

/*
LOGIC EXPLANATION:
1. In a function T-SQL allows neither TRY/CATCH nor THROW. An error case has to
   come back as a value.
2. Without the CASE in the ORDER BY, orders without a priority would jump to the
   front of the queue. No error would show it.
*/
