-- =============================================================
-- FILE: plsql/05_pkg_immigration.sql
-- DESC: Immigration & visa management —
--       record entry/exit, visa validation, transit checks
-- =============================================================

CREATE OR REPLACE PACKAGE pkg_immigration AS

    -- Record a passenger movement (entry / exit / transit)
    PROCEDURE record_movement (
        p_passenger_id      IN NUMBER,
        p_flight_id         IN NUMBER,
        p_airport_iata      IN CHAR,
        p_movement_type     IN VARCHAR2,   -- ENTRY | EXIT | TRANSIT
        p_processing_method IN VARCHAR2 DEFAULT 'MANUAL',
        p_officer_id        IN NUMBER     DEFAULT NULL
    );

    -- Refuse entry and create returnee case
    PROCEDURE refuse_entry (
        p_passenger_id  IN NUMBER,
        p_flight_id     IN NUMBER,
        p_airport_iata  IN CHAR,
        p_reason        IN VARCHAR2,
        p_notes         IN VARCHAR2 DEFAULT NULL
    );

    -- Issue / register a visa
    FUNCTION issue_visa (
        p_passenger_id      IN NUMBER,
        p_visa_type         IN VARCHAR2,
        p_issuing_iso2      IN CHAR,
        p_destination_iso2  IN CHAR,
        p_visa_number       IN VARCHAR2,
        p_issue_date        IN DATE,
        p_expiry_date       IN DATE,
        p_max_entries       IN NUMBER DEFAULT 1
    ) RETURN NUMBER;   -- returns visa_id

    -- Check if passenger has valid entry documents for a country
    FUNCTION check_entry_eligibility (
        p_passenger_id  IN NUMBER,
        p_country_iso2  IN CHAR
    ) RETURN VARCHAR2;   -- 'ELIGIBLE' | reason string

    -- Get passport & immigration history for a passenger
    FUNCTION get_travel_history (
        p_passenger_id IN NUMBER
    ) RETURN SYS_REFCURSOR;

    -- Dashboard: today's movements by airport
    FUNCTION get_today_movements (
        p_airport_iata  IN CHAR,
        p_movement_type IN VARCHAR2 DEFAULT NULL
    ) RETURN SYS_REFCURSOR;

END pkg_immigration;
/

CREATE OR REPLACE PACKAGE BODY pkg_immigration AS

    -- --------------------------------------------------------
    PROCEDURE record_movement (
        p_passenger_id      IN NUMBER,
        p_flight_id         IN NUMBER,
        p_airport_iata      IN CHAR,
        p_movement_type     IN VARCHAR2,
        p_processing_method IN VARCHAR2 DEFAULT 'MANUAL',
        p_officer_id        IN NUMBER   DEFAULT NULL
    )
    IS
        v_airport_id    NUMBER;
        v_doc_check     VARCHAR2(50);
        v_dest_country  NUMBER;
    BEGIN
        SELECT airport_id INTO v_airport_id
        FROM   airports WHERE iata_code = UPPER(p_airport_iata);

        -- On ENTRY: perform document validation
        IF UPPER(p_movement_type) = 'ENTRY' THEN
            -- Get destination country from airport
            SELECT a.country_id INTO v_dest_country
            FROM   airports a WHERE a.airport_id = v_airport_id;

            v_doc_check := pkg_passengers.validate_documents(p_passenger_id, v_dest_country);

            IF v_doc_check != 'OK' THEN
                -- Auto-refuse and create returnee case
                refuse_entry(p_passenger_id, p_flight_id, p_airport_iata, v_doc_check);
                RETURN;   -- don't insert cleared record
            END IF;

            -- Increment visa entries used
            UPDATE visa_records
            SET    entries_used = entries_used + 1
            WHERE  passenger_id           = p_passenger_id
              AND  destination_country_id = v_dest_country
              AND  status = 'VALID'
              AND  expiry_date > SYSDATE
              AND  ROWNUM = 1;
        END IF;

        INSERT INTO immigration_records (
            passenger_id, flight_id, airport_id,
            movement_type, processing_method,
            officer_id, status
        ) VALUES (
            p_passenger_id, p_flight_id, v_airport_id,
            UPPER(p_movement_type), UPPER(p_processing_method),
            p_officer_id, 'CLEARED'
        );

        COMMIT;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'Airport not found: ' || p_airport_iata);
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END record_movement;

    -- --------------------------------------------------------
    PROCEDURE refuse_entry (
        p_passenger_id  IN NUMBER,
        p_flight_id     IN NUMBER,
        p_airport_iata  IN CHAR,
        p_reason        IN VARCHAR2,
        p_notes         IN VARCHAR2 DEFAULT NULL
    )
    IS
        v_airport_id    NUMBER;
        v_country_id    NUMBER;
        v_origin_ctry   NUMBER;
    BEGIN
        SELECT airport_id, country_id INTO v_airport_id, v_country_id
        FROM   airports WHERE iata_code = UPPER(p_airport_iata);

        -- Insert a REFUSED immigration record
        INSERT INTO immigration_records (
            passenger_id, flight_id, airport_id,
            movement_type, status, remarks
        ) VALUES (
            p_passenger_id, p_flight_id, v_airport_id,
            'ENTRY', 'REFUSED',
            'Refused entry. Reason: ' || p_reason || NVL2(p_notes, ' | ' || p_notes, '')
        );

        -- Get passenger's nationality to determine where to return them
        SELECT nationality_id INTO v_origin_ctry
        FROM   passengers WHERE passenger_id = p_passenger_id;

        -- Register returnee case
        DECLARE
            v_rid NUMBER;
        BEGIN
            v_rid := pkg_returnees.register_returnee(
                p_passenger_id    => p_passenger_id,
                p_original_flight => p_flight_id,
                p_return_reason   => 'REFUSED_ENTRY',
                p_country_iso2    => (SELECT iso2_code FROM countries WHERE country_id = v_origin_ctry),
                p_notes           => 'Auto-generated from immigration refusal. Reason: ' || p_reason
            );
        END;

        COMMIT;
    END refuse_entry;

    -- --------------------------------------------------------
    FUNCTION issue_visa (
        p_passenger_id      IN NUMBER,
        p_visa_type         IN VARCHAR2,
        p_issuing_iso2      IN CHAR,
        p_destination_iso2  IN CHAR,
        p_visa_number       IN VARCHAR2,
        p_issue_date        IN DATE,
        p_expiry_date       IN DATE,
        p_max_entries       IN NUMBER DEFAULT 1
    ) RETURN NUMBER
    IS
        v_visa_id           NUMBER;
        v_issuing_id        NUMBER;
        v_destination_id    NUMBER;
        v_existing          NUMBER;
    BEGIN
        IF p_expiry_date <= p_issue_date THEN
            RAISE_APPLICATION_ERROR(-20041, 'Expiry date must be after issue date.');
        END IF;

        SELECT country_id INTO v_issuing_id
        FROM   countries WHERE iso2_code = UPPER(p_issuing_iso2);

        SELECT country_id INTO v_destination_id
        FROM   countries WHERE iso2_code = UPPER(p_destination_iso2);

        -- Check for duplicate visa number for this issuing country
        SELECT COUNT(*) INTO v_existing
        FROM   visa_records
        WHERE  visa_number         = p_visa_number
          AND  issuing_country_id  = v_issuing_id;
        IF v_existing > 0 THEN
            RAISE_APPLICATION_ERROR(-20042, 'Visa number already registered for this issuing country.');
        END IF;

        INSERT INTO visa_records (
            passenger_id, visa_type,
            issuing_country_id, destination_country_id,
            visa_number, issue_date, expiry_date, max_entries
        ) VALUES (
            p_passenger_id, UPPER(p_visa_type),
            v_issuing_id, v_destination_id,
            p_visa_number, p_issue_date, p_expiry_date,
            p_max_entries
        )
        RETURNING visa_id INTO v_visa_id;

        COMMIT;
        RETURN v_visa_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20043, 'Country code not found.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END issue_visa;

    -- --------------------------------------------------------
    FUNCTION check_entry_eligibility (
        p_passenger_id  IN NUMBER,
        p_country_iso2  IN CHAR
    ) RETURN VARCHAR2
    IS
        v_country_id NUMBER;
    BEGIN
        SELECT country_id INTO v_country_id
        FROM   countries WHERE iso2_code = UPPER(p_country_iso2);

        RETURN pkg_passengers.validate_documents(p_passenger_id, v_country_id);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'COUNTRY_NOT_FOUND';
    END check_entry_eligibility;

    -- --------------------------------------------------------
    FUNCTION get_travel_history (
        p_passenger_id IN NUMBER
    ) RETURN SYS_REFCURSOR
    IS
        v_rc SYS_REFCURSOR;
    BEGIN
        OPEN v_rc FOR
            SELECT ir.record_id,
                   ir.movement_type,
                   ap.iata_code                             AS airport,
                   ap.city,
                   c_country.iso2_code                     AS country,
                   al.iata_code || f.flight_number          AS flight_no,
                   ir.movement_timestamp,
                   ir.processing_method,
                   ir.status,
                   ir.remarks
            FROM   immigration_records ir
            JOIN   airports  ap       ON ap.airport_id   = ir.airport_id
            JOIN   countries c_country ON c_country.country_id = ap.country_id
            JOIN   flights   f        ON f.flight_id     = ir.flight_id
            JOIN   airlines  al       ON al.airline_id   = f.airline_id
            WHERE  ir.passenger_id = p_passenger_id
            ORDER  BY ir.movement_timestamp DESC;
        RETURN v_rc;
    END get_travel_history;

    -- --------------------------------------------------------
    FUNCTION get_today_movements (
        p_airport_iata  IN CHAR,
        p_movement_type IN VARCHAR2 DEFAULT NULL
    ) RETURN SYS_REFCURSOR
    IS
        v_rc SYS_REFCURSOR;
    BEGIN
        OPEN v_rc FOR
            SELECT ir.record_id,
                   ir.movement_type,
                   ir.movement_timestamp,
                   fn_full_name(p.first_name, p.last_name) AS passenger_name,
                   c_nat.iso2_code                         AS nationality,
                   ir.processing_method,
                   ir.status,
                   al.iata_code || f.flight_number          AS flight_no
            FROM   immigration_records ir
            JOIN   airports   ap     ON ap.airport_id   = ir.airport_id
            JOIN   passengers p      ON p.passenger_id  = ir.passenger_id
            JOIN   countries  c_nat  ON c_nat.country_id = p.nationality_id
            JOIN   flights    f      ON f.flight_id     = ir.flight_id
            JOIN   airlines   al     ON al.airline_id   = f.airline_id
            WHERE  ap.iata_code = UPPER(p_airport_iata)
              AND  TRUNC(ir.movement_timestamp) = TRUNC(SYSDATE)
              AND  (p_movement_type IS NULL OR ir.movement_type = UPPER(p_movement_type))
            ORDER  BY ir.movement_timestamp DESC;
        RETURN v_rc;
    END get_today_movements;

END pkg_immigration;
/

COMMIT;
