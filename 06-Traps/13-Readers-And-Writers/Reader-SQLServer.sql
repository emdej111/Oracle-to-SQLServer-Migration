/*
===============================================================================
FILE NAME:    Reader-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server, only through run.sh
DESCRIPTION:  Session B: reads the row that session A is changing.
===============================================================================
1. GOAL:       Show when a reader waits in SQL Server.
2. TABLES:     dbo.ShippingOrders (read only).
3. LOGIC:      - run.sh starts this file and its partner at the same time.
               - Try to change the row.
               - Read it with NOLOCK, then normally, and measure the time.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

DECLARE @Result TABLE (step_no INT, action VARCHAR(60), result VARCHAR(60), waited_ms INT);
DECLARE @Start DATETIME2 = SYSDATETIME(), @Priority INT;

-- STEP 1: A second writer that does not want to wait
SET LOCK_TIMEOUT 1000;
BEGIN TRY
    UPDATE dbo.ShippingOrders SET priority = priority WHERE order_id = 1;
    INSERT INTO @Result VALUES (1, 'Second writer, waits at most 1 second', 'got the row, session A was not running',
                                DATEDIFF(MILLISECOND, @Start, SYSDATETIME()));
END TRY
BEGIN CATCH
    INSERT INTO @Result VALUES (1, 'Second writer, waits at most 1 second', CONCAT('error ', ERROR_NUMBER()),
                                DATEDIFF(MILLISECOND, @Start, SYSDATETIME()));
END CATCH;
SET LOCK_TIMEOUT -1;

-- STEP 2: The popular shortcut, which reads what was never committed
SET @Start = SYSDATETIME();
SELECT @Priority = o.priority FROM dbo.ShippingOrders o WITH (NOLOCK) WHERE o.order_id = 1;
INSERT INTO @Result VALUES (2, 'Reader with NOLOCK', CONCAT('priority ', @Priority),
                            DATEDIFF(MILLISECOND, @Start, SYSDATETIME()));

-- STEP 3: A normal reader
SET @Start = SYSDATETIME();
SELECT @Priority = o.priority FROM dbo.ShippingOrders o WHERE o.order_id = 1;
INSERT INTO @Result VALUES (3, 'Normal reader', CONCAT('priority ', @Priority),
                            DATEDIFF(MILLISECOND, @Start, SYSDATETIME()));

SELECT r.action AS Action, r.result AS Result, r.waited_ms AS WaitedMs
FROM @Result r
ORDER BY r.step_no;
GO

/*
LOGIC EXPLANATION:
1. Without row versions a reader asks for a shared lock and has to wait until the writer has finished.
2. With READ_COMMITTED_SNAPSHOT the reader gets the last committed version, as in Oracle.
3. NOLOCK does not wait either, but it returned a priority that was rolled back afterwards and never existed.
*/
