-- =============================================================
-- FILE: plsql/02_pkg_flights.sql
-- DESC: Flight operations — scheduling, status updates,
--       gate assignment, delay management, cancellations
-- =============================================================

CREATE OR REPLACE PACKAGE pkg_flights AS

    -- Schedule a new flight; returns flight_id
    FUNCTION schedule_flight (
        p_airline_iata      IN CHAR,
        p_flight_number     IN VARCHAR2,
        p_origin_iata       IN CHAR,
        p_dest_iata         IN CHAR,
        p_scheduled_dep     IN TIMESTAMP WITH TIME ZONE,
        p_scheduled_arr     IN TIMESTAMP WITH TIME ZONE,
        p_registration      IN VARCHAR2 DEFAULT NULL
    ) RETURN NUMBER;

    -- Assign aircraft to a flight
    PROCEDURE assign_aircraft (
        p_flight_id     IN NUMBER,
        p_registration  IN VARCHAR2
    );

    -- Assign a gate
    PROCEDURE assign_gate (
        p_flight_id     IN NUMBER,
        p_terminal      IN VARCHAR2,
        p_gate_number   IN VARCHAR2
    );

    -- Update flight status
    PROCEDURE update_status (
        p_flight_id     IN NUMBER,
        p_new_status    IN VARCHAR2,
        p_actual_time   IN TIMESTAMP WITH TIME ZONE DEFAULT NULL,
        p_reason        IN VARCHAR2                DEFAULT NULL
    );

    -- Record a delay
    PROCEDURE record_delay (
        p_flight_id     IN NUMBER,
        p_delay_minutes IN NUMBER,
        p_reason        IN VARCHAR2
    );

    -- Cancel a flight and queue refunds
    PROCEDURE cancel_flight (
        p_flight_id     IN NUMBER,
        p_reason        IN VARCHAR2
    );

    -- Get daily departure manifest (returns SYS_REFCURSOR)
    FUNCTION get_departures (
        p_airport_iata  IN CHAR,
        p_date          IN DATE DEFAULT SYSDATE
    ) RETURN SYS_REFCURSOR;

    -- Get daily arrivals manifest
    FUNCTION get_arrivals (
        p_airport_iata  IN CHAR,
        p_date          IN DATE DEFAULT SYSDATE
    ) RETURN SYS_REFCURSOR;

END pkg_flights;
/

CREATE OR REPLACE PACKAGE BODY pkg_flights AS

    -- --------------------------------------------------------
    FUNCTION schedule_flight (
        p_airline_iata      IN CHAR,
        p_flight_number     IN VARCHAR2,
        p_origin_iata       IN CHAR,
        p_dest_iata         IN CHAR,
        p_scheduled_dep     IN TIMESTAMP WITH TIME ZONE,
        p_scheduled_arr     IN TIMESTAMP WITH TIME ZONE,
        p_registration      IN VARCHAR2 DEFAULT NULL
    ) RETURN NUMBER
    IS
        v_airline_id    NUMBER;
        v_origin_id     NUMBER;
        v_dest_id       NUMBER;
        v_aircraft_id   NUMBER;
        v_flight_id     NUMBER;
    BEGIN
        -- Resolve FK values
        SELECT airline_id INTO v_airline_id
        FROM   airlines WHERE iata_code = UPPER(p_airline_iata) AND is_active = 'Y';

        SELECT airport_id INTO v_origin_id
        FROM   airports WHERE iata_code = UPPER(p_origin_iata) AND is_active = 'Y';

        SELECT airport_id INTO v_dest_id
        FROM   airports WHERE iata_code = UPPER(p_dest_iata) AND is_active = 'Y';

        IF p_registration IS NOT NULL THEN
            SELECT aircraft_id INTO v_aircraft_id
            FROM   aircraft WHERE registration = UPPER(p_registration) AND status = 'ACTIVE';
        END IF;

        -- Validate timing
        IF p_scheduled_arr <= p_scheduled_dep THEN
            RAISE_APPLICATION_ERROR(-20010, 'Arrival must be after departure.');
        END IF;

        INSERT INTO flights (
            airline_id, flight_number,
            origin_airport_id, destination_airport_id,
            aircraft_id,
            scheduled_departure, scheduled_arrival,
            flight_duration_min
        ) VALUES (
            v_airline_id, UPPER(TRIM(p_flight_number)),
            v_origin_id, v_dest_id,
            v_aircraft_id,
            p_scheduled_dep, p_scheduled_arr,
            ROUND((CAST(p_scheduled_arr AT TIME ZONE 'UTC' AS DATE)
                 - CAST(p_scheduled_dep AT TIME ZONE 'UTC' AS DATE)) * 1440)
        )
        RETURNING flight_id INTO v_flight_id;

        COMMIT;
        RETURN v_flight_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20011, 'Airline, airport, or aircraft not found.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END schedule_flight;

    -- --------------------------------------------------------
    PROCEDURE assign_aircraft (
        p_flight_id     IN NUMBER,
        p_registration  IN VARCHAR2
    )
    IS
        v_aircraft_id NUMBER;
    BEGIN
        SELECT aircraft_id INTO v_aircraft_id
        FROM   aircraft
        WHERE  registration = UPPER(p_registration) AND status = 'ACTIVE';

        UPDATE flights
        SET    aircraft_id = v_aircraft_id,
               updated_at  = SYSTIMESTAMP
        WHERE  flight_id = p_flight_id;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20012, 'Flight not found: ' || p_flight_id);
        END IF;
        COMMIT;
    END assign_aircraft;

    -- --------------------------------------------------------
    PROCEDURE assign_gate (
        p_flight_id     IN NUMBER,
        p_terminal      IN VARCHAR2,
        p_gate_number   IN VARCHAR2
    )
    IS
        v_gate_id       NUMBER;
        v_airport_id    NUMBER;
    BEGIN
        -- Determine airport from flight origin
        SELECT origin_airport_id INTO v_airport_id
        FROM   flights WHERE flight_id = p_flight_id;

        SELECT gate_id INTO v_gate_id
        FROM   gates
        WHERE  airport_id   = v_airport_id
          AND  terminal     = UPPER(p_terminal)
          AND  gate_number  = UPPER(p_gate_number)
          AND  status       = 'AVAILABLE';

        UPDATE flights
        SET    gate_id     = v_gate_id,
               updated_at  = SYSTIMESTAMP
        WHERE  flight_id   = p_flight_id;

        -- Mark gate as occupied
        UPDATE gates
        SET    status = 'OCCUPIED'
        WHERE  gate_id = v_gate_id;

        COMMIT;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20013, 'Gate not available or flight not found.');
    END assign_gate;

    -- --------------------------------------------------------
    PROCEDURE update_status (
        p_flight_id     IN NUMBER,
        p_new_status    IN VARCHAR2,
        p_actual_time   IN TIMESTAMP WITH TIME ZONE DEFAULT NULL,
        p_reason        IN VARCHAR2                DEFAULT NULL
    )
    IS
        v_gate_id   NUMBER;
    BEGIN
        -- Capture gate_id before update (to free it on ARRIVED)
        SELECT gate_id INTO v_gate_id
        FROM   flights WHERE flight_id = p_flight_id;

        UPDATE flights
        SET    status           = UPPER(p_new_status),
               actual_departure = CASE WHEN UPPER(p_new_status) = 'DEPARTED' THEN p_actual_time ELSE actual_departure END,
               actual_arrival   = CASE WHEN UPPER(p_new_status) IN ('LANDED','ARRIVED') THEN p_actual_time ELSE actual_arrival END,
               delay_reason     = NVL(p_reason, delay_reason),
               updated_at       = SYSTIMESTAMP
        WHERE  flight_id = p_flight_id;

        -- Free the gate when the plane has departed
        IF UPPER(p_new_status) = 'DEPARTED' AND v_gate_id IS NOT NULL THEN
            UPDATE gates SET status = 'AVAILABLE' WHERE gate_id = v_gate_id;
        END IF;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20012, 'Flight not found: ' || p_flight_id);
        END IF;
        COMMIT;
    END update_status;

    -- --------------------------------------------------------
    PROCEDURE record_delay (
        p_flight_id     IN NUMBER,
        p_delay_minutes IN NUMBER,
        p_reason        IN VARCHAR2
    )
    IS
    BEGIN
        IF p_delay_minutes <= 0 THEN
            RAISE_APPLICATION_ERROR(-20014, 'Delay must be positive.');
        END IF;

        UPDATE flights
        SET    delay_minutes = p_delay_minutes,
               delay_reason  = TRIM(p_reason),
               status        = 'DELAYED',
               updated_at    = SYSTIMESTAMP
        WHERE  flight_id = p_flight_id
          AND  status NOT IN ('DEPARTED','IN_AIR','LANDED','ARRIVED','CANCELLED');

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20015, 'Cannot delay this flight (not found or already departed/cancelled).');
        END IF;
        COMMIT;
    END record_delay;

    -- --------------------------------------------------------
    PROCEDURE cancel_flight (
        p_flight_id IN NUMBER,
        p_reason    IN VARCHAR2
    )
    IS
        CURSOR c_bookings IS
            SELECT booking_id FROM bookings
            WHERE  flight_id = p_flight_id
              AND  booking_status NOT IN ('CANCELLED','NO_SHOW');
    BEGIN
        -- Cancel the flight
        UPDATE flights
        SET    status       = 'CANCELLED',
               delay_reason = TRIM(p_reason),
               updated_at   = SYSTIMESTAMP
        WHERE  flight_id = p_flight_id
          AND  status NOT IN ('DEPARTED','IN_AIR','LANDED','ARRIVED','CANCELLED');

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20016, 'Cannot cancel flight (not found or already in progress).');
        END IF;

        -- Mark all active bookings as cancelled and flag for refund
        FOR rec IN c_bookings LOOP
            UPDATE bookings
            SET    booking_status = 'CANCELLED',
                   payment_status = 'REFUNDED',
                   updated_at     = SYSTIMESTAMP
            WHERE  booking_id = rec.booking_id;
        END LOOP;

        COMMIT;
    END cancel_flight;

    -- --------------------------------------------------------
    FUNCTION get_departures (
        p_airport_iata  IN CHAR,
        p_date          IN DATE DEFAULT SYSDATE
    ) RETURN SYS_REFCURSOR
    IS
        v_rc SYS_REFCURSOR;
    BEGIN
        OPEN v_rc FOR
            SELECT f.flight_id,
                   al.iata_code || f.flight_number       AS flight_no,
                   ap_dest.iata_code                     AS destination,
                   ap_dest.city                          AS destination_city,
                   f.scheduled_departure,
                   f.actual_departure,
                   f.delay_minutes,
                   fn_flight_status_label(f.status)      AS status,
                   g.terminal,
                   g.gate_number,
                   a.model                               AS aircraft_type
            FROM   flights  f
            JOIN   airlines  al  ON al.airline_id  = f.airline_id
            JOIN   airports  ap_orig ON ap_orig.airport_id = f.origin_airport_id
            JOIN   airports  ap_dest ON ap_dest.airport_id = f.destination_airport_id
            LEFT   JOIN gates    g   ON g.gate_id   = f.gate_id
            LEFT   JOIN aircraft a   ON a.aircraft_id = f.aircraft_id
            WHERE  ap_orig.iata_code = UPPER(p_airport_iata)
              AND  TRUNC(CAST(f.scheduled_departure AT TIME ZONE 'UTC' AS DATE)) = TRUNC(p_date)
            ORDER  BY f.scheduled_departure;
        RETURN v_rc;
    END get_departures;

    -- --------------------------------------------------------
    FUNCTION get_arrivals (
        p_airport_iata  IN CHAR,
        p_date          IN DATE DEFAULT SYSDATE
    ) RETURN SYS_REFCURSOR
    IS
        v_rc SYS_REFCURSOR;
    BEGIN
        OPEN v_rc FOR
            SELECT f.flight_id,
                   al.iata_code || f.flight_number       AS flight_no,
                   ap_orig.iata_code                     AS origin,
                   ap_orig.city                          AS origin_city,
                   f.scheduled_arrival,
                   f.actual_arrival,
                   f.delay_minutes,
                   fn_flight_status_label(f.status)      AS status,
                   g.terminal,
                   g.gate_number,
                   a.model                               AS aircraft_type
            FROM   flights  f
            JOIN   airlines  al     ON al.airline_id   = f.airline_id
            JOIN   airports  ap_orig ON ap_orig.airport_id = f.origin_airport_id
            JOIN   airports  ap_dest ON ap_dest.airport_id = f.destination_airport_id
            LEFT   JOIN gates    g  ON g.gate_id    = f.gate_id
            LEFT   JOIN aircraft a  ON a.aircraft_id = f.aircraft_id
            WHERE  ap_dest.iata_code = UPPER(p_airport_iata)
              AND  TRUNC(CAST(f.scheduled_arrival AT TIME ZONE 'UTC' AS DATE)) = TRUNC(p_date)
            ORDER  BY f.scheduled_arrival;
        RETURN v_rc;
    END get_arrivals;

END pkg_flights;
/

COMMIT;
