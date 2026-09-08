/*
===============================================================================
FILE NAME:    04-Package-Specification.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
DESCRIPTION:  Public part of the package PKG_WAREHOUSE.
===============================================================================
1. GOAL:       Declare what other code may call.
2. TABLES:     None, this file only declares.
3. LOGIC:      - Declare the constants and exceptions.
               - Declare four functions and eight procedures.
===============================================================================
*/

-- STEP 1: The public interface
CREATE OR REPLACE PACKAGE pkg_warehouse AS

    c_status_new        CONSTANT VARCHAR2(10) := 'NEW';
    c_status_allocated  CONSTANT VARCHAR2(10) := 'ALLOCATED';
    c_status_partial    CONSTANT VARCHAR2(10) := 'PARTIAL';
    c_status_shipped    CONSTANT VARCHAR2(10) := 'SHIPPED';

    -- Functions
    FUNCTION get_available_qty(p_item_id IN NUMBER) RETURN NUMBER;
    FUNCTION get_order_status(p_order_number IN VARCHAR2) RETURN VARCHAR2;
    FUNCTION get_last_order_id RETURN NUMBER;
    FUNCTION get_next_task(p_user IN VARCHAR2) RETURN NUMBER;

    -- Procedures
    PROCEDURE log_event(p_type IN VARCHAR2, p_source IN VARCHAR2,
                        p_reference_id IN NUMBER, p_message IN VARCHAR2);
    PROCEDURE create_order(p_order_number IN VARCHAR2, p_customer_ref IN VARCHAR2,
                           p_carrier_code IN VARCHAR2, p_note IN VARCHAR2,
                           p_order_id OUT NUMBER);
    PROCEDURE add_order_line(p_order_id IN NUMBER, p_item_code IN VARCHAR2,
                             p_quantity IN NUMBER);
    PROCEDURE allocate_order(p_order_id IN NUMBER);
    PROCEDURE allocate_open_orders(p_max_orders IN NUMBER);
    PROCEDURE confirm_pick(p_pick_task_id IN NUMBER, p_user IN VARCHAR2);
    PROCEDURE upsert_stock(p_item_id IN NUMBER, p_location_id IN NUMBER,
                           p_lot_number IN VARCHAR2, p_quantity IN NUMBER);
    PROCEDURE close_completed_orders(p_closed_count OUT NUMBER);

END pkg_warehouse;
/

SHOW ERRORS

/*
LOGIC EXPLANATION:
1. The specification is a contract. The body can change without recompiling the
   code that calls it. SQL Server has nothing that corresponds to this.
2. The constants are visible to every caller. T-SQL has no shared constants, so
   the target needs another place for them.
*/
