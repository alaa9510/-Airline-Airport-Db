-- =============================================================
-- FILE: plsql/01_pkg_passengers.sql
-- DESC: Passenger management — registration, updates, blacklist,
--       frequent flyer, document validation
-- =============================================================

CREATE OR REPLACE PACKAGE pkg_passengers AS

    -- -------------------------------------------------------
    -- Register a new passenger; returns new passenger_id
    -- -------------------------------------------------------
    FUNCTION register_passenger (
        p_first_name        IN VARCHAR2,
        p_last_name         IN VARCHAR2,
        p_dob               IN DATE,
        p_gender            IN CHAR,
        p_nationality_iso2  IN CHAR,
        p_passport_number   IN VARCHAR2,
        p_passport_expiry   IN DATE,
        p_passport_country  IN CHAR,
        p_email             IN VARCHAR2 DEFAULT NULL,
        p_phone             IN VARCHAR2 DEFAULT NULL
    ) RETURN NUMBER;

    -- -------------------------------------------------------
    -- Update contact details
    -- -------------------------------------------------------
    PROCEDURE update_contact (
        p_passenger_id  IN NUMBER,
        p_email         IN VARCHAR2 DEFAULT NULL,
        p_phone         IN VARCHAR2 DEFAULT NULL,
        p_address       IN VARCHAR2 DEFAULT NULL
    );

    -- -------------------------------------------------------
    -- Enroll / update frequent flyer
    -- -------------------------------------------------------
    PROCEDURE enroll_frequent_flyer (
        p_passenger_id  IN NUMBER,
        p_miles_to_add  IN NUMBER DEFAULT 0
    );

    -- -------------------------------------------------------
    -- Add miles after a completed flight
    -- -------------------------------------------------------
    PROCEDURE add_flight_miles (
        p_booking_id    IN NUMBER
    );

    -- -------------------------------------------------------
    -- Blacklist a passenger
    -- -------------------------------------------------------
    PROCEDURE blacklist_passenger (
        p_passenger_id  IN NUMBER,
        p_reason        IN VARCHAR2
    );

    -- -------------------------------------------------------
    -- Remove from blacklist (with reason)
    -- -------------------------------------------------------
    PROCEDURE unblacklist_passenger (
        p_passenger_id  IN NUMBER,
        p_reason        IN VARCHAR2
    );

    -- -------------------------------------------------------
    -- Validate travel documents before boarding
    -- Returns: 'OK' | 'PASSPORT_EXPIRED' | 'BLACKLISTED' |
    --          'VISA_REQUIRED' | 'VISA_EXPIRED'
    -- -------------------------------------------------------
    FUNCTION validate_documents (
        p_passenger_id      IN NUMBER,
        p_destination_id    IN NUMBER   -- country_id
    ) RETURN VARCHAR2;

    -- -------------------------------------------------------
    -- Get passenger profile (single row type)
    -- -------------------------------------------------------
    PROCEDURE get_passenger (
        p_passenger_id  IN  NUMBER,
        p_rec           OUT passengers%ROWTYPE
    );

END pkg_passengers;
/

-- ============================================================
-- PACKAGE BODY
-- ============================================================
CREATE OR REPLACE PACKAGE BODY pkg_passengers AS

    -- --------------------------------------------------------
    FUNCTION register_passenger (
        p_first_name        IN VARCHAR2,
        p_last_name         IN VARCHAR2,
        p_dob               IN DATE,
        p_gender            IN CHAR,
        p_nationality_iso2  IN CHAR,
        p_passport_number   IN VARCHAR2,
        p_passport_expiry   IN DATE,
        p_passport_country  IN CHAR,
        p_email             IN VARCHAR2 DEFAULT NULL,
        p_phone             IN VARCHAR2 DEFAULT NULL
    ) RETURN NUMBER
    IS
        v_passenger_id      NUMBER;
        v_nationality_id    NUMBER;
        v_pp_country_id     NUMBER;
        v_existing          NUMBER;
    BEGIN
        -- Validate email if provided
        IF p_email IS NOT NULL AND fn_valid_email(p_email) = 'N' THEN
            RAISE_APPLICATION_ERROR(-20001, 'Invalid email format: ' || p_email);
        END IF;

        -- Check passport not already registered
        SELECT COUNT(*) INTO v_existing
        FROM   passengers WHERE passport_number = p_passport_number;
        IF v_existing > 0 THEN
            RAISE_APPLICATION_ERROR(-20002, 'Passport number already registered.');
        END IF;

        -- Resolve country IDs
        SELECT country_id INTO v_nationality_id
        FROM   countries WHERE iso2_code = UPPER(p_nationality_iso2);

        SELECT country_id INTO v_pp_country_id
        FROM   countries WHERE iso2_code = UPPER(p_passport_country);

        -- Insert
        INSERT INTO passengers (
            first_name, last_name, date_of_birth, gender,
            nationality_id, passport_number, passport_expiry,
            passport_country_id, email, phone
        ) VALUES (
            TRIM(p_first_name), TRIM(p_last_name), p_dob, UPPER(p_gender),
            v_nationality_id, p_passport_number, p_passport_expiry,
            v_pp_country_id, LOWER(TRIM(p_email)), p_phone
        )
        RETURNING passenger_id INTO v_passenger_id;

        COMMIT;
        RETURN v_passenger_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20003, 'Country code not found.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END register_passenger;

    -- --------------------------------------------------------
    PROCEDURE update_contact (
        p_passenger_id  IN NUMBER,
        p_email         IN VARCHAR2 DEFAULT NULL,
        p_phone         IN VARCHAR2 DEFAULT NULL,
        p_address       IN VARCHAR2 DEFAULT NULL
    )
    IS
    BEGIN
        IF p_email IS NOT NULL AND fn_valid_email(p_email) = 'N' THEN
            RAISE_APPLICATION_ERROR(-20001, 'Invalid email format.');
        END IF;

        UPDATE passengers
        SET    email      = NVL(LOWER(TRIM(p_email)),   email),
               phone      = NVL(p_phone,                phone),
               address    = NVL(p_address,              address),
               updated_at = SYSTIMESTAMP
        WHERE  passenger_id = p_passenger_id;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20004, 'Passenger not found: ' || p_passenger_id);
        END IF;
        COMMIT;
    END update_contact;

    -- --------------------------------------------------------
    PROCEDURE enroll_frequent_flyer (
        p_passenger_id  IN NUMBER,
        p_miles_to_add  IN NUMBER DEFAULT 0
    )
    IS
        v_ff_no     VARCHAR2(20);
        v_existing  VARCHAR2(20);
    BEGIN
        SELECT frequent_flyer_no INTO v_existing
        FROM   passengers WHERE passenger_id = p_passenger_id;

        IF v_existing IS NOT NULL THEN
            -- Already enrolled, just add miles
            UPDATE passengers
            SET    ff_miles    = ff_miles + p_miles_to_add,
                   updated_at  = SYSTIMESTAMP
            WHERE  passenger_id = p_passenger_id;
        ELSE
            v_ff_no := 'FF' || LPAD(seq_freq_flyer_no.NEXTVAL, 8, '0');
            UPDATE passengers
            SET    frequent_flyer_no = v_ff_no,
                   ff_miles          = p_miles_to_add,
                   ff_tier           = 'BLUE',
                   updated_at        = SYSTIMESTAMP
            WHERE  passenger_id = p_passenger_id;
        END IF;
        COMMIT;
    END enroll_frequent_flyer;

    -- --------------------------------------------------------
    PROCEDURE add_flight_miles (
        p_booking_id IN NUMBER
    )
    IS
        v_passenger_id  NUMBER;
        v_distance_km   NUMBER;
        v_miles         NUMBER;
        v_class         VARCHAR2(20);
        v_tier          VARCHAR2(20);
    BEGIN
        SELECT b.passenger_id, f.distance_km, b.travel_class
        INTO   v_passenger_id, v_distance_km, v_class
        FROM   bookings b
        JOIN   flights  f ON f.flight_id = b.flight_id
        WHERE  b.booking_id = p_booking_id;

        -- Miles = distance * class multiplier
        v_miles := v_distance_km * 0.5394  -- km to nautical miles
                   * CASE v_class
                         WHEN 'FIRST'           THEN 2.0
                         WHEN 'BUSINESS'        THEN 1.5
                         WHEN 'PREMIUM_ECONOMY' THEN 1.25
                         ELSE                        1.0
                     END;

        UPDATE passengers
        SET    ff_miles   = ff_miles + TRUNC(v_miles),
               ff_tier    = CASE
                                WHEN ff_miles + TRUNC(v_miles) >= 100000 THEN 'PLATINUM'
                                WHEN ff_miles + TRUNC(v_miles) >= 50000  THEN 'GOLD'
                                WHEN ff_miles + TRUNC(v_miles) >= 15000  THEN 'SILVER'
                                ELSE 'BLUE'
                            END,
               updated_at = SYSTIMESTAMP
        WHERE  passenger_id = v_passenger_id;

        COMMIT;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20005, 'Booking not found: ' || p_booking_id);
    END add_flight_miles;

    -- --------------------------------------------------------
    PROCEDURE blacklist_passenger (
        p_passenger_id  IN NUMBER,
        p_reason        IN VARCHAR2
    )
    IS
    BEGIN
        UPDATE passengers
        SET    is_blacklisted  = 'Y',
               blacklist_reason = TRIM(p_reason),
               updated_at      = SYSTIMESTAMP
        WHERE  passenger_id = p_passenger_id;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20004, 'Passenger not found: ' || p_passenger_id);
        END IF;
        COMMIT;
    END blacklist_passenger;

    -- --------------------------------------------------------
    PROCEDURE unblacklist_passenger (
        p_passenger_id  IN NUMBER,
        p_reason        IN VARCHAR2
    )
    IS
    BEGIN
        UPDATE passengers
        SET    is_blacklisted   = 'N',
               blacklist_reason = 'CLEARED: ' || TRIM(p_reason),
               updated_at       = SYSTIMESTAMP
        WHERE  passenger_id = p_passenger_id;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20004, 'Passenger not found: ' || p_passenger_id);
        END IF;
        COMMIT;
    END unblacklist_passenger;

    -- --------------------------------------------------------
    FUNCTION validate_documents (
        p_passenger_id      IN NUMBER,
        p_destination_id    IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_rec           passengers%ROWTYPE;
        v_visa_count    NUMBER;
        v_nationality   NUMBER;
    BEGIN
        SELECT * INTO v_rec FROM passengers WHERE passenger_id = p_passenger_id;

        -- 1. Blacklist
        IF v_rec.is_blacklisted = 'Y' THEN
            RETURN 'BLACKLISTED';
        END IF;

        -- 2. Passport expiry (must have > 6 months)
        IF fn_passport_valid(v_rec.passport_expiry, 6) = 'N' THEN
            RETURN 'PASSPORT_EXPIRED';
        END IF;

        -- 3. Check valid visa to destination (skip if same nationality)
        IF v_rec.nationality_id != p_destination_id THEN
            SELECT COUNT(*)
            INTO   v_visa_count
            FROM   visa_records
            WHERE  passenger_id          = p_passenger_id
              AND  destination_country_id = p_destination_id
              AND  status                = 'VALID'
              AND  expiry_date           > SYSDATE;

            IF v_visa_count = 0 THEN
                RETURN 'VISA_REQUIRED';
            END IF;
        END IF;

        RETURN 'OK';

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'PASSENGER_NOT_FOUND';
    END validate_documents;

    -- --------------------------------------------------------
    PROCEDURE get_passenger (
        p_passenger_id  IN  NUMBER,
        p_rec           OUT passengers%ROWTYPE
    )
    IS
    BEGIN
        SELECT * INTO p_rec
        FROM   passengers
        WHERE  passenger_id = p_passenger_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20004, 'Passenger not found: ' || p_passenger_id);
    END get_passenger;

END pkg_passengers;
/

COMMIT;
