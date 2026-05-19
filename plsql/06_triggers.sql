-- =============================================================
-- FILE: plsql/06_triggers.sql
-- DESC: All database triggers:
--       - Audit triggers (change-data-capture)
--       - Business rule triggers
--       - Security triggers
-- =============================================================

-- ---------------------------------------------------------------
-- HELPER: Internal procedure to write to audit_log
-- (Called from all audit triggers to avoid code duplication)
-- ---------------------------------------------------------------
CREATE OR REPLACE PROCEDURE prc_write_audit (
    p_table     IN VARCHAR2,
    p_operation IN VARCHAR2,
    p_record_id IN NUMBER,
    p_old_json  IN CLOB,
    p_new_json  IN CLOB
)
IS
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    INSERT INTO audit_log (
        table_name, operation, record_id,
        old_values, new_values
    ) VALUES (
        p_table, p_operation, p_record_id,
        p_old_json, p_new_json
    );
    COMMIT;
END prc_write_audit;
/

-- ===============================================================
-- AUDIT TRIGGERS
-- ===============================================================

-- ---------------------------------------------------------------
-- PASSENGERS audit
-- ---------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_audit_passengers
AFTER INSERT OR UPDATE OR DELETE ON passengers
FOR EACH ROW
DECLARE
    v_op   VARCHAR2(10);
    v_id   NUMBER;
    v_old  CLOB;
    v_new  CLOB;
BEGIN
    v_op  := CASE WHEN INSERTING THEN 'INSERT'
                  WHEN UPDATING THEN 'UPDATE'
                  ELSE 'DELETE' END;
    v_id  := NVL(:NEW.passenger_id, :OLD.passenger_id);

    -- Build simple JSON blobs (using string concat for Oracle portability)
    IF DELETING OR UPDATING THEN
        v_old := '{"passenger_id":' || :OLD.passenger_id
              || ',"passport_number":"' || :OLD.passport_number || '"'
              || ',"is_blacklisted":"' || :OLD.is_blacklisted || '"'
              || ',"ff_tier":"' || :OLD.ff_tier || '"'
              || ',"ff_miles":' || :OLD.ff_miles || '}';
    END IF;
    IF INSERTING OR UPDATING THEN
        v_new := '{"passenger_id":' || :NEW.passenger_id
              || ',"passport_number":"' || :NEW.passport_number || '"'
              || ',"is_blacklisted":"' || :NEW.is_blacklisted || '"'
              || ',"ff_tier":"' || :NEW.ff_tier || '"'
              || ',"ff_miles":' || :NEW.ff_miles || '}';
    END IF;

    prc_write_audit('PASSENGERS', v_op, v_id, v_old, v_new);
END trg_audit_passengers;
/

-- ---------------------------------------------------------------
-- BOOKINGS audit
-- ---------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_audit_bookings
AFTER INSERT OR UPDATE OR DELETE ON bookings
FOR EACH ROW
DECLARE
    v_op   VARCHAR2(10);
    v_id   NUMBER;
    v_old  CLOB;
    v_new  CLOB;
BEGIN
    v_op := CASE WHEN INSERTING THEN 'INSERT'
                 WHEN UPDATING THEN 'UPDATE'
                 ELSE 'DELETE' END;
    v_id := NVL(:NEW.booking_id, :OLD.booking_id);

    IF DELETING OR UPDATING THEN
        v_old := '{"booking_id":' || :OLD.booking_id
              || ',"booking_reference":"' || :OLD.booking_reference || '"'
              || ',"booking_status":"' || :OLD.booking_status || '"'
              || ',"payment_status":"' || :OLD.payment_status || '"'
              || ',"total_fare":' || :OLD.total_fare || '}';
    END IF;
    IF INSERTING OR UPDATING THEN
        v_new := '{"booking_id":' || :NEW.booking_id
              || ',"booking_reference":"' || :NEW.booking_reference || '"'
              || ',"booking_status":"' || :NEW.booking_status || '"'
              || ',"payment_status":"' || :NEW.payment_status || '"'
              || ',"total_fare":' || :NEW.total_fare || '}';
    END IF;

    prc_write_audit('BOOKINGS', v_op, v_id, v_old, v_new);
END trg_audit_bookings;
/

-- ---------------------------------------------------------------
-- RETURNEES audit
-- ---------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_audit_returnees
AFTER INSERT OR UPDATE OR DELETE ON returnees
FOR EACH ROW
DECLARE
    v_op   VARCHAR2(10);
    v_id   NUMBER;
    v_old  CLOB;
    v_new  CLOB;
BEGIN
    v_op := CASE WHEN INSERTING THEN 'INSERT'
                 WHEN UPDATING THEN 'UPDATE'
                 ELSE 'DELETE' END;
    v_id := NVL(:NEW.returnee_id, :OLD.returnee_id);

    IF DELETING OR UPDATING THEN
        v_old := '{"returnee_id":' || :OLD.returnee_id
              || ',"passenger_id":' || :OLD.passenger_id
              || ',"status":"' || :OLD.status || '"'
              || ',"return_reason":"' || :OLD.return_reason || '"'
              || ',"deportation_order":"' || NVL(:OLD.deportation_order,'null') || '"'
              || '}';
    END IF;
    IF INSERTING OR UPDATING THEN
        v_new := '{"returnee_id":' || :NEW.returnee_id
              || ',"passenger_id":' || :NEW.passenger_id
              || ',"status":"' || :NEW.status || '"'
              || ',"return_reason":"' || :NEW.return_reason || '"'
              || ',"deportation_order":"' || NVL(:NEW.deportation_order,'null') || '"'
              || '}';
    END IF;

    prc_write_audit('RETURNEES', v_op, v_id, v_old, v_new);
END trg_audit_returnees;
/

-- ---------------------------------------------------------------
-- FLIGHTS audit
-- ---------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_audit_flights
AFTER UPDATE ON flights
FOR EACH ROW
DECLARE
    v_old CLOB;
    v_new CLOB;
BEGIN
    -- Only audit status changes (not trivial updated_at changes)
    IF :OLD.status != :NEW.status
       OR :OLD.delay_minutes != :NEW.delay_minutes
       OR :OLD.aircraft_id IS DISTINCT FROM :NEW.aircraft_id
    THEN
        v_old := '{"flight_id":' || :OLD.flight_id
              || ',"status":"' || :OLD.status || '"'
              || ',"delay_minutes":' || NVL(:OLD.delay_minutes, 0) || '}';
        v_new := '{"flight_id":' || :NEW.flight_id
              || ',"status":"' || :NEW.status || '"'
              || ',"delay_minutes":' || NVL(:NEW.delay_minutes, 0) || '}';
        prc_write_audit('FLIGHTS', 'UPDATE', :NEW.flight_id, v_old, v_new);
    END IF;
END trg_audit_flights;
/

-- ===============================================================
-- BUSINESS RULE TRIGGERS
-- ===============================================================

-- ---------------------------------------------------------------
-- BRT-1: Prevent deletion of passengers who have active bookings
-- ---------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_prevent_passenger_delete
BEFORE DELETE ON passengers
FOR EACH ROW
DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM   bookings
    WHERE  passenger_id  = :OLD.passenger_id
      AND  booking_status NOT IN ('CANCELLED');
    IF v_count > 0 THEN
        RAISE_APPLICATION_ERROR(-20050,
            'Cannot delete passenger ' || :OLD.passenger_id
            || ': has ' || v_count || ' active booking(s).');
    END IF;
END trg_prevent_passenger_delete;
/

-- ---------------------------------------------------------------
-- BRT-2: Prevent overbooking — validate before booking INSERT
-- ---------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_prevent_overbooking
BEFORE INSERT ON bookings
FOR EACH ROW
DECLARE
    v_avail NUMBER;
BEGIN
    v_avail := fn_available_seats(:NEW.flight_id, :NEW.travel_class);
    IF v_avail <= 0 THEN
        RAISE_APPLICATION_ERROR(-20051,
            'Overbooking prevented: no seats available in '
            || :NEW.travel_class || ' for flight ' || :NEW.flight_id);
    END IF;
END trg_prevent_overbooking;
/

-- ---------------------------------------------------------------
-- BRT-3: Auto-set booking updated_at on any change
-- ---------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_bookings_updated_at
BEFORE UPDATE ON bookings
FOR EACH ROW
BEGIN
    :NEW.updated_at := SYSTIMESTAMP;
END trg_bookings_updated_at;
/

-- ---------------------------------------------------------------
-- BRT-4: Auto-set passengers updated_at
-- ---------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_passengers_updated_at
BEFORE UPDATE ON passengers
FOR EACH ROW
BEGIN
    :NEW.updated_at := SYSTIMESTAMP;
END trg_passengers_updated_at;
/

-- ---------------------------------------------------------------
-- BRT-5: Auto-set flights updated_at
-- ---------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_flights_updated_at
BEFORE UPDATE ON flights
FOR EACH ROW
BEGIN
    :NEW.updated_at := SYSTIMESTAMP;
END trg_flights_updated_at;
/

-- ---------------------------------------------------------------
-- BRT-6: Auto-set returnees updated_at
-- ---------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_returnees_updated_at
BEFORE UPDATE ON returnees
FOR EACH ROW
BEGIN
    :NEW.updated_at := SYSTIMESTAMP;
    :NEW.created_by := NVL(:OLD.created_by, USER);
END trg_returnees_updated_at;
/

-- ---------------------------------------------------------------
-- BRT-7: Validate passport expiry on new bookings
--        (must not be expired at booking time)
-- ---------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_validate_passport_on_booking
BEFORE INSERT ON bookings
FOR EACH ROW
DECLARE
    v_passport_expiry DATE;
    v_flight_dep      TIMESTAMP WITH TIME ZONE;
BEGIN
    SELECT p.passport_expiry, f.scheduled_departure
    INTO   v_passport_expiry, v_flight_dep
    FROM   passengers p
    JOIN   flights    f ON f.flight_id = :NEW.flight_id
    WHERE  p.passenger_id = :NEW.passenger_id;

    -- Passport must be valid at least 6 months beyond departure date
    IF v_passport_expiry < CAST(v_flight_dep AS DATE) + 180 THEN
        RAISE_APPLICATION_ERROR(-20052,
            'Passenger passport expires too soon for this booking. '
            || 'Must be valid 6 months beyond travel date.');
    END IF;
END trg_validate_passport_on_booking;
/

-- ---------------------------------------------------------------
-- BRT-8: Prevent cancellation of audit_log records
-- ---------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_protect_audit_log
BEFORE UPDATE OR DELETE ON audit_log
FOR EACH ROW
BEGIN
    RAISE_APPLICATION_ERROR(-20099,
        'SECURITY VIOLATION: audit_log records cannot be modified or deleted.');
END trg_protect_audit_log;
/

-- ---------------------------------------------------------------
-- BRT-9: Auto-mark expired visas nightly (called via scheduler)
--        This trigger updates on query — use a scheduled job instead
--        Provided here as a reference procedure
-- ---------------------------------------------------------------
CREATE OR REPLACE PROCEDURE prc_expire_visas AS
BEGIN
    UPDATE visa_records
    SET    status = 'EXPIRED'
    WHERE  expiry_date < SYSDATE
      AND  status = 'VALID';
    COMMIT;
END prc_expire_visas;
/

-- Schedule nightly visa expiry (Oracle DBMS_SCHEDULER)
BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'JOB_EXPIRE_VISAS',
        job_type        => 'STORED_PROCEDURE',
        job_action      => 'prc_expire_visas',
        start_date      => TRUNC(SYSDATE + 1),
        repeat_interval => 'FREQ=DAILY; BYHOUR=0; BYMINUTE=5',
        enabled         => TRUE,
        comments        => 'Nightly job to mark expired visas'
    );
END;
/

COMMIT;
