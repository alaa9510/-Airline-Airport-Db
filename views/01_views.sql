-- =============================================================
-- FILE: views/01_views.sql
-- DESC: Operational and reporting views
-- =============================================================

-- ---------------------------------------------------------------
-- V_FLIGHT_BOARD: Airport departures/arrivals display board data
-- ---------------------------------------------------------------
CREATE OR REPLACE VIEW v_flight_board AS
SELECT
    f.flight_id,
    al.iata_code || f.flight_number                     AS flight_no,
    al.airline_name,
    ap_o.iata_code                                      AS from_iata,
    ap_o.city                                           AS from_city,
    ap_d.iata_code                                      AS to_iata,
    ap_d.city                                           AS to_city,
    f.scheduled_departure,
    f.scheduled_arrival,
    f.actual_departure,
    f.actual_arrival,
    NVL(f.delay_minutes, 0)                             AS delay_min,
    fn_flight_status_label(f.status)                    AS status_label,
    f.status                                            AS status_code,
    g.terminal,
    g.gate_number,
    a.model                                             AS aircraft_type
FROM   flights  f
JOIN   airlines  al    ON al.airline_id    = f.airline_id
JOIN   airports  ap_o  ON ap_o.airport_id  = f.origin_airport_id
JOIN   airports  ap_d  ON ap_d.airport_id  = f.destination_airport_id
LEFT   JOIN gates    g ON g.gate_id        = f.gate_id
LEFT   JOIN aircraft a ON a.aircraft_id    = f.aircraft_id
WITH READ ONLY;

-- ---------------------------------------------------------------
-- V_PASSENGER_SUMMARY: Passenger with nationality & ff status
-- ---------------------------------------------------------------
CREATE OR REPLACE VIEW v_passenger_summary AS
SELECT
    p.passenger_id,
    fn_full_name(p.first_name, p.last_name)     AS full_name,
    p.date_of_birth,
    fn_get_age(p.date_of_birth)                 AS age,
    p.gender,
    c_nat.country_name                          AS nationality,
    c_nat.iso2_code                             AS nationality_code,
    p.passport_number,
    p.passport_expiry,
    fn_passport_valid(p.passport_expiry)        AS passport_valid,
    p.email,
    p.phone,
    p.frequent_flyer_no,
    p.ff_tier,
    p.ff_miles,
    p.is_blacklisted,
    p.requires_assistance
FROM   passengers p
JOIN   countries  c_nat ON c_nat.country_id = p.nationality_id
WITH READ ONLY;

-- ---------------------------------------------------------------
-- V_BOOKING_DETAILS: Full booking view with passenger & flight info
-- ---------------------------------------------------------------
CREATE OR REPLACE VIEW v_booking_details AS
SELECT
    b.booking_id,
    b.booking_reference,
    fn_full_name(p.first_name, p.last_name)     AS passenger_name,
    c.iso2_code                                 AS nationality,
    al.iata_code || f.flight_number             AS flight_no,
    ap_o.iata_code                              AS from_airport,
    ap_o.city                                   AS from_city,
    ap_d.iata_code                              AS to_airport,
    ap_d.city                                   AS to_city,
    f.scheduled_departure,
    f.scheduled_arrival,
    b.seat_number,
    b.travel_class,
    b.special_meal,
    b.base_fare,
    b.taxes,
    b.total_fare,
    b.currency,
    b.payment_status,
    b.booking_status,
    b.checked_in_at,
    b.boarded_at,
    b.booking_date
FROM   bookings  b
JOIN   passengers p    ON p.passenger_id    = b.passenger_id
JOIN   countries  c    ON c.country_id      = p.nationality_id
JOIN   flights    f    ON f.flight_id        = b.flight_id
JOIN   airlines   al   ON al.airline_id      = f.airline_id
JOIN   airports   ap_o ON ap_o.airport_id    = f.origin_airport_id
JOIN   airports   ap_d ON ap_d.airport_id    = f.destination_airport_id
WITH READ ONLY;

-- ---------------------------------------------------------------
-- V_DAILY_MANIFEST: Today's full passenger manifest per flight
-- ---------------------------------------------------------------
CREATE OR REPLACE VIEW v_daily_manifest AS
SELECT
    f.flight_id,
    al.iata_code || f.flight_number             AS flight_no,
    ap_o.iata_code                              AS origin,
    ap_d.iata_code                              AS destination,
    f.scheduled_departure,
    COUNT(b.booking_id)                         AS total_pax,
    SUM(CASE WHEN b.booking_status = 'BOARDED'     THEN 1 ELSE 0 END) AS boarded,
    SUM(CASE WHEN b.booking_status = 'CHECKED_IN'  THEN 1 ELSE 0 END) AS checked_in,
    SUM(CASE WHEN b.booking_status = 'CONFIRMED'   THEN 1 ELSE 0 END) AS confirmed_only,
    SUM(CASE WHEN b.booking_status = 'NO_SHOW'     THEN 1 ELSE 0 END) AS no_shows,
    SUM(CASE WHEN b.travel_class   = 'FIRST'       THEN 1 ELSE 0 END) AS first_class,
    SUM(CASE WHEN b.travel_class   = 'BUSINESS'    THEN 1 ELSE 0 END) AS business_class,
    SUM(CASE WHEN b.travel_class   = 'ECONOMY'     THEN 1 ELSE 0 END) AS economy_class,
    SUM(b.total_fare)                           AS total_revenue,
    b.currency
FROM   flights  f
JOIN   airlines  al   ON al.airline_id   = f.airline_id
JOIN   airports  ap_o ON ap_o.airport_id = f.origin_airport_id
JOIN   airports  ap_d ON ap_d.airport_id = f.destination_airport_id
LEFT   JOIN bookings b ON b.flight_id    = f.flight_id
                       AND b.booking_status NOT IN ('CANCELLED')
WHERE  TRUNC(f.scheduled_departure) = TRUNC(SYSDATE)
GROUP  BY f.flight_id, al.iata_code || f.flight_number,
          ap_o.iata_code, ap_d.iata_code,
          f.scheduled_departure, b.currency
WITH READ ONLY;

-- ---------------------------------------------------------------
-- V_RETURNEE_ACTIVE: Active returnee cases with full detail
-- ---------------------------------------------------------------
CREATE OR REPLACE VIEW v_returnee_active AS
SELECT
    r.returnee_id,
    fn_full_name(p.first_name, p.last_name)     AS passenger_name,
    c_nat.iso2_code                             AS nationality,
    p.passport_number,
    r.return_reason,
    r.status                                    AS case_status,
    r.detention_start,
    r.detention_location,
    ROUND(CAST(SYSTIMESTAMP AS DATE)
        - CAST(r.detention_start AS DATE))      AS detention_days,
    c_ret.country_name                          AS return_to,
    r.escort_required,
    r.deportation_order,
    al_in.iata_code || f_in.flight_number       AS inbound_flight,
    f_in.scheduled_departure                    AS inbound_flight_date,
    al_out.iata_code || f_out.flight_number     AS return_flight,
    f_out.scheduled_departure                   AS return_flight_date,
    r.legal_representative,
    r.notes
FROM   returnees r
JOIN   passengers p     ON p.passenger_id    = r.passenger_id
JOIN   countries  c_nat ON c_nat.country_id  = p.nationality_id
JOIN   countries  c_ret ON c_ret.country_id  = r.country_to_return
JOIN   flights    f_in  ON f_in.flight_id    = r.original_flight_id
JOIN   airlines   al_in ON al_in.airline_id  = f_in.airline_id
LEFT   JOIN flights  f_out  ON f_out.flight_id    = r.return_flight_id
LEFT   JOIN airlines al_out ON al_out.airline_id  = f_out.airline_id
WHERE  r.status NOT IN ('RETURNED', 'RELEASED')
WITH READ ONLY;

-- ---------------------------------------------------------------
-- V_IMMIGRATION_TODAY: Today's immigration movements
-- ---------------------------------------------------------------
CREATE OR REPLACE VIEW v_immigration_today AS
SELECT
    ir.record_id,
    ap.iata_code                                AS airport,
    ir.movement_type,
    ir.movement_timestamp,
    fn_full_name(p.first_name, p.last_name)     AS passenger_name,
    c.iso2_code                                 AS nationality,
    p.passport_number,
    ir.processing_method,
    ir.status,
    al.iata_code || f.flight_number             AS flight_no,
    ir.remarks
FROM   immigration_records ir
JOIN   airports   ap   ON ap.airport_id   = ir.airport_id
JOIN   passengers p    ON p.passenger_id  = ir.passenger_id
JOIN   countries  c    ON c.country_id    = p.nationality_id
JOIN   flights    f    ON f.flight_id     = ir.flight_id
JOIN   airlines   al   ON al.airline_id   = f.airline_id
WHERE  TRUNC(ir.movement_timestamp) = TRUNC(SYSDATE)
WITH READ ONLY;

-- ---------------------------------------------------------------
-- V_BAGGAGE_TRACKING: Current baggage status per flight
-- ---------------------------------------------------------------
CREATE OR REPLACE VIEW v_baggage_tracking AS
SELECT
    bg.baggage_id,
    bg.tag_number,
    bg.weight_kg,
    bg.baggage_type,
    bg.status,
    bg.location_update,
    bg.last_scanned_at,
    bg.is_flagged,
    bg.flag_reason,
    b.booking_reference,
    fn_full_name(p.first_name, p.last_name)     AS passenger_name,
    al.iata_code || f.flight_number             AS flight_no,
    ap_o.iata_code                              AS origin,
    ap_d.iata_code                              AS destination,
    f.scheduled_departure
FROM   baggage   bg
JOIN   bookings  b    ON b.booking_id   = bg.booking_id
JOIN   passengers p   ON p.passenger_id = b.passenger_id
JOIN   flights   f    ON f.flight_id    = b.flight_id
JOIN   airlines  al   ON al.airline_id  = f.airline_id
JOIN   airports  ap_o ON ap_o.airport_id = f.origin_airport_id
JOIN   airports  ap_d ON ap_d.airport_id = f.destination_airport_id
WITH READ ONLY;

-- ---------------------------------------------------------------
-- V_CREW_ASSIGNMENTS: Crew schedule per flight
-- ---------------------------------------------------------------
CREATE OR REPLACE VIEW v_crew_assignments AS
SELECT
    fc.flight_crew_id,
    al.iata_code || f.flight_number             AS flight_no,
    ap_o.iata_code                              AS from_airport,
    ap_d.iata_code                              AS to_airport,
    f.scheduled_departure,
    fn_full_name(cm.first_name, cm.last_name)   AS crew_name,
    cm.role                                     AS crew_role,
    fc.role_on_flight,
    cm.license_number,
    cm.license_expiry,
    c.iso2_code                                 AS crew_nationality
FROM   flight_crew fc
JOIN   flights      f    ON f.flight_id    = fc.flight_id
JOIN   airlines     al   ON al.airline_id  = f.airline_id
JOIN   airports     ap_o ON ap_o.airport_id = f.origin_airport_id
JOIN   airports     ap_d ON ap_d.airport_id = f.destination_airport_id
JOIN   crew_members cm   ON cm.crew_id     = fc.crew_id
JOIN   countries    c    ON c.country_id   = cm.nationality_id
WITH READ ONLY;

-- ---------------------------------------------------------------
-- V_AUDIT_RECENT: Last 500 audit events for dashboard
-- ---------------------------------------------------------------
CREATE OR REPLACE VIEW v_audit_recent AS
SELECT *
FROM (
    SELECT  audit_id, table_name, operation, record_id,
            changed_by, changed_at, ip_address, session_id
    FROM    audit_log
    ORDER   BY changed_at DESC
)
WHERE ROWNUM <= 500
WITH READ ONLY;

COMMIT;
