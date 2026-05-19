# ✈️ International Airline & Airport Management System

A production-grade Oracle SQL / PL/SQL database solution for managing all aspects of international airline and airport operations — passengers, flights, returnees, immigration, crew, baggage, and security auditing.

---

## 📁 Project Structure

```
airline_airport_db/
├── schema/
│   ├── 01_sequences.sql          -- Auto-increment sequences
│   ├── 02_tables.sql             -- All core tables & constraints
│   └── 03_indexes.sql            -- Performance indexes
├── plsql/
│   ├── 01_pkg_passengers.sql     -- Passenger management package
│   ├── 02_pkg_flights.sql        -- Flight operations package
│   ├── 03_pkg_bookings.sql       -- Booking & ticketing package
│   ├── 04_pkg_returnees.sql      -- Returnee & deportation package
│   ├── 05_pkg_immigration.sql    -- Immigration & visa package
│   ├── 06_triggers.sql           -- All database triggers
│   └── 07_functions.sql          -- Standalone utility functions
├── views/
│   └── 01_views.sql              -- Reporting & operational views
├── security/
│   ├── 01_roles.sql              -- Role definitions
│   ├── 02_users.sql              -- Application users
│   └── 03_privileges.sql         -- Grant statements & VPD policies
├── performance/
│   └── 01_partitioning.sql       -- Partitioned tables & materialized views
├── tests/
│   └── 01_test_data.sql          -- Sample / seed data for testing
└── docs/
    └── ERD_description.md        -- Entity-relationship descriptions
```

---

## 🗄️ Core Entities

| Entity | Description |
|---|---|
| **COUNTRIES** | Reference table of world nations |
| **AIRPORTS** | International airports (IATA codes, timezone) |
| **AIRLINES** | Registered airline carriers |
| **AIRCRAFT** | Fleet registry per airline |
| **GATES** | Terminal gates per airport |
| **FLIGHTS** | Scheduled & historical flight records |
| **PASSENGERS** | Traveller personal & passport data |
| **BOOKINGS** | Reservations linking passengers ↔ flights |
| **BOARDING_PASSES** | Issued boarding passes with seat & barcode |
| **BAGGAGE** | Checked-baggage tracking per booking |
| **RETURNEES** | Deportees / refused-entry passengers |
| **IMMIGRATION_RECORDS** | Entry/exit stamps per passenger per flight |
| **VISA_RECORDS** | Visa details tied to passengers |
| **CREW_MEMBERS** | Airline crew registry |
| **FLIGHT_CREW** | Crew assignments per flight |
| **AUDIT_LOG** | Tamper-proof change-data-capture log |

---

## 🔐 Security Model

- **Role-based access control (RBAC):** `AIRLINE_ADMIN`, `AIRLINE_AGENT`, `IMMIGRATION_OFFICER`, `SECURITY_AUDITOR`, `READONLY_USER`
- **Virtual Private Database (VPD):** row-level filtering so agents only see their own airline's data
- **Audit triggers:** every INSERT / UPDATE / DELETE on sensitive tables is logged to `AUDIT_LOG`
- **Password hashing:** passenger contact credentials stored with `DBMS_CRYPTO` SHA-256
- **Column encryption:** passport numbers encrypted at rest via `DBMS_CRYPTO`

---

## ⚡ Performance Design

- Composite B-tree indexes on high-cardinality join columns
- Range partitioning on `FLIGHTS` and `BOOKINGS` by year
- Materialized views for common reports (daily manifests, occupancy)
- `RESULT_CACHE` on frequently called read-only functions

---

## 🚀 Installation Order

Run scripts in this exact order against an Oracle 19c+ database:

```sql
-- 1. Schema
@schema/01_sequences.sql
@schema/02_tables.sql
@schema/03_indexes.sql

-- 2. PL/SQL
@plsql/07_functions.sql
@plsql/01_pkg_passengers.sql
@plsql/02_pkg_flights.sql
@plsql/03_pkg_bookings.sql
@plsql/04_pkg_returnees.sql
@plsql/05_pkg_immigration.sql
@plsql/06_triggers.sql

-- 3. Views
@views/01_views.sql

-- 4. Security
@security/01_roles.sql
@security/02_users.sql
@security/03_privileges.sql

-- 5. Performance
@performance/01_partitioning.sql

-- 6. Seed data (dev/test only)
@tests/01_test_data.sql
```

---

## 📋 Requirements

- Oracle Database 19c or later
- DBA privileges for initial setup
- Oracle Advanced Security option (for TDE / VPD features)

---

## 👤 Author

Built with SQL & PL/SQL best practices for international airline/airport operations.
