-- =============================================================
-- FILE: schema/03_indexes.sql
-- DESC: Performance indexes — covering, composite, function-based
-- =============================================================

-- ---------------------------------------------------------------
-- FLIGHTS
-- ---------------------------------------------------------------
-- Most common lookup: airline + date range
CREATE INDEX idx_flights_airline_dep
    ON flights (airline_id, scheduled_departure);

-- Status dashboard
CREATE INDEX idx_flights_status
    ON flights (status, scheduled_departure);

-- Origin/destination queries (route analysis)
CREATE INDEX idx_flights_origin_dest
    ON flights (origin_airport_id, destination_airport_id, scheduled_departure);

-- Function-based: look up by departure date only (ignoring time)
CREATE INDEX idx_flights_dep_date
    ON flights (TRUNC(scheduled_departure));

-- ---------------------------------------------------------------
-- PASSENGERS
-- ---------------------------------------------------------------
-- Passport lookup (most frequent immigration query)
CREATE INDEX idx_passengers_passport
    ON passengers (passport_number);

-- Name search
CREATE INDEX idx_passengers_name
    ON passengers (UPPER(last_name), UPPER(first_name));

-- Nationality (for reporting)
CREATE INDEX idx_passengers_nationality
    ON passengers (nationality_id);

-- Blacklist check
CREATE INDEX idx_passengers_blacklist
    ON passengers (is_blacklisted) WHERE is_blacklisted = 'Y';

-- ---------------------------------------------------------------
-- BOOKINGS
-- ---------------------------------------------------------------
-- Booking reference (agent lookup)
CREATE UNIQUE INDEX idx_bookings_ref
    ON bookings (booking_reference);

-- Passenger's booking history
CREATE INDEX idx_bookings_passenger
    ON bookings (passenger_id, booking_date DESC);

-- Flight manifest
CREATE INDEX idx_bookings_flight_status
    ON bookings (flight_id, booking_status);

-- Check-in queue
CREATE INDEX idx_bookings_checkin
    ON bookings (flight_id)
    WHERE booking_status = 'CONFIRMED';

-- ---------------------------------------------------------------
-- BAGGAGE
-- ---------------------------------------------------------------
CREATE INDEX idx_baggage_booking
    ON baggage (booking_id);

CREATE INDEX idx_baggage_tag
    ON baggage (tag_number);

CREATE INDEX idx_baggage_status
    ON baggage (status) WHERE status IN ('LOST','DAMAGED');

-- ---------------------------------------------------------------
-- IMMIGRATION
-- ---------------------------------------------------------------
CREATE INDEX idx_imm_passenger_ts
    ON immigration_records (passenger_id, movement_timestamp DESC);

CREATE INDEX idx_imm_flight
    ON immigration_records (flight_id);

CREATE INDEX idx_imm_status
    ON immigration_records (status) WHERE status IN ('REFUSED','DETAINED','DEPORTED');

-- ---------------------------------------------------------------
-- RETURNEES
-- ---------------------------------------------------------------
CREATE INDEX idx_returnees_passenger
    ON returnees (passenger_id);

CREATE INDEX idx_returnees_status
    ON returnees (status);

CREATE INDEX idx_returnees_country
    ON returnees (country_to_return, status);

-- ---------------------------------------------------------------
-- FLIGHT CREW
-- ---------------------------------------------------------------
CREATE INDEX idx_flight_crew_flight
    ON flight_crew (flight_id);

CREATE INDEX idx_flight_crew_crew
    ON flight_crew (crew_id);

-- ---------------------------------------------------------------
-- VISA RECORDS
-- ---------------------------------------------------------------
CREATE INDEX idx_visa_passenger
    ON visa_records (passenger_id);

CREATE INDEX idx_visa_expiry
    ON visa_records (expiry_date) WHERE status = 'VALID';

-- ---------------------------------------------------------------
-- AUDIT LOG
-- ---------------------------------------------------------------
-- Queries by table name + date range
CREATE INDEX idx_audit_table_date
    ON audit_log (table_name, changed_at DESC);

-- Queries by user
CREATE INDEX idx_audit_user_date
    ON audit_log (changed_by, changed_at DESC);

COMMIT;
