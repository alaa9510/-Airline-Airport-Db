-- =============================================================
-- FILE: security/02_users.sql
-- DESC: Application database users
-- NOTE: Change passwords before deploying to production!
-- =============================================================

-- ---------------------------------------------------------------
-- Application schema owner (holds all objects)
-- ---------------------------------------------------------------
CREATE USER airdb_owner IDENTIFIED BY "Ch@ngeMe_Owner_2024!"
    DEFAULT TABLESPACE users
    TEMPORARY TABLESPACE temp
    QUOTA UNLIMITED ON users;

GRANT CONNECT, RESOURCE TO airdb_owner;
GRANT CREATE SEQUENCE, CREATE TABLE, CREATE VIEW,
      CREATE PROCEDURE, CREATE TRIGGER, CREATE JOB TO airdb_owner;

-- ---------------------------------------------------------------
-- Airline admin application user
-- ---------------------------------------------------------------
CREATE USER app_airline_admin IDENTIFIED BY "Ch@ngeMe_Admin_2024!"
    DEFAULT TABLESPACE users
    TEMPORARY TABLESPACE temp
    QUOTA 0 ON users;           -- No DDL quota; only DML via roles

GRANT CONNECT TO app_airline_admin;
GRANT airline_admin TO app_airline_admin;

-- ---------------------------------------------------------------
-- Airline agent application user
-- ---------------------------------------------------------------
CREATE USER app_airline_agent IDENTIFIED BY "Ch@ngeMe_Agent_2024!"
    DEFAULT TABLESPACE users
    TEMPORARY TABLESPACE temp
    QUOTA 0 ON users;

GRANT CONNECT TO app_airline_agent;
GRANT airline_agent TO app_airline_agent;

-- ---------------------------------------------------------------
-- Immigration officer application user
-- ---------------------------------------------------------------
CREATE USER app_immigration IDENTIFIED BY "Ch@ngeMe_Imm_2024!"
    DEFAULT TABLESPACE users
    TEMPORARY TABLESPACE temp
    QUOTA 0 ON users;

GRANT CONNECT TO app_immigration;
GRANT immigration_officer TO app_immigration;

-- ---------------------------------------------------------------
-- Security auditor (read-only on audit_log + views)
-- ---------------------------------------------------------------
CREATE USER app_auditor IDENTIFIED BY "Ch@ngeMe_Audit_2024!"
    DEFAULT TABLESPACE users
    TEMPORARY TABLESPACE temp
    QUOTA 0 ON users;

GRANT CONNECT TO app_auditor;
GRANT security_auditor TO app_auditor;

-- ---------------------------------------------------------------
-- BI / Reporting read-only user
-- ---------------------------------------------------------------
CREATE USER app_readonly IDENTIFIED BY "Ch@ngeMe_RO_2024!"
    DEFAULT TABLESPACE users
    TEMPORARY TABLESPACE temp
    QUOTA 0 ON users;

GRANT CONNECT TO app_readonly;
GRANT readonly_user TO app_readonly;

-- ---------------------------------------------------------------
-- Password policy: enforce complexity via Oracle profile
-- ---------------------------------------------------------------
CREATE PROFILE airdb_profile LIMIT
    FAILED_LOGIN_ATTEMPTS   5
    PASSWORD_LOCK_TIME      1/24        -- 1 hour lockout
    PASSWORD_LIFE_TIME      90          -- 90 days
    PASSWORD_REUSE_TIME     365
    PASSWORD_REUSE_MAX      12
    PASSWORD_VERIFY_FUNCTION ora12c_strong_verify_function
    SESSIONS_PER_USER       10
    IDLE_TIME               30;         -- 30-minute idle disconnect

-- Apply profile to all app users
ALTER USER app_airline_admin  PROFILE airdb_profile;
ALTER USER app_airline_agent  PROFILE airdb_profile;
ALTER USER app_immigration    PROFILE airdb_profile;
ALTER USER app_auditor        PROFILE airdb_profile;
ALTER USER app_readonly       PROFILE airdb_profile;
