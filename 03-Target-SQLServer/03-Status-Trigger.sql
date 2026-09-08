/*
===============================================================================
FILE NAME:    03-Status-Trigger.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
TRANSLATES:   01-Source-Oracle/02-Triggers.sql, STEP 2.
DESCRIPTION:  The trigger that logs status changes.
===============================================================================
1. GOAL:       Log one entry per changed order, also when one statement changes many.
2. TABLES:     dbo.ShippingOrders, dbo.EventLog.
3. LOGIC:      - Compare the rows before and after the update.
               - Write one log entry for every real change.
===============================================================================
*/

USE WarehouseOps;
GO

-- The filtered index on tracking_number needs these two settings
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: A trigger for the whole statement
-- Oracle ran FOR EACH ROW and had :OLD and :NEW. Here the trigger runs once, and
-- "deleted" and "inserted" hold all rows. Reading them into variables would keep
-- only one row, and an update of 100 orders would leave 1 entry instead of 100.
CREATE OR ALTER TRIGGER dbo.trg_ShippingOrders_Status
ON dbo.ShippingOrders
AFTER UPDATE
AS
BEGIN
    -- UPDATE() is true if the column is in the SET list, even if nothing changed
    IF NOT UPDATE(status)
        RETURN;

    SET NOCOUNT ON;

    INSERT INTO dbo.EventLog (event_type, source_name, reference_id, message)
    SELECT 'STATUS', 'TRG_ORDERS_STATUS', i.order_id, CONCAT(d.status, ' -> ', i.status)
    FROM inserted i
    JOIN deleted d
        ON i.order_id = d.order_id
    WHERE i.status <> d.status;
END;
GO

/*
LOGIC EXPLANATION:
1. The join on order_id connects the old and the new version of a row. It works
   only because nobody changes the key of an order.
2. The condition WHEN (OLD.status <> NEW.status) of Oracle becomes the WHERE.
*/
