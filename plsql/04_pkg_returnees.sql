-- =============================================================
-- FILE: plsql/04_pkg_returnees.sql
-- DESC: Returnee & deportation management —
--       registration, detention, escort, return flight booking
-- =============================================================

CREATE OR REPLACE PACKAGE pkg_returnees AS

    -- Register a new returnee case; returns returnee_id
    FUNCTION register_returnee (
        p_passenger_id      IN NUMBER,
        p_original_flight   IN NUMBER,
        p_return_reason     IN VARCHAR2,
        p_country_iso2      IN CHAR,        -- country to be returned to
        p_deportation_order IN VARCHAR2 DEFAULT NULL,
        p_escort_required   IN CHAR        DEFAULT 'N',
        p_escort_details    IN VARCHAR2    DEFAULT NULL,
        p_notes             IN VARCHAR2    DEFAULT NULL
    ) RETURN NUMBER;

    -- Start detention (log timestamp & location)
    PROCEDURE start_detention (
        p_returnee_id       IN NUMBER,
        p_location          IN VARCHAR2
    );

    -- End detention / release
    PROCEDURE end_detention (
        p_returnee_id   IN NUMBER,
        p_notes         IN VARCHAR2 DEFAULT NULL
    );

    -- Assign a return flight
    PROCEDURE assign_return_flight (
        p_returnee_id       IN NUMBER,
        p_return_flight_id  IN NUMBER
    );

    -- Mark as returned / departed
    PROCEDURE mark_returned (
        p_returnee_id   IN NUMBER
    );

    -- Get all active cases (status NOT IN ('RETURNED','RELEASED'))
    FUNCTION get_active_cases RETURN SYS_REFCURSOR;

    -- Get full case history for a passenger
    FUNCTION get_case_history (
        p_passenger_id IN NUMBER
    ) RETURN SYS_REFCURSOR;

    -- Count cases by reason (for statistics)
    FUNCTION get_stats_by_reason (
        p_from_date IN DATE DEFAULT TRUNC(SYSDATE, 'YYYY'),
        p_to_date   IN DATE DEFAULT SYSDATE
    ) RETURN SYS_REFCURSOR;

END pkg_returnees;
/

CREATE OR REPLACE PACKAGE BODY pkg_returnees AS

    -- --------------------------------------------------------
    FUNCTION register_returnee (
        p_passenger_id      IN NUMBER,
        p_original_flight   IN NUMBER,
        p_return_reason     IN VARCHAR2,
        p_country_iso2      IN CHAR,
        p_deportation_order IN VARCHAR2 DEFAULT NULL,
        p_escort_required   IN CHAR     DEFAULT 'N',
        p_escort_details    IN VARCHAR2 DEFAULT NULL,
        p_notes             IN VARCHAR2 DEFAULT NULL
    ) RETURN NUMBER
    IS
        v_returnee_id   NUMBER;
        v_country_id    NUMBER;
        v_existing      NUMBER;
    BEGIN
        -- Validate passenger exists
        SELECT COUNT(*) INTO v_existing FROM passengers WHERE passenger_id = p_passenger_id;
        IF v_existing = 0 THEN
            RAISE_APPLICATION_ERROR(-20030, 'Passenger not found: ' || p_passenger_id);
        END IF;

        -- Resolve destination country
        SELECT country_id INTO v_country_id
        FROM   countries WHERE iso2_code = UPPER(p_country_iso2);

        -- Check for duplicate active case
        SELECT COUNT(*) INTO v_existing
        FROM   returnees
        WHERE  passenger_id       = p_passenger_id
          AND  original_flight_id = p_original_flight
          AND  status NOT IN ('RETURNED', 'RELEASED');
        IF v_existing > 0 THEN
            RAISE_APPLICATION_ERROR(-20031, 'An active returnee case already exists for this passenger/flight.');
        END IF;

        INSERT INTO returnees (
            passenger_id, original_flight_id, return_reason,
            country_to_return, deportation_order,
            escort_required, escort_details,
            notes, status
        ) VALUES (
            p_passenger_id, p_original_flight, UPPER(p_return_reason),
            v_country_id, p_deportation_order,
            UPPER(NVL(p_escort_required, 'N')), p_escort_details,
            p_notes, 'PENDING'
        )
        RETURNING returnee_id INTO v_returnee_id;

        -- Automatically update the immigration record status to REFUSED/DEPORTED
        UPDATE immigration_records
        SET    status  = CASE WHEN UPPER(p_return_reason) = 'DEPORTATION' THEN 'DEPORTED' ELSE 'REFUSED' END,
               remarks = NVL(remarks, '') || ' | Returnee case #' || v_returnee_id
        WHERE  passenger_id = p_passenger_id
          AND  flight_id    = p_original_flight;

        COMMIT;
        RETURN v_returnee_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20032, 'Country code not found: ' || p_country_iso2);
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END register_returnee;

    -- --------------------------------------------------------
    PROCEDURE start_detention (
        p_returnee_id   IN NUMBER,
        p_location      IN VARCHAR2
    )
    IS
    BEGIN
        UPDATE returnees
        SET    status             = 'DETAINED',
               detention_start   = SYSTIMESTAMP,
               detention_location = TRIM(p_location),
               updated_at        = SYSTIMESTAMP
        WHERE  returnee_id = p_returnee_id
          AND  status = 'PENDING';

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20033, 'Returnee case not found or not in PENDING state: ' || p_returnee_id);
        END IF;
        COMMIT;
    END start_detention;

    -- --------------------------------------------------------
    PROCEDURE end_detention (
        p_returnee_id   IN NUMBER,
        p_notes         IN VARCHAR2 DEFAULT NULL
    )
    IS
    BEGIN
        UPDATE returnees
        SET    status           = 'RELEASED',
               detention_end   = SYSTIMESTAMP,
               notes           = NVL(p_notes, notes),
               updated_at      = SYSTIMESTAMP
        WHERE  returnee_id = p_returnee_id
          AND  status = 'DETAINED';

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20033, 'Case not found or not in DETAINED state: ' || p_returnee_id);
        END IF;
        COMMIT;
    END end_detention;

    -- --------------------------------------------------------
    PROCEDURE assign_return_flight (
        p_returnee_id       IN NUMBER,
        p_return_flight_id  IN NUMBER
    )
    IS
        v_flight_count NUMBER;
    BEGIN
        -- Verify flight exists and is scheduled
        SELECT COUNT(*) INTO v_flight_count
        FROM   flights
        WHERE  flight_id = p_return_flight_id
          AND  status NOT IN ('CANCELLED', 'ARRIVED');
        IF v_flight_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20034, 'Return flight not valid or cancelled.');
        END IF;

        UPDATE returnees
        SET    return_flight_id = p_return_flight_id,
               status           = 'ESCORTED',
               updated_at       = SYSTIMESTAMP
        WHERE  returnee_id = p_returnee_id
          AND  status IN ('PENDING', 'DETAINED');

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20033, 'Returnee case not eligible for flight assignment: ' || p_returnee_id);
        END IF;
        COMMIT;
    END assign_return_flight;

    -- --------------------------------------------------------
    PROCEDURE mark_returned (
        p_returnee_id IN NUMBER
    )
    IS
    BEGIN
        UPDATE returnees
        SET    status     = 'RETURNED',
               updated_at = SYSTIMESTAMP
        WHERE  returnee_id = p_returnee_id
          AND  status = 'ESCORTED';

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20033, 'Case not found or not in ESCORTED state: ' || p_returnee_id);
        END IF;
        COMMIT;
    END mark_returned;

    -- --------------------------------------------------------
    FUNCTION get_active_cases RETURN SYS_REFCURSOR
    IS
        v_rc SYS_REFCURSOR;
    BEGIN
        OPEN v_rc FOR
            SELECT r.returnee_id,
                   fn_full_name(p.first_name, p.last_name)  AS passenger_name,
                   c_nat.iso2_code                          AS nationality,
                   r.return_reason,
                   r.status,
                   r.detention_start,
                   r.detention_location,
                   c_ret.country_name                       AS return_to_country,
                   r.escort_required,
                   r.deportation_order,
                   al.iata_code || f.flight_number          AS original_flight,
                   f.scheduled_departure                    AS flight_arrival_date,
                   r.notes
            FROM   returnees  r
            JOIN   passengers p    ON p.passenger_id  = r.passenger_id
            JOIN   countries  c_nat ON c_nat.country_id = p.nationality_id
            JOIN   countries  c_ret ON c_ret.country_id = r.country_to_return
            JOIN   flights    f    ON f.flight_id       = r.original_flight_id
            JOIN   airlines   al   ON al.airline_id     = f.airline_id
            WHERE  r.status NOT IN ('RETURNED', 'RELEASED')
            ORDER  BY r.created_at DESC;
        RETURN v_rc;
    END get_active_cases;

    -- --------------------------------------------------------
    FUNCTION get_case_history (
        p_passenger_id IN NUMBER
    ) RETURN SYS_REFCURSOR
    IS
        v_rc SYS_REFCURSOR;
    BEGIN
        OPEN v_rc FOR
            SELECT r.returnee_id,
                   r.return_reason,
                   r.status,
                   r.deportation_order,
                   r.detention_start,
                   r.detention_end,
                   r.detention_location,
                   c_ret.country_name    AS return_to_country,
                   r.escort_required,
                   r.notes,
                   r.created_at
            FROM   returnees r
            JOIN   countries c_ret ON c_ret.country_id = r.country_to_return
            WHERE  r.passenger_id = p_passenger_id
            ORDER  BY r.created_at DESC;
        RETURN v_rc;
    END get_case_history;

    -- --------------------------------------------------------
    FUNCTION get_stats_by_reason (
        p_from_date IN DATE DEFAULT TRUNC(SYSDATE, 'YYYY'),
        p_to_date   IN DATE DEFAULT SYSDATE
    ) RETURN SYS_REFCURSOR
    IS
        v_rc SYS_REFCURSOR;
    BEGIN
        OPEN v_rc FOR
            SELECT return_reason,
                   COUNT(*)                                AS total_cases,
                   SUM(CASE WHEN status = 'RETURNED'  THEN 1 ELSE 0 END) AS returned,
                   SUM(CASE WHEN status = 'DETAINED'  THEN 1 ELSE 0 END) AS detained,
                   SUM(CASE WHEN status = 'PENDING'   THEN 1 ELSE 0 END) AS pending,
                   SUM(CASE WHEN escort_required = 'Y' THEN 1 ELSE 0 END) AS escort_cases
            FROM   returnees
            WHERE  TRUNC(created_at) BETWEEN p_from_date AND p_to_date
            GROUP  BY return_reason
            ORDER  BY total_cases DESC;
        RETURN v_rc;
    END get_stats_by_reason;

END pkg_returnees;
/

COMMIT;
