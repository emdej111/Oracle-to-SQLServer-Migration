/*
===============================================================================
FILE NAME:    02-Create-Schema.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
TRANSLATES:   01-Source-Oracle/01-Create-Schema.sql and the key triggers of 02-Triggers.sql.
DESCRIPTION:  Sequences, tables and indexes of the target.
===============================================================================
1. GOAL:       Rebuild the schema so that it accepts and rejects the same rows.
2. TABLES:     dbo.Locations, dbo.Items, dbo.Stock, dbo.ShippingOrders, dbo.OrderLines,
               dbo.PickTasks, dbo.EventLog.
3. LOGIC:      - Choose real types for NUMBER and DATE.
               - Replace sequence and trigger with a sequence in a default.
               - Rebuild the Oracle rules for empty text, spaces and NULL.
===============================================================================
*/

USE WarehouseOps;
GO

-- The filtered index on tracking_number needs these two settings
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: Stop if this is not the right database, because tables are dropped below
IF DB_NAME() <> 'WarehouseOps'
BEGIN
    RAISERROR('Wrong database, nothing was changed.', 16, 1);
    SET NOEXEC ON; -- the rest of the file is read, but not executed
END;
GO

-- STEP 2: Drop the objects of an earlier run
DROP VIEW IF EXISTS dbo.vw_OrderOverview, dbo.vw_StockByLocation, dbo.vw_LocationTree, dbo.vw_LateOrders;
DROP TABLE IF EXISTS dbo.EventLog, dbo.PickTasks, dbo.OrderLines, dbo.ShippingOrders,
                     dbo.Stock, dbo.Items, dbo.Locations;
DROP SEQUENCE IF EXISTS dbo.SeqLocations, dbo.SeqItems, dbo.SeqStock, dbo.SeqShippingOrders,
                        dbo.SeqOrderLines, dbo.SeqPickTasks, dbo.SeqEventLog;
GO

-- STEP 3: Sequences
-- SEQUENCE and not IDENTITY, for three reasons:
--   1. The source reads the key before the insert, IDENTITY gives it only after.
--   2. The source allows a caller to send its own key, IDENTITY refuses it.
--   3. The existing keys can be loaded without SET IDENTITY_INSERT.
-- For a new table without this history IDENTITY would be simpler.
CREATE SEQUENCE dbo.SeqLocations AS INT START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE dbo.SeqItems AS INT START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE dbo.SeqStock AS INT START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE dbo.SeqShippingOrders AS INT START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE dbo.SeqOrderLines AS INT START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE dbo.SeqPickTasks AS INT START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE dbo.SeqEventLog AS INT START WITH 1 INCREMENT BY 1;
GO

-- STEP 4: Locations
-- Codes get a binary collation, because Oracle compares and sorts them by bytes.
CREATE TABLE dbo.Locations (
    location_id         INT          NOT NULL
        CONSTRAINT df_Locations_id DEFAULT (NEXT VALUE FOR dbo.SeqLocations),
    location_code       VARCHAR(20)  COLLATE Latin1_General_100_BIN2 NOT NULL,
    parent_location_id  INT          NULL,
    location_type       VARCHAR(10)  COLLATE Latin1_General_100_BIN2 NOT NULL,
    is_active           CHAR(1)      COLLATE Latin1_General_100_BIN2 NOT NULL
        CONSTRAINT df_Locations_active DEFAULT ('Y'),
    CONSTRAINT pk_Locations PRIMARY KEY (location_id),
    CONSTRAINT uq_Locations_code UNIQUE (location_code),
    CONSTRAINT fk_Locations_parent FOREIGN KEY (parent_location_id)
        REFERENCES dbo.Locations (location_id),
    CONSTRAINT ck_Locations_type
        CHECK (location_type IN ('WAREHOUSE', 'ZONE', 'AISLE', 'BIN')),
    CONSTRAINT ck_Locations_active CHECK (is_active IN ('Y', 'N'))
);

-- STEP 5: Items
-- unit_weight: 3 decimals are an ASSUMPTION and not a technical fact. The source
-- holds up to 38 decimals, so some weights change. On a real project the owner of
-- the data decides this. See the README of this folder for the measured effect.
CREATE TABLE dbo.Items (
    item_id       INT             NOT NULL
        CONSTRAINT df_Items_id DEFAULT (NEXT VALUE FOR dbo.SeqItems),
    item_code     VARCHAR(20)     COLLATE Latin1_General_100_BIN2 NOT NULL,
    description   NVARCHAR(200)   NULL,
    unit_weight   DECIMAL(12, 3)  NULL,
    unit_price    DECIMAL(12, 2)  NULL,
    pack_size     INT             NOT NULL CONSTRAINT df_Items_pack DEFAULT (1),
    created_date  DATETIME2(0)    NOT NULL
        CONSTRAINT df_Items_created DEFAULT (DATETRUNC(SECOND, SYSDATETIME())),
    CONSTRAINT pk_Items PRIMARY KEY (item_id),
    CONSTRAINT uq_Items_code UNIQUE (item_code),
    CONSTRAINT ck_Items_description CHECK (DATALENGTH(description) > 0)
);

-- STEP 6: Stock
-- SQL Server ignores spaces at the end when it compares text, so 'LOT-08' and
-- 'LOT-08 ' would be one lot. The length in the unique constraint keeps them apart.
CREATE TABLE dbo.Stock (
    stock_id         INT             NOT NULL
        CONSTRAINT df_Stock_id DEFAULT (NEXT VALUE FOR dbo.SeqStock),
    item_id          INT             NOT NULL,
    location_id      INT             NOT NULL,
    lot_number       VARCHAR(30)     COLLATE Latin1_General_100_BIN2 NULL,
    lot_length       AS DATALENGTH(lot_number) PERSISTED,
    quantity         DECIMAL(12, 3)  NOT NULL CONSTRAINT df_Stock_quantity DEFAULT (0),
    last_count_date  DATETIME2(0)    NULL,
    CONSTRAINT pk_Stock PRIMARY KEY (stock_id),
    CONSTRAINT uq_Stock_item_location_lot
        UNIQUE (item_id, location_id, lot_number, lot_length),
    CONSTRAINT fk_Stock_item FOREIGN KEY (item_id) REFERENCES dbo.Items (item_id),
    CONSTRAINT fk_Stock_location FOREIGN KEY (location_id)
        REFERENCES dbo.Locations (location_id),
    CONSTRAINT ck_Stock_quantity CHECK (quantity >= 0),
    CONSTRAINT ck_Stock_lot CHECK (DATALENGTH(lot_number) > 0)
);

-- STEP 7: Orders for shipping
-- DATALENGTH > 0 refuses ''. Oracle would have stored NULL. Here '' would be a
-- third state next to a text and NULL, so the insert has to fail visibly.
CREATE TABLE dbo.ShippingOrders (
    order_id         INT            NOT NULL
        CONSTRAINT df_ShippingOrders_id DEFAULT (NEXT VALUE FOR dbo.SeqShippingOrders),
    order_number     VARCHAR(20)    COLLATE Latin1_General_100_BIN2 NOT NULL,
    customer_ref     VARCHAR(30)    COLLATE Latin1_General_100_BIN2 NOT NULL,
    status           VARCHAR(10)    COLLATE Latin1_General_100_BIN2 NOT NULL
        CONSTRAINT df_ShippingOrders_status DEFAULT ('NEW'),
    priority         INT            NULL,
    order_date       DATETIME2(0)   NOT NULL
        CONSTRAINT df_ShippingOrders_date DEFAULT (DATETRUNC(SECOND, SYSDATETIME())),
    ship_by_date     DATETIME2(0)   NULL,
    carrier_code     VARCHAR(10)    COLLATE Latin1_General_100_BIN2 NULL,
    tracking_number  VARCHAR(30)    COLLATE Latin1_General_100_BIN2 NULL,
    note             NVARCHAR(400)  NULL,
    CONSTRAINT pk_ShippingOrders PRIMARY KEY (order_id),
    CONSTRAINT uq_ShippingOrders_number UNIQUE (order_number),
    CONSTRAINT ck_ShippingOrders_status
        CHECK (status IN ('NEW', 'ALLOCATED', 'PARTIAL', 'SHIPPED', 'CANCELLED')),
    CONSTRAINT ck_ShippingOrders_number CHECK (DATALENGTH(order_number) > 0),
    CONSTRAINT ck_ShippingOrders_customer CHECK (DATALENGTH(customer_ref) > 0),
    CONSTRAINT ck_ShippingOrders_carrier CHECK (DATALENGTH(carrier_code) > 0),
    CONSTRAINT ck_ShippingOrders_tracking CHECK (DATALENGTH(tracking_number) > 0),
    CONSTRAINT ck_ShippingOrders_note CHECK (DATALENGTH(note) > 0)
);

-- STEP 8: The unique tracking number, as a filtered index and not a constraint
-- Oracle does not put a row into a unique index if all its columns are NULL, so
-- a UNIQUE constraint there allows any number of orders without a tracking number.
-- SQL Server treats NULL as a value in a unique constraint and allows it only once.
-- The second order without a tracking number would already be refused.
-- The filter leaves the NULL rows out of the index. What remains is the Oracle
-- rule: many orders without a number, but no number twice.
CREATE UNIQUE NONCLUSTERED INDEX ux_ShippingOrders_tracking
    ON dbo.ShippingOrders (tracking_number)
    WHERE tracking_number IS NOT NULL;

CREATE TABLE dbo.OrderLines (
    order_line_id  INT             NOT NULL
        CONSTRAINT df_OrderLines_id DEFAULT (NEXT VALUE FOR dbo.SeqOrderLines),
    order_id       INT             NOT NULL,
    line_no        INT             NOT NULL,
    item_id        INT             NOT NULL,
    ordered_qty    DECIMAL(12, 3)  NOT NULL,
    picked_qty     DECIMAL(12, 3)  NULL,
    CONSTRAINT pk_OrderLines PRIMARY KEY (order_line_id),
    CONSTRAINT uq_OrderLines_line UNIQUE (order_id, line_no),
    CONSTRAINT fk_OrderLines_order FOREIGN KEY (order_id)
        REFERENCES dbo.ShippingOrders (order_id),
    CONSTRAINT fk_OrderLines_item FOREIGN KEY (item_id) REFERENCES dbo.Items (item_id),
    CONSTRAINT ck_OrderLines_qty CHECK (ordered_qty > 0)
);

-- STEP 9: Picking tasks and event log
CREATE TABLE dbo.PickTasks (
    pick_task_id    INT             NOT NULL
        CONSTRAINT df_PickTasks_id DEFAULT (NEXT VALUE FOR dbo.SeqPickTasks),
    order_line_id   INT             NOT NULL,
    stock_id        INT             NOT NULL,
    quantity        DECIMAL(12, 3)  NOT NULL,
    status          VARCHAR(10)     COLLATE Latin1_General_100_BIN2 NOT NULL
        CONSTRAINT df_PickTasks_status DEFAULT ('OPEN'),
    assigned_to     VARCHAR(30)     COLLATE Latin1_General_100_BIN2 NULL,
    created_date    DATETIME2(0)    NOT NULL
        CONSTRAINT df_PickTasks_created DEFAULT (DATETRUNC(SECOND, SYSDATETIME())),
    completed_date  DATETIME2(0)    NULL,
    CONSTRAINT pk_PickTasks PRIMARY KEY (pick_task_id),
    CONSTRAINT fk_PickTasks_line FOREIGN KEY (order_line_id)
        REFERENCES dbo.OrderLines (order_line_id),
    CONSTRAINT fk_PickTasks_stock FOREIGN KEY (stock_id) REFERENCES dbo.Stock (stock_id),
    CONSTRAINT ck_PickTasks_status CHECK (status IN ('OPEN', 'DONE'))
);

CREATE TABLE dbo.EventLog (
    event_id      INT             NOT NULL
        CONSTRAINT df_EventLog_id DEFAULT (NEXT VALUE FOR dbo.SeqEventLog),
    event_date    DATETIME2(0)    NOT NULL
        CONSTRAINT df_EventLog_date DEFAULT (DATETRUNC(SECOND, SYSDATETIME())),
    event_type    VARCHAR(20)     COLLATE Latin1_General_100_BIN2 NOT NULL,
    source_name   VARCHAR(30)     COLLATE Latin1_General_100_BIN2 NULL,
    reference_id  INT             NULL,
    message       NVARCHAR(4000)  NULL,
    CONSTRAINT pk_EventLog PRIMARY KEY (event_id)
);

-- STEP 10: The four indexes of the source
CREATE INDEX ix_OrderLines_item ON dbo.OrderLines (item_id);
CREATE INDEX ix_PickTasks_line ON dbo.PickTasks (order_line_id);
CREATE INDEX ix_PickTasks_stock ON dbo.PickTasks (stock_id, status);
CREATE INDEX ix_ShippingOrders_status ON dbo.ShippingOrders (status, priority);
GO

SET NOEXEC OFF;
GO

/*
LOGIC EXPLANATION:
1. The seven key triggers are gone. A default does the same and is visible in the
   definition of the table. One difference remains: an insert that sends NULL as
   the key was filled by the Oracle trigger and fails here.
2. DATETIME2(0) holds date, time and whole seconds, which is what an Oracle DATE
   holds. DATE would cut the time off.
3. DATETRUNC is needed because DATETIME2(0) rounds. A value of 23:59:59.6 would
   become the next day, SYSDATE in Oracle never does that.
4. GTT_PICK_CANDIDATES has no counterpart. The allocation needs no table between
   its steps any more.
5. All quantities have the same type, so no calculation changes the scale by
   accident and nothing is divided as INT.
*/
