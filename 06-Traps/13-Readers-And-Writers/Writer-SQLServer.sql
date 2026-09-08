/*
===============================================================================
FILE NAME:    Writer-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server, only through run.sh
DESCRIPTION:  Session A: changes a row and does not finish.
===============================================================================
1. GOAL:       Hold a change open while another session reads.
2. TABLES:     dbo.ShippingOrders. The change is rolled back.
3. LOGIC:      - run.sh starts this file and its partner at the same time.
               - Change a row, wait, roll back.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: Change one row and keep the transaction open for 6 seconds
BEGIN TRANSACTION;
UPDATE dbo.ShippingOrders SET priority = 99 WHERE order_id = 1;
WAITFOR DELAY '00:00:06';
ROLLBACK TRANSACTION;

/*
LOGIC EXPLANATION:
1. In production this is a long update, or a user who went for a coffee with an open transaction.
*/
