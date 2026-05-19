-- =============================================================
-- FILE: performance/01_partitioning.sql
-- DESC: Range partitioning on large tables and materialized views
--       for common reporting queries
-- NOTE: Run as airdb_owner; requires Oracle Partitioning option
-- =============================================================

-- ---------------------------------------------------------------
-- PARTITIONED version of FLIGHTS
-- (Replace the original table with this for large deployments)
-- ---------------------------------------------------------------
-- Range partition by year of scheduled_departure
-- Each year gets its own partition; pre-create a few years

CREATE TABLE flights_part (
    flight_id               NUMBER          NOT NULL,
    airline_id              NUMBER          NOT NULL,
    flight_number           VARCHAR2(10)    NOT NULL,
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
    status                  VARCHAR2(20),
    delay_minutes           NUMBER(4) DEFAULT 0,
    delay_reason            VARCHAR2(300),
    created_at              TIMESTAMP DEFAULT SYSTIMESTAMP,
    updated_at              TIMESTAMP DEFAULT SYSTIMESTAMP,
    CONSTRAINT pk_flights_part PRIMARY KEY (flight_id, scheduled_departure)
)
PARTITION BY RANGE (scheduled_departure) INTERVAL (NUMTOYMINTERVAL(1,'YEAR'))
(
    PARTITION p_before_2023 VALUES LESS THAN (TIMESTAMP '2023-01-01 00:00:00'),
    PARTITION p_2023        VALUES LESS THAN (TIMESTAMP '2024-01-01 00:00:00'),
    PARTITION p_2024        VALUES LESS THAN (TIMESTAMP '2025-01-01 00:00:00'),
    PARTITION p_2025        VALUES LESS THAN (TIMESTAMP '2026-01-01 00:00:00'),
    PARTITION p_2026        VALUES LESS THAN (TIMESTAMP '2027-01-01 00:00:00')
);

-- ---------------------------------------------------------------
-- PARTITIONED version of BOOKINGS
-- ---------------------------------------------------------------
CREATE TABLE bookings_part (
    booking_id          NUMBER          NOT NULL,
    booking_reference   VARCHAR2(10)    NOT NULL,
    passenger_id        NUMBER          NOT NULL,
    flight_id           NUMBER          NOT NULL,
    booking_date        TIMESTAMP       NOT NULL,
    travel_class        VARCHAR2(15),
    seat_number         VARCHAR2(5),
    seat_type           VARCHAR2(10),
    base_fare           NUMBER(10,2),
    taxes               NUMBER(10,2),
    total_fare          NUMBER(10,2),
    currency            CHAR(3),
    payment_status      VARCHAR2(20),
    booking_status      VARCHAR2(20),
    checked_in_at       TIMESTAMP,
    boarded_at          TIMESTAMP,
    special_meal        VARCHAR2(20),
    created_at          TIMESTAMP DEFAULT SYSTIMESTAMP,
    updated_at          TIMESTAMP DEFAULT SYSTIMESTAMP,
    CONSTRAINT pk_bookings_part PRIMARY KEY (booking_id, booking_date)
)
PARTITION BY RANGE (booking_date) INTERVAL (NUMTOYMINTERVAL(1,'YEAR'))
(
    PARTITION p_before_2023 VALUES LESS THAN (TIMESTAMP '2023-01-01 00:00:00'),
    PARTITION p_2023        VALUES LESS THAN (TIMESTAMP '2024-01-01 00:00:00'),
    PARTITION p_2024        VALUES LESS THAN (TIMESTAMP '2025-01-01 00:00:00'),
    PARTITION p_2025        VALUES LESS THAN (TIMESTAMP '2026-01-01 00:00:00'),
    PARTITION p_2026        VALUES LESS THAN (TIMESTAMP '2027-01-01 00:00:00')
);

-- ---------------------------------------------------------------
-- MATERIALIZED VIEW: Daily flight summary
-- Refreshed nightly
-- ---------------------------------------------------------------
CREATE MATERIALIZED VIEW mv_daily_flight_summary
BUILD DEFERRED
REFRESH COMPLETE ON DEMAND
ENABLE QUERY REWRITE
AS
SELECT
    TRUNC(CAST(f.scheduled_departure AT TIME ZONE 'UTC' AS DATE)) AS flight_date,
    ap_o.iata_code                                                  AS origin,
    ap_d.iata_code                                                  AS destination,
    al.iata_code                                                    AS airline,
    COUNT(f.flight_id)                                              AS total_flights,
    SUM(CASE WHEN f.status = 'CANCELLED' THEN 1 ELSE 0 END)        AS cancelled,
    SUM(CASE WHEN f.status = 'DELAYED'   THEN 1 ELSE 0 END)        AS delayed,
    AVG(NVL(f.delay_minutes, 0))                                    AS avg_delay_min,
    COUNT(DISTINCT b.booking_id)                                    AS total_bookings,
    SUM(b.total_fare)                                               AS total_revenue
FROM   flights  f
JOIN   airlines  al   ON al.airline_id   = f.airline_id
JOIN   airports  ap_o ON ap_o.airport_id = f.origin_airport_id
JOIN   airports  ap_d ON ap_d.airport_id = f.destination_airport_id
LEFT   JOIN bookings b ON b.flight_id    = f.flight_id
                       AND b.booking_status NOT IN ('CANCELLED')
GROUP  BY
    TRUNC(CAST(f.scheduled_departure AT TIME ZONE 'UTC' AS DATE)),
    ap_o.iata_code, ap_d.iata_code, al.iata_code;

-- Index on the MV for fast lookups
CREATE INDEX idx_mv_flight_summary_date
    ON mv_daily_flight_summary (flight_date, airline);

-- ---------------------------------------------------------------
-- MATERIALIZED VIEW: Monthly revenue by airline
-- ---------------------------------------------------------------
CREATE MATERIALIZED VIEW mv_monthly_revenue
BUILD DEFERRED
REFRESH COMPLETE ON DEMAND
ENABLE QUERY REWRITE
AS
SELECT
    TRUNC(b.booking_date, 'MM')             AS booking_month,
    al.iata_code                            AS airline,
    al.airline_name,
    b.travel_class,
    b.currency,
    COUNT(b.booking_id)                     AS bookings,
    SUM(b.total_fare)                       AS gross_revenue,
    SUM(b.taxes)                            AS tax_collected,
    SUM(b.base_fare)                        AS net_revenue,
    AVG(b.total_fare)                       AS avg_fare
FROM   bookings b
JOIN   flights  f  ON f.flight_id   = b.flight_id
JOIN   airlines al ON al.airline_id = f.airline_id
WHERE  b.booking_status NOT IN ('CANCELLED')
GROUP  BY TRUNC(b.booking_date, 'MM'), al.iata_code, al.airline_name,
          b.travel_class, b.currency;

-- ---------------------------------------------------------------
-- Schedule nightly MV refresh (Oracle DBMS_SCHEDULER)
-- ---------------------------------------------------------------
BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'JOB_REFRESH_MVS',
        job_type        => 'PLSQL_BLOCK',
        job_action      => '
            BEGIN
                DBMS_MVIEW.REFRESH(''MV_DAILY_FLIGHT_SUMMARY'', ''C'');
                DBMS_MVIEW.REFRESH(''MV_MONTHLY_REVENUE'',       ''C'');
            END;',
        start_date      => TRUNC(SYSDATE + 1),
        repeat_interval => 'FREQ=DAILY; BYHOUR=1; BYMINUTE=0',
        enabled         => TRUE,
        comments        => 'Nightly refresh of reporting materialized views'
    );
END;
/

-- ---------------------------------------------------------------
-- DBMS_STATS: Gather optimizer statistics after initial load
-- ---------------------------------------------------------------
-- Run after bulk data loads for accurate query plans:
-- EXEC DBMS_STATS.GATHER_SCHEMA_STATS('AIRDB_OWNER', CASCADE => TRUE);

COMMIT;
