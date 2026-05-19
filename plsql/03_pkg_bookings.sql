-- =============================================================
-- FILE: plsql/03_pkg_bookings.sql
-- DESC: Booking engine — reservations, check-in, boarding,
--       seat assignment, cancellations, baggage
-- =============================================================

CREATE OR REPLACE PACKAGE pkg_bookings AS

    -- Create a booking; returns booking_id and PNR
    PROCEDURE create_booking (
        p_passenger_id  IN  NUMBER,
        p_flight_id     IN  NUMBER,
        p_travel_class  IN  VARCHAR2 DEFAULT 'ECONOMY',
        p_seat_number   IN  VARCHAR2 DEFAULT NULL,
        p_special_meal  IN  VARCHAR2 DEFAULT NULL,
        p_booking_id    OUT NUMBER,
        p_booking_ref   OUT VARCHAR2
    );

    -- Check in a passenger; issues boarding pass
    PROCEDURE check_in (
        p_booking_ref       IN  VARCHAR2,
        p_seat_number       IN  VARCHAR2 DEFAULT NULL,
        p_boarding_pass_id  OUT NUMBER
    );

    -- Board a passenger (gate scan)
    PROCEDURE board_passenger (
        p_boarding_pass_id IN NUMBER
    );

    -- Cancel a booking
    PROCEDURE cancel_booking (
        p_booking_ref   IN VARCHAR2,
        p_reason        IN VARCHAR2 DEFAULT NULL
    );

    -- Add baggage to a booking
    FUNCTION add_baggage (
        p_booking_ref   IN VARCHAR2,
        p_weight_kg     IN NUMBER,
        p_baggage_type  IN VARCHAR2 DEFAULT 'CHECKED'
    ) RETURN VARCHAR2;   -- returns tag number

    -- Update baggage status (e.g. for tracking scan)
    PROCEDURE update_baggage_status (
        p_tag_number    IN VARCHAR2,
        p_new_status    IN VARCHAR2,
        p_location      IN VARCHAR2 DEFAULT NULL
    );

    -- Get flight manifest for a flight
    FUNCTION get_manifest (
        p_flight_id IN NUMBER
    ) RETURN SYS_REFCURSOR;

    -- Get passenger booking details by PNR
    FUNCTION get_booking_by_pnr (
        p_booking_ref IN VARCHAR2
    ) RETURN SYS_REFCURSOR;

END pkg_bookings;
/

CREATE OR REPLACE PACKAGE BODY pkg_bookings AS

    -- Internal: generate barcode (simulated BCBP)
    FUNCTION priv_gen_barcode (
        p_booking_ref   VARCHAR2,
        p_seat          VARCHAR2,
        p_flight_number VARCHAR2
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN 'M1' || RPAD(p_booking_ref, 10)
               || RPAD(p_seat, 4)
               || RPAD(p_flight_number, 8)
               || TO_CHAR(SYSDATE, 'YYYY')
               || LPAD(TRUNC(DBMS_RANDOM.VALUE(1000000, 9999999)), 7, '0');
    END priv_gen_barcode;

    -- --------------------------------------------------------
    PROCEDURE create_booking (
        p_passenger_id  IN  NUMBER,
        p_flight_id     IN  NUMBER,
        p_travel_class  IN  VARCHAR2 DEFAULT 'ECONOMY',
        p_seat_number   IN  VARCHAR2 DEFAULT NULL,
        p_special_meal  IN  VARCHAR2 DEFAULT NULL,
        p_booking_id    OUT NUMBER,
        p_booking_ref   OUT VARCHAR2
    )
    IS
        v_avail         NUMBER;
        v_fare          NUMBER;
        v_tax           NUMBER;
        v_pnr           VARCHAR2(10);
        v_existing      NUMBER;
        v_is_blacklisted CHAR(1);
    BEGIN
        -- Security: blacklist check
        SELECT is_blacklisted INTO v_is_blacklisted
        FROM   passengers WHERE passenger_id = p_passenger_id;
        IF v_is_blacklisted = 'Y' THEN
            RAISE_APPLICATION_ERROR(-20020, 'Passenger is blacklisted and cannot book.');
        END IF;

        -- Check flight exists and has capacity
        v_avail := fn_available_seats(p_flight_id, p_travel_class);
        IF v_avail <= 0 THEN
            RAISE_APPLICATION_ERROR(-20021, 'No seats available in ' || p_travel_class || ' for this flight.');
        END IF;

        -- Check passenger not already booked on this flight
        SELECT COUNT(*) INTO v_existing
        FROM   bookings
        WHERE  passenger_id = p_passenger_id
          AND  flight_id    = p_flight_id
          AND  booking_status NOT IN ('CANCELLED');
        IF v_existing > 0 THEN
            RAISE_APPLICATION_ERROR(-20022, 'Passenger already has an active booking on this flight.');
        END IF;

        -- Seat conflict check
        IF p_seat_number IS NOT NULL THEN
            SELECT COUNT(*) INTO v_existing
            FROM   bookings
            WHERE  flight_id    = p_flight_id
              AND  seat_number  = UPPER(p_seat_number)
              AND  booking_status NOT IN ('CANCELLED');
            IF v_existing > 0 THEN
                RAISE_APPLICATION_ERROR(-20023, 'Seat ' || p_seat_number || ' is already taken.');
            END IF;
        END IF;

        -- Simplified fare calculation (in real system, plug in pricing engine)
        v_fare := CASE p_travel_class
                      WHEN 'FIRST'           THEN 2500
                      WHEN 'BUSINESS'        THEN 1200
                      WHEN 'PREMIUM_ECONOMY' THEN 600
                      ELSE                        250
                  END;
        v_tax  := ROUND(v_fare * 0.12, 2);   -- 12% tax

        -- Generate unique PNR
        LOOP
            v_pnr := fn_generate_pnr();
            SELECT COUNT(*) INTO v_existing FROM bookings WHERE booking_reference = v_pnr;
            EXIT WHEN v_existing = 0;
        END LOOP;

        INSERT INTO bookings (
            booking_reference, passenger_id, flight_id,
            travel_class, seat_number,
            base_fare, taxes, total_fare,
            payment_status, booking_status, special_meal
        ) VALUES (
            v_pnr, p_passenger_id, p_flight_id,
            UPPER(p_travel_class), UPPER(p_seat_number),
            v_fare, v_tax, v_fare + v_tax,
            'PENDING', 'CONFIRMED', UPPER(p_special_meal)
        )
        RETURNING booking_id INTO p_booking_id;

        p_booking_ref := v_pnr;
        COMMIT;

    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END create_booking;

    -- --------------------------------------------------------
    PROCEDURE check_in (
        p_booking_ref       IN  VARCHAR2,
        p_seat_number       IN  VARCHAR2 DEFAULT NULL,
        p_boarding_pass_id  OUT NUMBER
    )
    IS
        v_booking       bookings%ROWTYPE;
        v_flight        flights%ROWTYPE;
        v_gate          VARCHAR2(10);
        v_boarding_time TIMESTAMP;
        v_bp_id         NUMBER;
    BEGIN
        SELECT * INTO v_booking
        FROM   bookings
        WHERE  booking_reference = UPPER(p_booking_ref)
          AND  booking_status = 'CONFIRMED';

        SELECT * INTO v_flight
        FROM   flights WHERE flight_id = v_booking.flight_id;

        -- Can only check in between 24h and 45 min before departure
        IF SYSTIMESTAMP > v_flight.scheduled_departure - INTERVAL '45' MINUTE THEN
            RAISE_APPLICATION_ERROR(-20024, 'Check-in closed for this flight.');
        END IF;

        -- Assign or validate seat
        IF p_seat_number IS NOT NULL THEN
            UPDATE bookings
            SET    seat_number = UPPER(p_seat_number)
            WHERE  booking_id  = v_booking.booking_id;
            v_booking.seat_number := UPPER(p_seat_number);
        END IF;

        -- Determine gate
        SELECT NVL(g.gate_number, 'TBD')
        INTO   v_gate
        FROM   flights f
        LEFT   JOIN gates g ON g.gate_id = f.gate_id
        WHERE  f.flight_id = v_booking.flight_id;

        -- Boarding time = 30 min before departure
        v_boarding_time := v_flight.scheduled_departure - INTERVAL '30' MINUTE;

        -- Issue boarding pass
        INSERT INTO boarding_passes (
            booking_id, gate, boarding_time, seat_number,
            travel_class, barcode
        ) VALUES (
            v_booking.booking_id,
            v_gate,
            v_boarding_time,
            NVL(v_booking.seat_number, 'TBD'),
            v_booking.travel_class,
            priv_gen_barcode(p_booking_ref,
                             NVL(v_booking.seat_number, 'TBD'),
                             v_flight.flight_number)
        )
        RETURNING boarding_pass_id INTO p_boarding_pass_id;

        -- Update booking
        UPDATE bookings
        SET    booking_status = 'CHECKED_IN',
               checked_in_at  = SYSTIMESTAMP,
               updated_at     = SYSTIMESTAMP
        WHERE  booking_id = v_booking.booking_id;

        COMMIT;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20025, 'Booking not found or not in CONFIRMED state: ' || p_booking_ref);
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END check_in;

    -- --------------------------------------------------------
    PROCEDURE board_passenger (
        p_boarding_pass_id IN NUMBER
    )
    IS
        v_booking_id    NUMBER;
        v_flight_id     NUMBER;
        v_status        VARCHAR2(20);
    BEGIN
        SELECT bp.booking_id, b.flight_id, b.booking_status
        INTO   v_booking_id, v_flight_id, v_status
        FROM   boarding_passes bp
        JOIN   bookings b ON b.booking_id = bp.booking_id
        WHERE  bp.boarding_pass_id = p_boarding_pass_id
          AND  bp.is_valid = 'Y';

        IF v_status NOT IN ('CHECKED_IN') THEN
            RAISE_APPLICATION_ERROR(-20026, 'Cannot board: booking status is ' || v_status);
        END IF;

        -- Invalidate boarding pass (can only scan once)
        UPDATE boarding_passes
        SET    scanned_at = SYSTIMESTAMP,
               is_valid   = 'N'
        WHERE  boarding_pass_id = p_boarding_pass_id;

        -- Update booking status
        UPDATE bookings
        SET    booking_status = 'BOARDED',
               boarded_at     = SYSTIMESTAMP,
               updated_at     = SYSTIMESTAMP
        WHERE  booking_id = v_booking_id;

        COMMIT;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20027, 'Boarding pass invalid or not found: ' || p_boarding_pass_id);
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END board_passenger;

    -- --------------------------------------------------------
    PROCEDURE cancel_booking (
        p_booking_ref   IN VARCHAR2,
        p_reason        IN VARCHAR2 DEFAULT NULL
    )
    IS
        v_booking_id    NUMBER;
        v_status        VARCHAR2(20);
    BEGIN
        SELECT booking_id, booking_status
        INTO   v_booking_id, v_status
        FROM   bookings
        WHERE  booking_reference = UPPER(p_booking_ref);

        IF v_status IN ('BOARDED', 'NO_SHOW') THEN
            RAISE_APPLICATION_ERROR(-20028, 'Cannot cancel a boarded or no-show booking.');
        END IF;

        UPDATE bookings
        SET    booking_status = 'CANCELLED',
               payment_status = CASE WHEN payment_status = 'PAID' THEN 'REFUNDED' ELSE payment_status END,
               updated_at     = SYSTIMESTAMP
        WHERE  booking_id = v_booking_id;

        -- Invalidate any boarding pass
        UPDATE boarding_passes
        SET    is_valid = 'N'
        WHERE  booking_id = v_booking_id AND is_valid = 'Y';

        COMMIT;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20025, 'Booking not found: ' || p_booking_ref);
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END cancel_booking;

    -- --------------------------------------------------------
    FUNCTION add_baggage (
        p_booking_ref   IN VARCHAR2,
        p_weight_kg     IN NUMBER,
        p_baggage_type  IN VARCHAR2 DEFAULT 'CHECKED'
    ) RETURN VARCHAR2
    IS
        v_booking_id    NUMBER;
        v_airline_iata  CHAR(2);
        v_tag           VARCHAR2(20);
    BEGIN
        SELECT b.booking_id, al.iata_code
        INTO   v_booking_id, v_airline_iata
        FROM   bookings b
        JOIN   flights  f  ON f.flight_id  = b.flight_id
        JOIN   airlines al ON al.airline_id = f.airline_id
        WHERE  b.booking_reference = UPPER(p_booking_ref)
          AND  b.booking_status NOT IN ('CANCELLED');

        v_tag := fn_generate_bag_tag(v_airline_iata);

        INSERT INTO baggage (booking_id, tag_number, weight_kg, baggage_type)
        VALUES (v_booking_id, v_tag, p_weight_kg, UPPER(p_baggage_type));

        COMMIT;
        RETURN v_tag;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20025, 'Booking not found or cancelled: ' || p_booking_ref);
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END add_baggage;

    -- --------------------------------------------------------
    PROCEDURE update_baggage_status (
        p_tag_number    IN VARCHAR2,
        p_new_status    IN VARCHAR2,
        p_location      IN VARCHAR2 DEFAULT NULL
    )
    IS
    BEGIN
        UPDATE baggage
        SET    status           = UPPER(p_new_status),
               location_update  = NVL(p_location, location_update),
               last_scanned_at  = SYSTIMESTAMP
        WHERE  tag_number = UPPER(p_tag_number);

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20029, 'Baggage tag not found: ' || p_tag_number);
        END IF;
        COMMIT;
    END update_baggage_status;

    -- --------------------------------------------------------
    FUNCTION get_manifest (
        p_flight_id IN NUMBER
    ) RETURN SYS_REFCURSOR
    IS
        v_rc SYS_REFCURSOR;
    BEGIN
        OPEN v_rc FOR
            SELECT b.booking_reference,
                   b.seat_number,
                   b.travel_class,
                   fn_full_name(p.first_name, p.last_name) AS passenger_name,
                   c.iso2_code                             AS nationality,
                   p.passport_number,
                   p.passport_expiry,
                   b.special_meal,
                   p.requires_assistance,
                   b.booking_status,
                   b.checked_in_at,
                   b.boarded_at
            FROM   bookings  b
            JOIN   passengers p ON p.passenger_id = b.passenger_id
            JOIN   countries  c ON c.country_id   = p.nationality_id
            WHERE  b.flight_id = p_flight_id
              AND  b.booking_status NOT IN ('CANCELLED')
            ORDER  BY b.seat_number;
        RETURN v_rc;
    END get_manifest;

    -- --------------------------------------------------------
    FUNCTION get_booking_by_pnr (
        p_booking_ref IN VARCHAR2
    ) RETURN SYS_REFCURSOR
    IS
        v_rc SYS_REFCURSOR;
    BEGIN
        OPEN v_rc FOR
            SELECT b.booking_id,
                   b.booking_reference,
                   fn_full_name(p.first_name, p.last_name)  AS passenger_name,
                   al.iata_code || f.flight_number           AS flight_no,
                   ap_o.iata_code                           AS from_airport,
                   ap_d.iata_code                           AS to_airport,
                   f.scheduled_departure,
                   f.scheduled_arrival,
                   b.seat_number,
                   b.travel_class,
                   b.total_fare,
                   b.currency,
                   b.payment_status,
                   b.booking_status,
                   b.special_meal
            FROM   bookings  b
            JOIN   passengers p   ON p.passenger_id    = b.passenger_id
            JOIN   flights    f   ON f.flight_id        = b.flight_id
            JOIN   airlines   al  ON al.airline_id      = f.airline_id
            JOIN   airports   ap_o ON ap_o.airport_id   = f.origin_airport_id
            JOIN   airports   ap_d ON ap_d.airport_id   = f.destination_airport_id
            WHERE  b.booking_reference = UPPER(p_booking_ref);
        RETURN v_rc;
    END get_booking_by_pnr;

END pkg_bookings;
/

COMMIT;
