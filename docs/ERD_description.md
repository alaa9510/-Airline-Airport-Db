# Entity-Relationship Description
## International Airline & Airport Management System

---

## Core Entity Relationships

```
COUNTRIES
   |-- (1:N) --> AIRPORTS --> (1:N) --> GATES
   |-- (1:N) --> AIRLINES
                    |-- (1:N) --> AIRCRAFT
                    |-- (1:N) --> FLIGHTS <-- AIRCRAFT, GATES
                                    |-- (1:N) --> BOOKINGS
                                                     |-- (1:1) --> BOARDING_PASSES
                                                     |-- (1:N) --> BAGGAGE
                    |-- (1:N) --> CREW_MEMBERS
                                    |-- (N:M) --> FLIGHTS (via FLIGHT_CREW)

PASSENGERS
   |-- (1:N) --> BOOKINGS
   |-- (1:N) --> VISA_RECORDS
   |-- (1:N) --> IMMIGRATION_RECORDS
   |-- (1:N) --> RETURNEES

ALL SENSITIVE TABLES --> AUDIT_LOG (append-only)
```

---

## Table Descriptions

### Reference Tables
| Table | PK | Key Attributes |
|---|---|---|
| `countries` | country_id | iso2_code (UNIQUE), iso3_code, country_name, region |

### Infrastructure
| Table | PK | Key Attributes |
|---|---|---|
| `airports` | airport_id | iata_code (UNIQUE), city, country_id, timezone, lat/long |
| `gates` | gate_id | airport_id, terminal, gate_number, gate_type, status |

### Airline Operations
| Table | PK | Key Attributes |
|---|---|---|
| `airlines` | airline_id | iata_code (UNIQUE), airline_name, country_id |
| `aircraft` | aircraft_id | registration (UNIQUE), airline_id, model, cap_economy/business/first |
| `flights` | flight_id | flight_number, airline_id, origin/dest airports, aircraft_id, status |
| `crew_members` | crew_id | airline_id, role, license_number, passport_number (UNIQUE) |
| `flight_crew` | flight_crew_id | flight_id, crew_id, role_on_flight |

### Passenger Journey
| Table | PK | Key Attributes |
|---|---|---|
| `passengers` | passenger_id | passport_number (UNIQUE), nationality_id, ff_tier, is_blacklisted |
| `bookings` | booking_id | booking_reference (UNIQUE), passenger_id, flight_id, seat, fare, status |
| `boarding_passes` | boarding_pass_id | booking_id (UNIQUE), gate, barcode, is_valid |
| `baggage` | baggage_id | tag_number (UNIQUE), booking_id, weight_kg, status, is_flagged |

### Immigration & Compliance
| Table | PK | Key Attributes |
|---|---|---|
| `visa_records` | visa_id | passenger_id, visa_type, issuing_country_id, expiry_date, status |
| `immigration_records` | record_id | passenger_id, flight_id, airport_id, movement_type, status |
| `returnees` | returnee_id | passenger_id, return_reason, detention details, country_to_return |

### Audit
| Table | PK | Key Attributes |
|---|---|---|
| `audit_log` | audit_id | table_name, operation, old/new JSON, changed_by, ip_address |

---

## Key Business Rules

1. **No overbooking** - Trigger checks seat capacity before every booking INSERT.
2. **Passport validity** - 6-month rule enforced at booking time via trigger.
3. **Blacklist check** - Package rejects blacklisted passengers at booking.
4. **Auto-refund on flight cancellation** - All active bookings marked REFUNDED.
5. **Immutable audit log** - UPDATE/DELETE on audit_log raises security error.
6. **Auto-refuse entry** - Immigration package auto-creates returnee case on doc failure.
7. **Nightly visa expiry** - Scheduled job marks expired visas at 00:05 daily.
8. **VPD row filtering** - Airline agents see only their airline's booking data (Oracle RLS).

---

## Status State Machines

### Flight Status
```
SCHEDULED -> BOARDING -> DEPARTED -> IN_AIR -> LANDED -> ARRIVED
          -> DELAYED
          -> CANCELLED
          -> DIVERTED
```

### Booking Status
```
CONFIRMED -> CHECKED_IN -> BOARDED
          -> CANCELLED
          -> NO_SHOW
          -> WAITLISTED
```

### Returnee Status
```
PENDING -> DETAINED -> ESCORTED -> RETURNED
        -> RELEASED
        -> APPEALING
        -> TRANSFERRED
```

### Baggage Status
```
CHECKED_IN -> LOADED -> IN_TRANSIT -> ARRIVED -> DELIVERED
           -> LOST
           -> DAMAGED
           -> HELD_CUSTOMS
```

### Visa Status
```
PENDING -> VALID -> EXPIRED  (auto - nightly scheduler)
               -> CANCELLED
               -> SUSPENDED
```

---

## Security Architecture

```
Application Users
       |
       v
  RBAC Roles
  +-----------------+--------------------+-------------------+
  | airline_admin   | immigration_officer| security_auditor  |
  | airline_agent   | readonly_user      |                   |
  +-----------------+--------------------+-------------------+
       |                    |
       v                    v
  VPD Policy           Package APIs
  (row-level)          (business logic)
       |                    |
       v                    v
   Base Tables         Audit Triggers
                       (append-only log)
```
