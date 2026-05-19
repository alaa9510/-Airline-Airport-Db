-- =============================================================
-- FILE: tests/01_test_data.sql
-- DESC: Comprehensive seed / sample data for development & testing
--       DO NOT run in production!
-- =============================================================

-- ---------------------------------------------------------------
-- 1. COUNTRIES
-- ---------------------------------------------------------------
INSERT INTO countries (iso2_code, iso3_code, country_name, region) VALUES ('US','USA','United States','Americas');
INSERT INTO countries (iso2_code, iso3_code, country_name, region) VALUES ('GB','GBR','United Kingdom','Europe');
INSERT INTO countries (iso2_code, iso3_code, country_name, region) VALUES ('DE','DEU','Germany','Europe');
INSERT INTO countries (iso2_code, iso3_code, country_name, region) VALUES ('FR','FRA','France','Europe');
INSERT INTO countries (iso2_code, iso3_code, country_name, region) VALUES ('AE','ARE','United Arab Emirates','Middle East');
INSERT INTO countries (iso2_code, iso3_code, country_name, region) VALUES ('SA','SAU','Saudi Arabia','Middle East');
INSERT INTO countries (iso2_code, iso3_code, country_name, region) VALUES ('PS','PSE','Palestine','Middle East');
INSERT INTO countries (iso2_code, iso3_code, country_name, region) VALUES ('JO','JOR','Jordan','Middle East');
INSERT INTO countries (iso2_code, iso3_code, country_name, region) VALUES ('EG','EGY','Egypt','Africa');
INSERT INTO countries (iso2_code, iso3_code, country_name, region) VALUES ('TR','TUR','Turkey','Europe/Asia');
INSERT INTO countries (iso2_code, iso3_code, country_name, region) VALUES ('IN','IND','India','Asia');
INSERT INTO countries (iso2_code, iso3_code, country_name, region) VALUES ('CN','CHN','China','Asia');
INSERT INTO countries (iso2_code, iso3_code, country_name, region) VALUES ('JP','JPN','Japan','Asia');
INSERT INTO countries (iso2_code, iso3_code, country_name, region) VALUES ('AU','AUS','Australia','Oceania');
INSERT INTO countries (iso2_code, iso3_code, country_name, region) VALUES ('CA','CAN','Canada','Americas');

-- ---------------------------------------------------------------
-- 2. AIRPORTS
-- ---------------------------------------------------------------
INSERT INTO airports (iata_code, icao_code, airport_name, city, country_id, timezone, latitude, longitude, num_terminals, is_international)
VALUES ('JFK','KJFK','John F. Kennedy International Airport','New York',
    (SELECT country_id FROM countries WHERE iso2_code='US'),
    'America/New_York', 40.6413, -73.7781, 6, 'Y');

INSERT INTO airports (iata_code, icao_code, airport_name, city, country_id, timezone, latitude, longitude, num_terminals, is_international)
VALUES ('LHR','EGLL','Heathrow Airport','London',
    (SELECT country_id FROM countries WHERE iso2_code='GB'),
    'Europe/London', 51.4700, -0.4543, 5, 'Y');

INSERT INTO airports (iata_code, icao_code, airport_name, city, country_id, timezone, latitude, longitude, num_terminals, is_international)
VALUES ('DXB','OMDB','Dubai International Airport','Dubai',
    (SELECT country_id FROM countries WHERE iso2_code='AE'),
    'Asia/Dubai', 25.2532, 55.3657, 3, 'Y');

INSERT INTO airports (iata_code, icao_code, airport_name, city, country_id, timezone, latitude, longitude, num_terminals, is_international)
VALUES ('CDG','LFPG','Charles de Gaulle Airport','Paris',
    (SELECT country_id FROM countries WHERE iso2_code='FR'),
    'Europe/Paris', 49.0097, 2.5479, 4, 'Y');

INSERT INTO airports (iata_code, icao_code, airport_name, city, country_id, timezone, latitude, longitude, num_terminals, is_international)
VALUES ('FRA','EDDF','Frankfurt Airport','Frankfurt',
    (SELECT country_id FROM countries WHERE iso2_code='DE'),
    'Europe/Berlin', 50.0379, 8.5622, 2, 'Y');

INSERT INTO airports (iata_code, icao_code, airport_name, city, country_id, timezone, latitude, longitude, num_terminals, is_international)
VALUES ('AMM','OJAI','Queen Alia International Airport','Amman',
    (SELECT country_id FROM countries WHERE iso2_code='JO'),
    'Asia/Amman', 31.7226, 35.9932, 1, 'Y');

INSERT INTO airports (iata_code, icao_code, airport_name, city, country_id, timezone, latitude, longitude, num_terminals, is_international)
VALUES ('CAI','HECA','Cairo International Airport','Cairo',
    (SELECT country_id FROM countries WHERE iso2_code='EG'),
    'Africa/Cairo', 30.1219, 31.4056, 3, 'Y');

INSERT INTO airports (iata_code, icao_code, airport_name, city, country_id, timezone, latitude, longitude, num_terminals, is_international)
VALUES ('IST','LTFM','Istanbul Airport','Istanbul',
    (SELECT country_id FROM countries WHERE iso2_code='TR'),
    'Europe/Istanbul', 41.2608, 28.7418, 1, 'Y');

INSERT INTO airports (iata_code, icao_code, airport_name, city, country_id, timezone, latitude, longitude, num_terminals, is_international)
VALUES ('RUH','OERK','King Khalid International Airport','Riyadh',
    (SELECT country_id FROM countries WHERE iso2_code='SA'),
    'Asia/Riyadh', 24.9576, 46.6988, 5, 'Y');

INSERT INTO airports (iata_code, icao_code, airport_name, city, country_id, timezone, latitude, longitude, num_terminals, is_international)
VALUES ('SYD','YSSY','Sydney Kingsford Smith Airport','Sydney',
    (SELECT country_id FROM countries WHERE iso2_code='AU'),
    'Australia/Sydney', -33.9399, 151.1753, 3, 'Y');

-- ---------------------------------------------------------------
-- 3. GATES
-- ---------------------------------------------------------------
INSERT INTO gates (airport_id, terminal, gate_number, gate_type)
    VALUES ((SELECT airport_id FROM airports WHERE iata_code='DXB'),'T1','A1','INTERNATIONAL');
INSERT INTO gates (airport_id, terminal, gate_number, gate_type)
    VALUES ((SELECT airport_id FROM airports WHERE iata_code='DXB'),'T1','A2','INTERNATIONAL');
INSERT INTO gates (airport_id, terminal, gate_number, gate_type)
    VALUES ((SELECT airport_id FROM airports WHERE iata_code='DXB'),'T2','B5','INTERNATIONAL');
INSERT INTO gates (airport_id, terminal, gate_number, gate_type)
    VALUES ((SELECT airport_id FROM airports WHERE iata_code='AMM'),'T1','G10','INTERNATIONAL');
INSERT INTO gates (airport_id, terminal, gate_number, gate_type)
    VALUES ((SELECT airport_id FROM airports WHERE iata_code='AMM'),'T1','G11','INTERNATIONAL');
INSERT INTO gates (airport_id, terminal, gate_number, gate_type)
    VALUES ((SELECT airport_id FROM airports WHERE iata_code='LHR'),'T5','B32','INTERNATIONAL');
INSERT INTO gates (airport_id, terminal, gate_number, gate_type)
    VALUES ((SELECT airport_id FROM airports WHERE iata_code='JFK'),'T4','B28','INTERNATIONAL');

-- ---------------------------------------------------------------
-- 4. AIRLINES
-- ---------------------------------------------------------------
INSERT INTO airlines (iata_code, icao_code, airline_name, country_id, headquarters, contact_email, website)
VALUES ('EK','UAE','Emirates',
    (SELECT country_id FROM countries WHERE iso2_code='AE'),
    'Dubai, UAE','info@emirates.com','https://www.emirates.com');

INSERT INTO airlines (iata_code, icao_code, airline_name, country_id, headquarters, contact_email, website)
VALUES ('RJ','RJA','Royal Jordanian',
    (SELECT country_id FROM countries WHERE iso2_code='JO'),
    'Amman, Jordan','info@rj.com','https://www.rj.com');

INSERT INTO airlines (iata_code, icao_code, airline_name, country_id, headquarters, contact_email, website)
VALUES ('BA','BAW','British Airways',
    (SELECT country_id FROM countries WHERE iso2_code='GB'),
    'London, UK','support@ba.com','https://www.britishairways.com');

INSERT INTO airlines (iata_code, icao_code, airline_name, country_id, headquarters, contact_email, website)
VALUES ('LH','DLH','Lufthansa',
    (SELECT country_id FROM countries WHERE iso2_code='DE'),
    'Cologne, Germany','info@lufthansa.com','https://www.lufthansa.com');

INSERT INTO airlines (iata_code, icao_code, airline_name, country_id, headquarters, contact_email, website)
VALUES ('TK','THY','Turkish Airlines',
    (SELECT country_id FROM countries WHERE iso2_code='TR'),
    'Istanbul, Turkey','info@thy.com','https://www.turkishairlines.com');

INSERT INTO airlines (iata_code, icao_code, airline_name, country_id, headquarters, contact_email, website)
VALUES ('MS','MSR','EgyptAir',
    (SELECT country_id FROM countries WHERE iso2_code='EG'),
    'Cairo, Egypt','info@egyptair.com','https://www.egyptair.com');

-- ---------------------------------------------------------------
-- 5. AIRCRAFT
-- ---------------------------------------------------------------
INSERT INTO aircraft (airline_id, registration, model, manufacturer, year_manufactured, cap_economy, cap_business, cap_first, max_range_km)
VALUES ((SELECT airline_id FROM airlines WHERE iata_code='EK'),
    'A6-ENA','Boeing 777-300ER','Boeing',2018,304,42,8,13650);

INSERT INTO aircraft (airline_id, registration, model, manufacturer, year_manufactured, cap_economy, cap_business, cap_first, max_range_km)
VALUES ((SELECT airline_id FROM airlines WHERE iata_code='EK'),
    'A6-ENB','Airbus A380-800','Airbus',2019,427,76,14,15200);

INSERT INTO aircraft (airline_id, registration, model, manufacturer, year_manufactured, cap_economy, cap_business, cap_first, max_range_km)
VALUES ((SELECT airline_id FROM airlines WHERE iata_code='RJ'),
    'JY-AYX','Airbus A320-200','Airbus',2016,150,12,0,6100);

INSERT INTO aircraft (airline_id, registration, model, manufacturer, year_manufactured, cap_economy, cap_business, cap_first, max_range_km)
VALUES ((SELECT airline_id FROM airlines WHERE iata_code='BA'),
    'G-XWBA','Airbus A350-1000','Airbus',2020,331,56,0,16100);

INSERT INTO aircraft (airline_id, registration, model, manufacturer, year_manufactured, cap_economy, cap_business, cap_first, max_range_km)
VALUES ((SELECT airline_id FROM airlines WHERE iata_code='TK'),
    'TC-JJA','Boeing 737-800','Boeing',2017,162,16,0,5765);

-- ---------------------------------------------------------------
-- 6. FLIGHTS
-- ---------------------------------------------------------------
INSERT INTO flights (airline_id, flight_number, origin_airport_id, destination_airport_id,
    aircraft_id, scheduled_departure, scheduled_arrival, flight_duration_min, distance_km, status)
VALUES (
    (SELECT airline_id FROM airlines WHERE iata_code='EK'), 'EK201',
    (SELECT airport_id FROM airports WHERE iata_code='DXB'),
    (SELECT airport_id FROM airports WHERE iata_code='LHR'),
    (SELECT aircraft_id FROM aircraft WHERE registration='A6-ENA'),
    TIMESTAMP '2026-06-01 08:00:00 +04:00',
    TIMESTAMP '2026-06-01 12:30:00 +01:00',
    390, 5480, 'SCHEDULED');

INSERT INTO flights (airline_id, flight_number, origin_airport_id, destination_airport_id,
    aircraft_id, scheduled_departure, scheduled_arrival, flight_duration_min, distance_km, status)
VALUES (
    (SELECT airline_id FROM airlines WHERE iata_code='EK'), 'EK101',
    (SELECT airport_id FROM airports WHERE iata_code='DXB'),
    (SELECT airport_id FROM airports WHERE iata_code='JFK'),
    (SELECT aircraft_id FROM aircraft WHERE registration='A6-ENB'),
    TIMESTAMP '2026-06-01 03:20:00 +04:00',
    TIMESTAMP '2026-06-01 08:35:00 -05:00',
    855, 11021, 'SCHEDULED');

INSERT INTO flights (airline_id, flight_number, origin_airport_id, destination_airport_id,
    aircraft_id, scheduled_departure, scheduled_arrival, flight_duration_min, distance_km, status)
VALUES (
    (SELECT airline_id FROM airlines WHERE iata_code='RJ'), 'RJ106',
    (SELECT airport_id FROM airports WHERE iata_code='AMM'),
    (SELECT airport_id FROM airports WHERE iata_code='LHR'),
    (SELECT aircraft_id FROM aircraft WHERE registration='JY-AYX'),
    TIMESTAMP '2026-06-02 10:00:00 +03:00',
    TIMESTAMP '2026-06-02 13:30:00 +01:00',
    270, 3621, 'SCHEDULED');

INSERT INTO flights (airline_id, flight_number, origin_airport_id, destination_airport_id,
    aircraft_id, scheduled_departure, scheduled_arrival, flight_duration_min, distance_km, status)
VALUES (
    (SELECT airline_id FROM airlines WHERE iata_code='TK'), 'TK780',
    (SELECT airport_id FROM airports WHERE iata_code='IST'),
    (SELECT airport_id FROM airports WHERE iata_code='DXB'),
    (SELECT aircraft_id FROM aircraft WHERE registration='TC-JJA'),
    TIMESTAMP '2026-06-03 14:00:00 +03:00',
    TIMESTAMP '2026-06-03 19:30:00 +04:00',
    270, 3270, 'SCHEDULED');

INSERT INTO flights (airline_id, flight_number, origin_airport_id, destination_airport_id,
    aircraft_id, scheduled_departure, scheduled_arrival, flight_duration_min, distance_km, status)
VALUES (
    (SELECT airline_id FROM airlines WHERE iata_code='MS'), 'MS777',
    (SELECT airport_id FROM airports WHERE iata_code='CAI'),
    (SELECT airport_id FROM airports WHERE iata_code='DXB'),
    (SELECT aircraft_id FROM aircraft WHERE registration='TC-JJA'),
    TIMESTAMP '2026-06-04 07:15:00 +02:00',
    TIMESTAMP '2026-06-04 11:45:00 +04:00',
    210, 2413, 'SCHEDULED');

-- ---------------------------------------------------------------
-- 7. PASSENGERS
-- ---------------------------------------------------------------
INSERT INTO passengers (first_name, last_name, date_of_birth, gender, nationality_id, passport_number, passport_expiry, passport_country_id, email, phone)
VALUES ('Ahmed','Al-Hassan', DATE '1985-03-15','M',
    (SELECT country_id FROM countries WHERE iso2_code='PS'),
    'PS1234567', DATE '2030-03-14',
    (SELECT country_id FROM countries WHERE iso2_code='PS'),
    'ahmed.hassan@email.com','+970-59-123-4567');

INSERT INTO passengers (first_name, last_name, date_of_birth, gender, nationality_id, passport_number, passport_expiry, passport_country_id, email, phone)
VALUES ('Sarah','Johnson', DATE '1990-07-22','F',
    (SELECT country_id FROM countries WHERE iso2_code='US'),
    'US9876543', DATE '2029-07-21',
    (SELECT country_id FROM countries WHERE iso2_code='US'),
    'sarah.j@email.com','+1-212-555-1234');

INSERT INTO passengers (first_name, last_name, date_of_birth, gender, nationality_id, passport_number, passport_expiry, passport_country_id, email, phone)
VALUES ('Mohammed','Al-Rashid', DATE '1978-11-05','M',
    (SELECT country_id FROM countries WHERE iso2_code='JO'),
    'JO5551234', DATE '2028-11-04',
    (SELECT country_id FROM countries WHERE iso2_code='JO'),
    'mo.rashid@email.com','+962-79-555-6789');

INSERT INTO passengers (first_name, last_name, date_of_birth, gender, nationality_id, passport_number, passport_expiry, passport_country_id, email, phone)
VALUES ('Fatima','Al-Zahrawi', DATE '1995-01-30','F',
    (SELECT country_id FROM countries WHERE iso2_code='SA'),
    'SA7779999', DATE '2031-01-29',
    (SELECT country_id FROM countries WHERE iso2_code='SA'),
    'fatima.z@email.com','+966-50-777-8888');

INSERT INTO passengers (first_name, last_name, date_of_birth, gender, nationality_id, passport_number, passport_expiry, passport_country_id, email, phone)
VALUES ('Hans','Muller', DATE '1968-06-12','M',
    (SELECT country_id FROM countries WHERE iso2_code='DE'),
    'DE3334445', DATE '2027-06-11',
    (SELECT country_id FROM countries WHERE iso2_code='DE'),
    'hans.muller@email.de','+49-170-333-4445');

INSERT INTO passengers (first_name, last_name, date_of_birth, gender, nationality_id, passport_number, passport_expiry, passport_country_id, email, phone)
VALUES ('Layla','Ibrahim', DATE '2000-09-08','F',
    (SELECT country_id FROM countries WHERE iso2_code='EG'),
    'EG2223336', DATE '2032-09-07',
    (SELECT country_id FROM countries WHERE iso2_code='EG'),
    'layla.i@email.com','+20-100-222-3336');

INSERT INTO passengers (first_name, last_name, date_of_birth, gender, nationality_id, passport_number, passport_expiry, passport_country_id, email, phone, requires_assistance, assistance_details)
VALUES ('Robert','Chen', DATE '1955-04-19','M',
    (SELECT country_id FROM countries WHERE iso2_code='CA'),
    'CA8887771', DATE '2026-04-18',
    (SELECT country_id FROM countries WHERE iso2_code='CA'),
    'r.chen@email.ca','+1-416-888-7771','Y','Wheelchair required');

-- ---------------------------------------------------------------
-- 8. VISA RECORDS
-- ---------------------------------------------------------------
INSERT INTO visa_records (passenger_id, visa_type, issuing_country_id, destination_country_id,
    visa_number, issue_date, expiry_date, max_entries)
VALUES (
    (SELECT passenger_id FROM passengers WHERE passport_number='PS1234567'),
    'TOURIST',
    (SELECT country_id FROM countries WHERE iso2_code='AE'),
    (SELECT country_id FROM countries WHERE iso2_code='AE'),
    'AE-VIS-20260101-001', DATE '2026-01-01', DATE '2026-12-31', 2);

INSERT INTO visa_records (passenger_id, visa_type, issuing_country_id, destination_country_id,
    visa_number, issue_date, expiry_date, max_entries)
VALUES (
    (SELECT passenger_id FROM passengers WHERE passport_number='JO5551234'),
    'BUSINESS',
    (SELECT country_id FROM countries WHERE iso2_code='GB'),
    (SELECT country_id FROM countries WHERE iso2_code='GB'),
    'UK-VIS-20260115-099', DATE '2026-01-15', DATE '2027-01-14', 5);

INSERT INTO visa_records (passenger_id, visa_type, issuing_country_id, destination_country_id,
    visa_number, issue_date, expiry_date, max_entries)
VALUES (
    (SELECT passenger_id FROM passengers WHERE passport_number='EG2223336'),
    'TOURIST',
    (SELECT country_id FROM countries WHERE iso2_code='AE'),
    (SELECT country_id FROM countries WHERE iso2_code='AE'),
    'AE-VIS-20260201-022', DATE '2026-02-01', DATE '2026-08-01', 1);

-- ---------------------------------------------------------------
-- 9. CREW MEMBERS
-- ---------------------------------------------------------------
INSERT INTO crew_members (airline_id, first_name, last_name, role, license_number, license_expiry,
    passport_number, nationality_id, email)
VALUES (
    (SELECT airline_id FROM airlines WHERE iata_code='EK'),
    'James','Williams','CAPTAIN','ATPL-UK-00123', DATE '2028-12-31',
    'GB1111111',
    (SELECT country_id FROM countries WHERE iso2_code='GB'),
    'j.williams@emirates.com');

INSERT INTO crew_members (airline_id, first_name, last_name, role,
    passport_number, nationality_id, email)
VALUES (
    (SELECT airline_id FROM airlines WHERE iata_code='EK'),
    'Aisha','Al-Mansoori','PURSER',
    'AE5554441',
    (SELECT country_id FROM countries WHERE iso2_code='AE'),
    'a.mansoori@emirates.com');

INSERT INTO crew_members (airline_id, first_name, last_name, role, license_number, license_expiry,
    passport_number, nationality_id, email)
VALUES (
    (SELECT airline_id FROM airlines WHERE iata_code='RJ'),
    'Khalid','Hamdan','CAPTAIN','ATPL-JO-00456', DATE '2027-06-30',
    'JO2224441',
    (SELECT country_id FROM countries WHERE iso2_code='JO'),
    'k.hamdan@rj.com');

-- ---------------------------------------------------------------
-- 10. FLIGHT CREW ASSIGNMENTS
-- ---------------------------------------------------------------
INSERT INTO flight_crew (flight_id, crew_id, role_on_flight)
VALUES (
    (SELECT flight_id FROM flights WHERE flight_number='EK201' AND ROWNUM=1),
    (SELECT crew_id   FROM crew_members WHERE passport_number='GB1111111'),
    'CAPTAIN');

INSERT INTO flight_crew (flight_id, crew_id, role_on_flight)
VALUES (
    (SELECT flight_id FROM flights WHERE flight_number='EK201' AND ROWNUM=1),
    (SELECT crew_id   FROM crew_members WHERE passport_number='AE5554441'),
    'PURSER');

-- ---------------------------------------------------------------
-- 11. BOOKINGS  (using the package)
-- ---------------------------------------------------------------
DECLARE
    v_bk NUMBER; v_pnr VARCHAR2(10);
BEGIN
    pkg_bookings.create_booking(
        (SELECT passenger_id FROM passengers WHERE passport_number='PS1234567'),
        (SELECT flight_id FROM flights WHERE flight_number='EK201' AND ROWNUM=1),
        'BUSINESS','4A',NULL, v_bk, v_pnr);
    DBMS_OUTPUT.PUT_LINE('Booking 1 PNR: ' || v_pnr);

    pkg_bookings.create_booking(
        (SELECT passenger_id FROM passengers WHERE passport_number='US9876543'),
        (SELECT flight_id FROM flights WHERE flight_number='EK101' AND ROWNUM=1),
        'ECONOMY','24C',NULL, v_bk, v_pnr);
    DBMS_OUTPUT.PUT_LINE('Booking 2 PNR: ' || v_pnr);

    pkg_bookings.create_booking(
        (SELECT passenger_id FROM passengers WHERE passport_number='JO5551234'),
        (SELECT flight_id FROM flights WHERE flight_number='RJ106' AND ROWNUM=1),
        'BUSINESS','2B',NULL, v_bk, v_pnr);
    DBMS_OUTPUT.PUT_LINE('Booking 3 PNR: ' || v_pnr);

    pkg_bookings.create_booking(
        (SELECT passenger_id FROM passengers WHERE passport_number='SA7779999'),
        (SELECT flight_id FROM flights WHERE flight_number='EK201' AND ROWNUM=1),
        'FIRST','1A','VGML', v_bk, v_pnr);
    DBMS_OUTPUT.PUT_LINE('Booking 4 PNR: ' || v_pnr);
END;
/

-- ---------------------------------------------------------------
-- 12. BAGGAGE
-- ---------------------------------------------------------------
DECLARE
    v_tag VARCHAR2(20);
    v_pnr_ahmed VARCHAR2(10);
    v_pnr_mo    VARCHAR2(10);
BEGIN
    SELECT b.booking_reference INTO v_pnr_ahmed
    FROM bookings b JOIN passengers p ON p.passenger_id = b.passenger_id
    WHERE p.passport_number = 'PS1234567' AND ROWNUM=1;

    SELECT b.booking_reference INTO v_pnr_mo
    FROM bookings b JOIN passengers p ON p.passenger_id = b.passenger_id
    WHERE p.passport_number = 'JO5551234' AND ROWNUM=1;

    v_tag := pkg_bookings.add_baggage(v_pnr_ahmed, 23.5, 'CHECKED');
    DBMS_OUTPUT.PUT_LINE('Ahmed bag tag: ' || v_tag);

    v_tag := pkg_bookings.add_baggage(v_pnr_mo, 18.0, 'CHECKED');
    DBMS_OUTPUT.PUT_LINE('Mohammed bag tag: ' || v_tag);
END;
/

-- ---------------------------------------------------------------
-- 13. IMMIGRATION RECORDS
-- ---------------------------------------------------------------
INSERT INTO immigration_records (passenger_id, flight_id, airport_id, movement_type, processing_method, status)
VALUES (
    (SELECT passenger_id FROM passengers WHERE passport_number='PS1234567'),
    (SELECT flight_id FROM flights WHERE flight_number='EK201' AND ROWNUM=1),
    (SELECT airport_id FROM airports WHERE iata_code='DXB'),
    'EXIT', 'MANUAL', 'CLEARED');

INSERT INTO immigration_records (passenger_id, flight_id, airport_id, movement_type, processing_method, status)
VALUES (
    (SELECT passenger_id FROM passengers WHERE passport_number='US9876543'),
    (SELECT flight_id FROM flights WHERE flight_number='EK101' AND ROWNUM=1),
    (SELECT airport_id FROM airports WHERE iata_code='DXB'),
    'EXIT', 'E_GATE', 'CLEARED');

-- ---------------------------------------------------------------
-- 14. RETURNEE SAMPLE CASE
-- ---------------------------------------------------------------
DECLARE
    v_rid NUMBER;
BEGIN
    INSERT INTO passengers (first_name, last_name, date_of_birth, gender,
        nationality_id, passport_number, passport_expiry, passport_country_id)
    VALUES ('Unknown','Traveller', DATE '1980-01-01','M',
        (SELECT country_id FROM countries WHERE iso2_code='TR'),
        'TR_FORGED_001', DATE '2030-01-01',
        (SELECT country_id FROM countries WHERE iso2_code='TR'));

    v_rid := pkg_returnees.register_returnee(
        p_passenger_id    => (SELECT passenger_id FROM passengers WHERE passport_number='TR_FORGED_001'),
        p_original_flight => (SELECT flight_id FROM flights WHERE flight_number='TK780' AND ROWNUM=1),
        p_return_reason   => 'FORGED_DOCUMENTS',
        p_country_iso2    => 'TR',
        p_deportation_order => 'DEP-DXB-2026-00123',
        p_escort_required => 'Y',
        p_notes           => 'Forged entry visa detected at primary inspection.');

    pkg_returnees.start_detention(v_rid, 'Dubai Airport Detention Center - Block C');
    DBMS_OUTPUT.PUT_LINE('Returnee case created: ' || v_rid);
END;
/

COMMIT;

-- ---------------------------------------------------------------
-- 15. VERIFICATION QUERIES
-- ---------------------------------------------------------------
SELECT 'Countries'   AS entity, COUNT(*) AS cnt FROM countries   UNION ALL
SELECT 'Airports',   COUNT(*) FROM airports    UNION ALL
SELECT 'Airlines',   COUNT(*) FROM airlines    UNION ALL
SELECT 'Aircraft',   COUNT(*) FROM aircraft    UNION ALL
SELECT 'Flights',    COUNT(*) FROM flights     UNION ALL
SELECT 'Passengers', COUNT(*) FROM passengers  UNION ALL
SELECT 'Bookings',   COUNT(*) FROM bookings    UNION ALL
SELECT 'Baggage',    COUNT(*) FROM baggage     UNION ALL
SELECT 'Crew',       COUNT(*) FROM crew_members UNION ALL
SELECT 'Returnees',  COUNT(*) FROM returnees   UNION ALL
SELECT 'Visas',      COUNT(*) FROM visa_records UNION ALL
SELECT 'Audit Log',  COUNT(*) FROM audit_log;
