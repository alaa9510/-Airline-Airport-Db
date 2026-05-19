-- =============================================================
-- FILE: security/03_privileges.sql
-- DESC: GRANT statements per role + Virtual Private Database (VPD)
--       for row-level security
-- =============================================================

-- ---------------------------------------------------------------
-- AIRLINE_ADMIN role
-- Full DML on core operational tables, execute on all packages
-- ---------------------------------------------------------------
GRANT SELECT, INSERT, UPDATE, DELETE ON airdb_owner.airlines        TO airline_admin;
GRANT SELECT, INSERT, UPDATE, DELETE ON airdb_owner.aircraft        TO airline_admin;
GRANT SELECT, INSERT, UPDATE, DELETE ON airdb_owner.flights         TO airline_admin;
GRANT SELECT, INSERT, UPDATE, DELETE ON airdb_owner.gates           TO airline_admin;
GRANT SELECT, INSERT, UPDATE, DELETE ON airdb_owner.passengers      TO airline_admin;
GRANT SELECT, INSERT, UPDATE, DELETE ON airdb_owner.bookings        TO airline_admin;
GRANT SELECT, INSERT, UPDATE, DELETE ON airdb_owner.boarding_passes TO airline_admin;
GRANT SELECT, INSERT, UPDATE, DELETE ON airdb_owner.baggage         TO airline_admin;
GRANT SELECT, INSERT, UPDATE, DELETE ON airdb_owner.crew_members    TO airline_admin;
GRANT SELECT, INSERT, UPDATE, DELETE ON airdb_owner.flight_crew     TO airline_admin;
GRANT SELECT                         ON airdb_owner.visa_records    TO airline_admin;
GRANT SELECT                         ON airdb_owner.countries       TO airline_admin;
GRANT SELECT                         ON airdb_owner.airports        TO airline_admin;
-- Packages
GRANT EXECUTE ON airdb_owner.pkg_passengers TO airline_admin;
GRANT EXECUTE ON airdb_owner.pkg_flights    TO airline_admin;
GRANT EXECUTE ON airdb_owner.pkg_bookings   TO airline_admin;
-- Views
GRANT SELECT ON airdb_owner.v_flight_board      TO airline_admin;
GRANT SELECT ON airdb_owner.v_booking_details   TO airline_admin;
GRANT SELECT ON airdb_owner.v_daily_manifest    TO airline_admin;
GRANT SELECT ON airdb_owner.v_baggage_tracking  TO airline_admin;
GRANT SELECT ON airdb_owner.v_crew_assignments  TO airline_admin;
GRANT SELECT ON airdb_owner.v_passenger_summary TO airline_admin;

-- ---------------------------------------------------------------
-- AIRLINE_AGENT role
-- Limited to bookings, check-in, baggage; no direct passenger DELETE
-- ---------------------------------------------------------------
GRANT SELECT, INSERT, UPDATE           ON airdb_owner.passengers      TO airline_agent;
GRANT SELECT, INSERT, UPDATE           ON airdb_owner.bookings        TO airline_agent;
GRANT SELECT, INSERT, UPDATE           ON airdb_owner.boarding_passes TO airline_agent;
GRANT SELECT, INSERT, UPDATE           ON airdb_owner.baggage         TO airline_agent;
GRANT SELECT                           ON airdb_owner.flights         TO airline_agent;
GRANT SELECT                           ON airdb_owner.aircraft        TO airline_agent;
GRANT SELECT                           ON airdb_owner.airports        TO airline_agent;
GRANT SELECT                           ON airdb_owner.countries       TO airline_agent;
GRANT SELECT                           ON airdb_owner.airlines        TO airline_agent;
GRANT EXECUTE ON airdb_owner.pkg_bookings    TO airline_agent;
GRANT EXECUTE ON airdb_owner.pkg_passengers  TO airline_agent;
-- Views
GRANT SELECT ON airdb_owner.v_flight_board     TO airline_agent;
GRANT SELECT ON airdb_owner.v_booking_details  TO airline_agent;
GRANT SELECT ON airdb_owner.v_baggage_tracking TO airline_agent;

-- ---------------------------------------------------------------
-- IMMIGRATION_OFFICER role
-- Full access to immigration, returnees, visas; read-only on bookings
-- ---------------------------------------------------------------
GRANT SELECT, INSERT, UPDATE ON airdb_owner.immigration_records TO immigration_officer;
GRANT SELECT, INSERT, UPDATE ON airdb_owner.returnees           TO immigration_officer;
GRANT SELECT, INSERT, UPDATE ON airdb_owner.visa_records        TO immigration_officer;
GRANT SELECT                 ON airdb_owner.passengers          TO immigration_officer;
GRANT SELECT                 ON airdb_owner.bookings            TO immigration_officer;
GRANT SELECT                 ON airdb_owner.flights             TO immigration_officer;
GRANT SELECT                 ON airdb_owner.airports            TO immigration_officer;
GRANT SELECT                 ON airdb_owner.countries           TO immigration_officer;
GRANT EXECUTE ON airdb_owner.pkg_immigration  TO immigration_officer;
GRANT EXECUTE ON airdb_owner.pkg_returnees    TO immigration_officer;
-- Views
GRANT SELECT ON airdb_owner.v_returnee_active    TO immigration_officer;
GRANT SELECT ON airdb_owner.v_immigration_today  TO immigration_officer;
GRANT SELECT ON airdb_owner.v_passenger_summary  TO immigration_officer;

-- ---------------------------------------------------------------
-- SECURITY_AUDITOR role
-- Read-only on audit_log and all views; no base table DML
-- ---------------------------------------------------------------
GRANT SELECT ON airdb_owner.audit_log          TO security_auditor;
GRANT SELECT ON airdb_owner.v_audit_recent     TO security_auditor;
GRANT SELECT ON airdb_owner.v_flight_board     TO security_auditor;
GRANT SELECT ON airdb_owner.v_booking_details  TO security_auditor;
GRANT SELECT ON airdb_owner.v_returnee_active  TO security_auditor;

-- ---------------------------------------------------------------
-- READONLY_USER role
-- All views, no DML whatsoever
-- ---------------------------------------------------------------
GRANT SELECT ON airdb_owner.v_flight_board      TO readonly_user;
GRANT SELECT ON airdb_owner.v_booking_details   TO readonly_user;
GRANT SELECT ON airdb_owner.v_daily_manifest    TO readonly_user;
GRANT SELECT ON airdb_owner.v_baggage_tracking  TO readonly_user;
GRANT SELECT ON airdb_owner.v_crew_assignments  TO readonly_user;
GRANT SELECT ON airdb_owner.v_passenger_summary TO readonly_user;
GRANT SELECT ON airdb_owner.v_immigration_today TO readonly_user;
GRANT SELECT ON airdb_owner.v_returnee_active   TO readonly_user;

-- ---------------------------------------------------------------
-- VIRTUAL PRIVATE DATABASE (VPD / Oracle Label Security)
-- Row-level security: airline_agent can only see their airline's data
-- ---------------------------------------------------------------

-- Policy function: restrict bookings to current user's airline
CREATE OR REPLACE FUNCTION fn_vpd_bookings_policy (
    schema_name IN VARCHAR2,
    table_name  IN VARCHAR2
) RETURN VARCHAR2
IS
    v_airline_iata CHAR(2);
BEGIN
    -- Application context set at login (see application login procedure)
    v_airline_iata := SYS_CONTEXT('AIRDB_CTX', 'AIRLINE_IATA');

    -- If no context set (e.g. admin user), return no restriction
    IF v_airline_iata IS NULL THEN
        RETURN '';   -- no filter
    END IF;

    RETURN 'flight_id IN (SELECT flight_id FROM airdb_owner.flights f '
        || 'JOIN airdb_owner.airlines al ON al.airline_id = f.airline_id '
        || 'WHERE al.iata_code = ''' || v_airline_iata || ''')';
END fn_vpd_bookings_policy;
/

-- Apply VPD policy to BOOKINGS table
BEGIN
    DBMS_RLS.ADD_POLICY(
        object_schema   => 'AIRDB_OWNER',
        object_name     => 'BOOKINGS',
        policy_name     => 'POL_BOOKINGS_AIRLINE',
        function_schema => 'AIRDB_OWNER',
        policy_function => 'FN_VPD_BOOKINGS_POLICY',
        statement_types => 'SELECT,INSERT,UPDATE,DELETE',
        update_check    => TRUE,
        enable          => TRUE
    );
END;
/

-- Application context setup procedure (called at session login)
CREATE OR REPLACE PROCEDURE prc_set_app_context (
    p_airline_iata IN CHAR
)
IS
BEGIN
    DBMS_SESSION.SET_CONTEXT('AIRDB_CTX', 'AIRLINE_IATA', UPPER(p_airline_iata));
END prc_set_app_context;
/

-- Create the application context namespace
BEGIN
    EXECUTE IMMEDIATE
        'CREATE OR REPLACE CONTEXT AIRDB_CTX USING airdb_owner.prc_set_app_context';
END;
/

COMMIT;
