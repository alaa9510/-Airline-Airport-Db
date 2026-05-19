-- =============================================================
-- FILE: schema/02_tables.sql
-- DESC: All core tables with constraints, check clauses, and FKs
-- Oracle 19c syntax
-- =============================================================

-- ---------------------------------------------------------------
-- 1. REFERENCE: COUNTRIES
-- ---------------------------------------------------------------
CREATE TABLE countries (
    country_id      NUMBER          DEFAULT seq_country_id.NEXTVAL  NOT NULL,
    iso2_code       CHAR(2)         NOT NULL,
    iso3_code       CHAR(3)         NOT NULL,
    country_name    VARCHAR2(100)   NOT NULL,
    region          VARCHAR2(60),
    is_active       CHAR(1)         DEFAULT 'Y' NOT NULL,
    created_at      TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT pk_countries         PRIMARY KEY (country_id),
    CONSTRAINT uq_countries_iso2    UNIQUE (iso2_code),
    CONSTRAINT uq_countries_iso3    UNIQUE (iso3_code),
    CONSTRAINT ck_countries_active  CHECK (is_active IN ('Y','N'))
);

-- ---------------------------------------------------------------
-- 2. AIRPORTS
-- ---------------------------------------------------------------
CREATE TABLE airports (
    airport_id      NUMBER          DEFAULT seq_airport_id.NEXTVAL  NOT NULL,
    iata_code       CHAR(3)         NOT NULL,
    icao_code       CHAR(4),
    airport_name    VARCHAR2(150)   NOT NULL,
    city            VARCHAR2(100)   NOT NULL,
    country_id      NUMBER          NOT NULL,
    timezone        VARCHAR2(50)    NOT NULL,   -- e.g. 'Asia/Jerusalem'
    latitude        NUMBER(10,7),
    longitude       NUMBER(10,7),
    num_terminals   NUMBER(2)       DEFAULT 1,
    is_international CHAR(1)        DEFAULT 'Y' NOT NULL,
    is_active       CHAR(1)         DEFAULT 'Y' NOT NULL,
    created_at      TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT pk_airports          PRIMARY KEY (airport_id),
    CONSTRAINT uq_airports_iata     UNIQUE (iata_code),
    CONSTRAINT fk_airports_country  FOREIGN KEY (country_id) REFERENCES countries(country_id),
    CONSTRAINT ck_airports_intl     CHECK (is_international IN ('Y','N')),
    CONSTRAINT ck_airports_active   CHECK (is_active IN ('Y','N'))
);

-- ---------------------------------------------------------------
-- 3. GATES
-- ---------------------------------------------------------------
CREATE TABLE gates (
    gate_id         NUMBER          DEFAULT seq_gate_id.NEXTVAL  NOT NULL,
    airport_id      NUMBER          NOT NULL,
    terminal        VARCHAR2(10)    NOT NULL,
    gate_number     VARCHAR2(10)    NOT NULL,
    gate_type       VARCHAR2(20)    DEFAULT 'DOMESTIC'
                    CHECK (gate_type IN ('DOMESTIC','INTERNATIONAL','BOTH')),
    status          VARCHAR2(20)    DEFAULT 'AVAILABLE'
                    CHECK (status IN ('AVAILABLE','OCCUPIED','MAINTENANCE','CLOSED')),
    created_at      TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT pk_gates             PRIMARY KEY (gate_id),
    CONSTRAINT uq_gates_num         UNIQUE (airport_id, terminal, gate_number),
    CONSTRAINT fk_gates_airport     FOREIGN KEY (airport_id) REFERENCES airports(airport_id)
);

-- ---------------------------------------------------------------
-- 4. AIRLINES
-- ---------------------------------------------------------------
CREATE TABLE airlines (
    airline_id      NUMBER          DEFAULT seq_airline_id.NEXTVAL  NOT NULL,
    iata_code       CHAR(2)         NOT NULL,
    icao_code       CHAR(3),
    airline_name    VARCHAR2(150)   NOT NULL,
    country_id      NUMBER          NOT NULL,
    headquarters    VARCHAR2(150),
    contact_email   VARCHAR2(150),
    contact_phone   VARCHAR2(30),
    website         VARCHAR2(200),
    is_active       CHAR(1)         DEFAULT 'Y' NOT NULL,
    created_at      TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT pk_airlines          PRIMARY KEY (airline_id),
    CONSTRAINT uq_airlines_iata     UNIQUE (iata_code),
    CONSTRAINT fk_airlines_country  FOREIGN KEY (country_id) REFERENCES countries(country_id),
    CONSTRAINT ck_airlines_active   CHECK (is_active IN ('Y','N')),
    CONSTRAINT ck_airlines_email    CHECK (contact_email LIKE '%@%.%')
);

-- ---------------------------------------------------------------
-- 5. AIRCRAFT
-- ---------------------------------------------------------------
CREATE TABLE aircraft (
    aircraft_id         NUMBER          DEFAULT seq_aircraft_id.NEXTVAL  NOT NULL,
    airline_id          NUMBER          NOT NULL,
    registration        VARCHAR2(20)    NOT NULL,    -- e.g. 'N12345'
    model               VARCHAR2(60)    NOT NULL,    -- e.g. 'Boeing 737-800'
    manufacturer        VARCHAR2(60),
    year_manufactured   NUMBER(4),
    cap_economy         NUMBER(4)       DEFAULT 0  NOT NULL,
    cap_business        NUMBER(4)       DEFAULT 0  NOT NULL,
    cap_first           NUMBER(4)       DEFAULT 0  NOT NULL,
    max_range_km        NUMBER(6),
    status              VARCHAR2(20)    DEFAULT 'ACTIVE'
                        CHECK (status IN ('ACTIVE','MAINTENANCE','RETIRED','LEASED_OUT')),
    created_at          TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT pk_aircraft              PRIMARY KEY (aircraft_id),
    CONSTRAINT uq_aircraft_reg          UNIQUE (registration),
    CONSTRAINT fk_aircraft_airline      FOREIGN KEY (airline_id) REFERENCES airlines(airline_id),
    CONSTRAINT ck_aircraft_cap          CHECK (cap_economy >= 0 AND cap_business >= 0 AND cap_first >= 0)
);

-- ---------------------------------------------------------------
-- 6. FLIGHTS
-- ---------------------------------------------------------------
CREATE TABLE flights (
    flight_id               NUMBER          DEFAULT seq_flight_id.NEXTVAL NOT NULL,
    airline_id              NUMBER          NOT NULL,
    flight_number           VARCHAR2(10)    NOT NULL,   -- e.g. 'LY315'
    origin_airport_id       NUMBER          NOT NULL,
    destination_airport_id  NUMBER          NOT NULL,
    aircraft_id             NUMBER,
    gate_id                 NUMBER,
    scheduled_departure     TIMESTAMP WITH TIME ZONE NOT NULL,
    scheduled_arrival       TIMESTAMP WITH TIME ZONE NOT NULL,
    actual_departure        TIMESTAMP WITH TIME ZONE,
    actual_arrival          TIMESTAMP WITH TIME ZONE,
    flight_duration_min     NUMBER(5),
    distance_km             NUMBER(6),
    status                  VARCHAR2(20)    DEFAULT 'SCHEDULED'
                            CHECK (status IN ('SCHEDULED','BOARDING','DEPARTED',
                                              'IN_AIR','LANDED','ARRIVED',
                                              'DELAYED','CANCELLED','DIVERTED')),
    delay_minutes           NUMBER(4)       DEFAULT 0,
    delay_reason            VARCHAR2(300),
    created_at              TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    updated_at              TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT pk_flights               PRIMARY KEY (flight_id),
    CONSTRAINT uq_flights_num_dep       UNIQUE (flight_number, scheduled_departure),
    CONSTRAINT fk_flights_airline       FOREIGN KEY (airline_id)              REFERENCES airlines(airline_id),
    CONSTRAINT fk_flights_origin        FOREIGN KEY (origin_airport_id)       REFERENCES airports(airport_id),
    CONSTRAINT fk_flights_dest          FOREIGN KEY (destination_airport_id)  REFERENCES airports(airport_id),
    CONSTRAINT fk_flights_aircraft      FOREIGN KEY (aircraft_id)             REFERENCES aircraft(aircraft_id),
    CONSTRAINT fk_flights_gate          FOREIGN KEY (gate_id)                 REFERENCES gates(gate_id),
    CONSTRAINT ck_flights_airports      CHECK (origin_airport_id <> destination_airport_id),
    CONSTRAINT ck_flights_times         CHECK (scheduled_arrival > scheduled_departure)
);

-- ---------------------------------------------------------------
-- 7. PASSENGERS
-- ---------------------------------------------------------------
CREATE TABLE passengers (
    passenger_id        NUMBER          DEFAULT seq_passenger_id.NEXTVAL NOT NULL,
    first_name          VARCHAR2(100)   NOT NULL,
    last_name           VARCHAR2(100)   NOT NULL,
    date_of_birth       DATE            NOT NULL,
    gender              CHAR(1)         NOT NULL  CHECK (gender IN ('M','F','O')),
    nationality_id      NUMBER          NOT NULL,   -- FK to countries
    -- Passport (encrypted storage handled at application layer)
    passport_number     VARCHAR2(100)   NOT NULL,   -- stores encrypted value
    passport_expiry     DATE            NOT NULL,
    passport_country_id NUMBER          NOT NULL,
    -- Contact
    email               VARCHAR2(200),
    phone               VARCHAR2(30),
    address             VARCHAR2(300),
    -- Frequent Flyer
    frequent_flyer_no   VARCHAR2(20),
    ff_tier             VARCHAR2(20)    DEFAULT 'BLUE'
                        CHECK (ff_tier IN ('BLUE','SILVER','GOLD','PLATINUM')),
    ff_miles            NUMBER(10)      DEFAULT 0,
    -- Flags
    is_blacklisted      CHAR(1)         DEFAULT 'N' NOT NULL CHECK (is_blacklisted IN ('Y','N')),
    blacklist_reason    VARCHAR2(500),
    requires_assistance CHAR(1)         DEFAULT 'N' CHECK (requires_assistance IN ('Y','N')),
    assistance_details  VARCHAR2(300),
    created_at          TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    updated_at          TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT pk_passengers            PRIMARY KEY (passenger_id),
    CONSTRAINT uq_passengers_passport   UNIQUE (passport_number),
    CONSTRAINT uq_passengers_ff         UNIQUE (frequent_flyer_no),
    CONSTRAINT fk_passengers_nation     FOREIGN KEY (nationality_id)       REFERENCES countries(country_id),
    CONSTRAINT fk_passengers_pp_ctry    FOREIGN KEY (passport_country_id)  REFERENCES countries(country_id),
    CONSTRAINT ck_passengers_dob        CHECK (date_of_birth < SYSDATE),
    CONSTRAINT ck_passengers_passport_exp CHECK (passport_expiry > DATE '2000-01-01')
);

-- ---------------------------------------------------------------
-- 8. BOOKINGS
-- ---------------------------------------------------------------
CREATE TABLE bookings (
    booking_id          NUMBER          DEFAULT seq_booking_id.NEXTVAL NOT NULL,
    booking_reference   VARCHAR2(10)    NOT NULL,   -- PNR code e.g. 'AB12CD'
    passenger_id        NUMBER          NOT NULL,
    flight_id           NUMBER          NOT NULL,
    booking_date        TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    travel_class        VARCHAR2(15)    DEFAULT 'ECONOMY'
                        CHECK (travel_class IN ('ECONOMY','PREMIUM_ECONOMY','BUSINESS','FIRST')),
    seat_number         VARCHAR2(5),                -- e.g. '14A'
    seat_type           VARCHAR2(10)    CHECK (seat_type IN ('WINDOW','MIDDLE','AISLE')),
    base_fare           NUMBER(10,2)    NOT NULL,
    taxes               NUMBER(10,2)    DEFAULT 0,
    total_fare          NUMBER(10,2)    NOT NULL,
    currency            CHAR(3)         DEFAULT 'USD',
    payment_status      VARCHAR2(20)    DEFAULT 'PENDING'
                        CHECK (payment_status IN ('PENDING','PAID','REFUNDED','PARTIALLY_REFUNDED','FAILED')),
    booking_status      VARCHAR2(20)    DEFAULT 'CONFIRMED'
                        CHECK (booking_status IN ('CONFIRMED','WAITLISTED','CANCELLED','NO_SHOW','CHECKED_IN','BOARDED')),
    checked_in_at       TIMESTAMP,
    boarded_at          TIMESTAMP,
    special_meal        VARCHAR2(20),               -- VGML, KSML, CHML, etc.
    created_at          TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    updated_at          TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT pk_bookings              PRIMARY KEY (booking_id),
    CONSTRAINT uq_bookings_ref          UNIQUE (booking_reference),
    CONSTRAINT uq_bookings_seat         UNIQUE (flight_id, seat_number),
    CONSTRAINT fk_bookings_passenger    FOREIGN KEY (passenger_id) REFERENCES passengers(passenger_id),
    CONSTRAINT fk_bookings_flight       FOREIGN KEY (flight_id)    REFERENCES flights(flight_id),
    CONSTRAINT ck_bookings_fare         CHECK (total_fare >= 0 AND base_fare >= 0)
);

-- ---------------------------------------------------------------
-- 9. BOARDING PASSES
-- ---------------------------------------------------------------
CREATE TABLE boarding_passes (
    boarding_pass_id    NUMBER          DEFAULT seq_bpass_id.NEXTVAL NOT NULL,
    booking_id          NUMBER          NOT NULL,
    issued_at           TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    gate                VARCHAR2(10)    NOT NULL,
    boarding_time       TIMESTAMP       NOT NULL,
    seat_number         VARCHAR2(5)     NOT NULL,
    travel_class        VARCHAR2(15)    NOT NULL,
    barcode             VARCHAR2(200)   NOT NULL,   -- encoded boarding pass data
    is_valid            CHAR(1)         DEFAULT 'Y' NOT NULL CHECK (is_valid IN ('Y','N')),
    scanned_at          TIMESTAMP,
    created_at          TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT pk_boarding_passes       PRIMARY KEY (boarding_pass_id),
    CONSTRAINT uq_bpass_booking         UNIQUE (booking_id),
    CONSTRAINT fk_bpass_booking         FOREIGN KEY (booking_id) REFERENCES bookings(booking_id)
);

-- ---------------------------------------------------------------
-- 10. BAGGAGE
-- ---------------------------------------------------------------
CREATE TABLE baggage (
    baggage_id          NUMBER          DEFAULT seq_baggage_id.NEXTVAL NOT NULL,
    booking_id          NUMBER          NOT NULL,
    tag_number          VARCHAR2(20)    NOT NULL,
    weight_kg           NUMBER(5,2)     NOT NULL,
    dimensions_cm       VARCHAR2(30),               -- LxWxH e.g. '55x40x23'
    baggage_type        VARCHAR2(20)    DEFAULT 'CHECKED'
                        CHECK (baggage_type IN ('CHECKED','CARRY_ON','FRAGILE','OVERSIZED','SPORTS')),
    status              VARCHAR2(30)    DEFAULT 'CHECKED_IN'
                        CHECK (status IN ('CHECKED_IN','LOADED','IN_TRANSIT','ARRIVED',
                                          'DELIVERED','LOST','DAMAGED','HELD_CUSTOMS')),
    location_update     VARCHAR2(100),
    last_scanned_at     TIMESTAMP,
    is_flagged          CHAR(1)         DEFAULT 'N' CHECK (is_flagged IN ('Y','N')),
    flag_reason         VARCHAR2(300),
    created_at          TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT pk_baggage               PRIMARY KEY (baggage_id),
    CONSTRAINT uq_baggage_tag           UNIQUE (tag_number),
    CONSTRAINT fk_baggage_booking       FOREIGN KEY (booking_id) REFERENCES bookings(booking_id),
    CONSTRAINT ck_baggage_weight        CHECK (weight_kg > 0 AND weight_kg <= 70)
);

-- ---------------------------------------------------------------
-- 11. CREW MEMBERS
-- ---------------------------------------------------------------
CREATE TABLE crew_members (
    crew_id             NUMBER          DEFAULT seq_crew_id.NEXTVAL NOT NULL,
    airline_id          NUMBER          NOT NULL,
    first_name          VARCHAR2(100)   NOT NULL,
    last_name           VARCHAR2(100)   NOT NULL,
    role                VARCHAR2(30)    NOT NULL
                        CHECK (role IN ('CAPTAIN','FIRST_OFFICER','SECOND_OFFICER',
                                        'PURSER','SENIOR_CABIN_CREW','CABIN_CREW')),
    license_number      VARCHAR2(50),
    license_expiry      DATE,
    passport_number     VARCHAR2(100)   NOT NULL,
    nationality_id      NUMBER          NOT NULL,
    date_of_birth       DATE,
    email               VARCHAR2(200),
    phone               VARCHAR2(30),
    status              VARCHAR2(20)    DEFAULT 'ACTIVE'
                        CHECK (status IN ('ACTIVE','ON_LEAVE','SUSPENDED','RETIRED')),
    created_at          TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT pk_crew_members          PRIMARY KEY (crew_id),
    CONSTRAINT uq_crew_passport         UNIQUE (passport_number),
    CONSTRAINT uq_crew_license          UNIQUE (license_number),
    CONSTRAINT fk_crew_airline          FOREIGN KEY (airline_id)      REFERENCES airlines(airline_id),
    CONSTRAINT fk_crew_nationality      FOREIGN KEY (nationality_id)  REFERENCES countries(country_id)
);

-- ---------------------------------------------------------------
-- 12. FLIGHT CREW ASSIGNMENTS
-- ---------------------------------------------------------------
CREATE TABLE flight_crew (
    flight_crew_id      NUMBER          DEFAULT seq_flight_crew_id.NEXTVAL NOT NULL,
    flight_id           NUMBER          NOT NULL,
    crew_id             NUMBER          NOT NULL,
    role_on_flight      VARCHAR2(30)    NOT NULL,
    assigned_at         TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT pk_flight_crew           PRIMARY KEY (flight_crew_id),
    CONSTRAINT uq_flight_crew_assign    UNIQUE (flight_id, crew_id),
    CONSTRAINT fk_flight_crew_flight    FOREIGN KEY (flight_id) REFERENCES flights(flight_id),
    CONSTRAINT fk_flight_crew_crew      FOREIGN KEY (crew_id)   REFERENCES crew_members(crew_id)
);

-- ---------------------------------------------------------------
-- 13. VISA RECORDS
-- ---------------------------------------------------------------
CREATE TABLE visa_records (
    visa_id             NUMBER          DEFAULT seq_visa_id.NEXTVAL NOT NULL,
    passenger_id        NUMBER          NOT NULL,
    visa_type           VARCHAR2(30)    NOT NULL
                        CHECK (visa_type IN ('TOURIST','BUSINESS','STUDENT','WORK',
                                              'TRANSIT','DIPLOMATIC','REFUGEE','RESIDENCE')),
    issuing_country_id  NUMBER          NOT NULL,
    destination_country_id NUMBER       NOT NULL,
    visa_number         VARCHAR2(50)    NOT NULL,
    issue_date          DATE            NOT NULL,
    expiry_date         DATE            NOT NULL,
    max_entries         NUMBER(3)       DEFAULT 1,  -- 0 = unlimited
    entries_used        NUMBER(3)       DEFAULT 0,
    status              VARCHAR2(20)    DEFAULT 'VALID'
                        CHECK (status IN ('VALID','EXPIRED','CANCELLED','SUSPENDED','PENDING')),
    created_at          TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT pk_visa_records          PRIMARY KEY (visa_id),
    CONSTRAINT uq_visa_number           UNIQUE (visa_number, issuing_country_id),
    CONSTRAINT fk_visa_passenger        FOREIGN KEY (passenger_id)           REFERENCES passengers(passenger_id),
    CONSTRAINT fk_visa_issuer           FOREIGN KEY (issuing_country_id)     REFERENCES countries(country_id),
    CONSTRAINT fk_visa_destination      FOREIGN KEY (destination_country_id) REFERENCES countries(country_id),
    CONSTRAINT ck_visa_dates            CHECK (expiry_date > issue_date),
    CONSTRAINT ck_visa_entries          CHECK (entries_used <= max_entries OR max_entries = 0)
);

-- ---------------------------------------------------------------
-- 14. IMMIGRATION RECORDS
-- ---------------------------------------------------------------
CREATE TABLE immigration_records (
    record_id           NUMBER          DEFAULT seq_immigration_id.NEXTVAL NOT NULL,
    passenger_id        NUMBER          NOT NULL,
    flight_id           NUMBER          NOT NULL,
    airport_id          NUMBER          NOT NULL,
    movement_type       VARCHAR2(10)    NOT NULL  CHECK (movement_type IN ('ENTRY','EXIT','TRANSIT')),
    movement_timestamp  TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    officer_id          NUMBER,                     -- FK to staff table (optional)
    processing_method   VARCHAR2(20)    DEFAULT 'MANUAL'
                        CHECK (processing_method IN ('MANUAL','E_GATE','AUTOMATED','BIOMETRIC')),
    status              VARCHAR2(20)    DEFAULT 'CLEARED'
                        CHECK (status IN ('CLEARED','REFUSED','UNDER_REVIEW','DETAINED','DEPORTED')),
    remarks             VARCHAR2(500),
    created_at          TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT pk_immigration           PRIMARY KEY (record_id),
    CONSTRAINT fk_imm_passenger         FOREIGN KEY (passenger_id) REFERENCES passengers(passenger_id),
    CONSTRAINT fk_imm_flight            FOREIGN KEY (flight_id)    REFERENCES flights(flight_id),
    CONSTRAINT fk_imm_airport           FOREIGN KEY (airport_id)   REFERENCES airports(airport_id)
);

-- ---------------------------------------------------------------
-- 15. RETURNEES (Deportees / Refused Entry)
-- ---------------------------------------------------------------
CREATE TABLE returnees (
    returnee_id         NUMBER          DEFAULT seq_returnee_id.NEXTVAL NOT NULL,
    passenger_id        NUMBER          NOT NULL,
    original_flight_id  NUMBER          NOT NULL,   -- inbound flight
    return_flight_id    NUMBER,                      -- outbound return flight
    return_reason       VARCHAR2(50)    NOT NULL
                        CHECK (return_reason IN ('REFUSED_ENTRY','DEPORTATION','VOLUNTARY_RETURN',
                                                  'EXPIRED_VISA','FORGED_DOCUMENTS','SECURITY_THREAT',
                                                  'CRIMINAL_RECORD','HEALTH_GROUNDS','OTHER')),
    detention_start     TIMESTAMP,
    detention_end       TIMESTAMP,
    detention_location  VARCHAR2(200),
    deportation_order   VARCHAR2(100),              -- official order reference number
    country_to_return   NUMBER          NOT NULL,   -- destination country FK
    escort_required     CHAR(1)         DEFAULT 'N' CHECK (escort_required IN ('Y','N')),
    escort_details      VARCHAR2(300),
    legal_representative VARCHAR2(200),
    status              VARCHAR2(30)    DEFAULT 'PENDING'
                        CHECK (status IN ('PENDING','DETAINED','ESCORTED','RETURNED',
                                          'RELEASED','APPEALING','TRANSFERRED')),
    notes               VARCHAR2(1000),
    created_at          TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    updated_at          TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    created_by          VARCHAR2(100)   DEFAULT USER NOT NULL,
    CONSTRAINT pk_returnees             PRIMARY KEY (returnee_id),
    CONSTRAINT fk_returnee_passenger    FOREIGN KEY (passenger_id)        REFERENCES passengers(passenger_id),
    CONSTRAINT fk_returnee_orig_flight  FOREIGN KEY (original_flight_id)  REFERENCES flights(flight_id),
    CONSTRAINT fk_returnee_ret_flight   FOREIGN KEY (return_flight_id)    REFERENCES flights(flight_id),
    CONSTRAINT fk_returnee_country      FOREIGN KEY (country_to_return)   REFERENCES countries(country_id)
);

-- ---------------------------------------------------------------
-- 16. AUDIT LOG  (append-only — no UPDATE/DELETE allowed on this table)
-- ---------------------------------------------------------------
CREATE TABLE audit_log (
    audit_id        NUMBER          DEFAULT seq_audit_id.NEXTVAL NOT NULL,
    table_name      VARCHAR2(60)    NOT NULL,
    operation       VARCHAR2(10)    NOT NULL  CHECK (operation IN ('INSERT','UPDATE','DELETE')),
    record_id       NUMBER,
    old_values      CLOB,           -- JSON of old row
    new_values      CLOB,           -- JSON of new row
    changed_by      VARCHAR2(100)   DEFAULT SYS_CONTEXT('USERENV','SESSION_USER') NOT NULL,
    changed_at      TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
    ip_address      VARCHAR2(50)    DEFAULT SYS_CONTEXT('USERENV','IP_ADDRESS'),
    session_id      NUMBER          DEFAULT SYS_CONTEXT('USERENV','SESSIONID'),
    CONSTRAINT pk_audit_log PRIMARY KEY (audit_id)
) ORGANIZATION EXTERNAL  -- Overridden below; keeping as heap for portability
;

-- Note: Grant NO DML on audit_log to application users (only INSERT via triggers)

COMMIT;
