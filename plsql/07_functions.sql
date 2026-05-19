-- =============================================================
-- FILE: plsql/07_functions.sql
-- DESC: Standalone reusable functions
-- =============================================================

-- ---------------------------------------------------------------
-- 1. Generate PNR (6-char alphanumeric booking reference)
-- ---------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_generate_pnr RETURN VARCHAR2
IS
    v_chars  CONSTANT VARCHAR2(36) := 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    v_pnr    VARCHAR2(6) := '';
    v_pos    PLS_INTEGER;
BEGIN
    FOR i IN 1..6 LOOP
        v_pos := TRUNC(DBMS_RANDOM.VALUE(1, 37));
        v_pnr := v_pnr || SUBSTR(v_chars, v_pos, 1);
    END LOOP;
    RETURN v_pnr;
END fn_generate_pnr;
/

-- ---------------------------------------------------------------
-- 2. Calculate passenger age (years)
-- ---------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_get_age (
    p_dob IN DATE
) RETURN NUMBER
IS
BEGIN
    RETURN TRUNC(MONTHS_BETWEEN(SYSDATE, p_dob) / 12);
END fn_get_age;
/

-- ---------------------------------------------------------------
-- 3. Check if passport is valid (not expired)
-- ---------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_passport_valid (
    p_expiry IN DATE,
    p_months_ahead IN NUMBER DEFAULT 6
) RETURN CHAR
IS
BEGIN
    IF p_expiry >= ADD_MONTHS(SYSDATE, p_months_ahead) THEN
        RETURN 'Y';
    ELSE
        RETURN 'N';
    END IF;
END fn_passport_valid;
/

-- ---------------------------------------------------------------
-- 4. Calculate flight duration in HH:MI format
-- ---------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_flight_duration (
    p_dep IN TIMESTAMP WITH TIME ZONE,
    p_arr IN TIMESTAMP WITH TIME ZONE
) RETURN VARCHAR2
IS
    v_mins  NUMBER;
BEGIN
    v_mins := ROUND((CAST(p_arr AT TIME ZONE 'UTC' AS DATE)
                   - CAST(p_dep AT TIME ZONE 'UTC' AS DATE)) * 1440);
    RETURN LPAD(TRUNC(v_mins / 60), 2, '0') || ':' || LPAD(MOD(v_mins, 60), 2, '0');
END fn_flight_duration;
/

-- ---------------------------------------------------------------
-- 5. Get available seats on a flight for a given class
-- ---------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_available_seats (
    p_flight_id    IN NUMBER,
    p_travel_class IN VARCHAR2 DEFAULT 'ECONOMY'
) RETURN NUMBER
RESULT_CACHE RELIES_ON (bookings, flights, aircraft)
IS
    v_total    NUMBER := 0;
    v_booked   NUMBER := 0;
BEGIN
    -- Total capacity for class
    SELECT CASE p_travel_class
               WHEN 'ECONOMY'         THEN a.cap_economy
               WHEN 'PREMIUM_ECONOMY' THEN TRUNC(a.cap_economy * 0.1)  -- 10% is premium economy
               WHEN 'BUSINESS'        THEN a.cap_business
               WHEN 'FIRST'           THEN a.cap_first
               ELSE 0
           END
    INTO   v_total
    FROM   flights f
    JOIN   aircraft a ON a.aircraft_id = f.aircraft_id
    WHERE  f.flight_id = p_flight_id;

    -- Already booked (active) seats
    SELECT COUNT(*)
    INTO   v_booked
    FROM   bookings
    WHERE  flight_id    = p_flight_id
      AND  travel_class = p_travel_class
      AND  booking_status NOT IN ('CANCELLED', 'NO_SHOW');

    RETURN GREATEST(0, v_total - v_booked);
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN -1;
END fn_available_seats;
/

-- ---------------------------------------------------------------
-- 6. Format passenger full name
-- ---------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_full_name (
    p_first IN VARCHAR2,
    p_last  IN VARCHAR2
) RETURN VARCHAR2 DETERMINISTIC
IS
BEGIN
    RETURN INITCAP(TRIM(p_last)) || ', ' || INITCAP(TRIM(p_first));
END fn_full_name;
/

-- ---------------------------------------------------------------
-- 7. Validate e-mail format (basic)
-- ---------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_valid_email (
    p_email IN VARCHAR2
) RETURN CHAR DETERMINISTIC
IS
BEGIN
    IF REGEXP_LIKE(p_email, '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$') THEN
        RETURN 'Y';
    ELSE
        RETURN 'N';
    END IF;
END fn_valid_email;
/

-- ---------------------------------------------------------------
-- 8. Get current flight status description (human-readable)
-- ---------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_flight_status_label (
    p_status IN VARCHAR2
) RETURN VARCHAR2 DETERMINISTIC
IS
BEGIN
    RETURN CASE p_status
        WHEN 'SCHEDULED'  THEN 'On Time'
        WHEN 'BOARDING'   THEN 'Now Boarding'
        WHEN 'DEPARTED'   THEN 'Departed'
        WHEN 'IN_AIR'     THEN 'In Flight'
        WHEN 'LANDED'     THEN 'Landed'
        WHEN 'ARRIVED'    THEN 'Arrived at Gate'
        WHEN 'DELAYED'    THEN 'Delayed'
        WHEN 'CANCELLED'  THEN 'Cancelled'
        WHEN 'DIVERTED'   THEN 'Diverted'
        ELSE p_status
    END;
END fn_flight_status_label;
/

-- ---------------------------------------------------------------
-- 9. Generate baggage tag (format: 2-letter airline + 10 digits)
-- ---------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_generate_bag_tag (
    p_airline_iata IN CHAR
) RETURN VARCHAR2
IS
    v_tag VARCHAR2(20);
BEGIN
    v_tag := UPPER(p_airline_iata)
             || TO_CHAR(SYSTIMESTAMP, 'YYDDDHH24MISS')
             || TO_CHAR(TRUNC(DBMS_RANDOM.VALUE(10, 100)));
    RETURN SUBSTR(v_tag, 1, 20);
END fn_generate_bag_tag;
/

COMMIT;
