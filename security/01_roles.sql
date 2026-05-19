-- =============================================================
-- FILE: security/01_roles.sql
-- DESC: Role definitions for RBAC
-- Run as DBA or SECURITYADMIN
-- =============================================================

-- ---------------------------------------------------------------
-- Drop roles if re-running (ignore errors if not exist)
-- ---------------------------------------------------------------
BEGIN EXECUTE IMMEDIATE 'DROP ROLE airline_admin';     EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP ROLE airline_agent';     EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP ROLE immigration_officer'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP ROLE security_auditor';  EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP ROLE readonly_user';     EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- ---------------------------------------------------------------
-- Create roles
-- ---------------------------------------------------------------

-- Full administrative access to airline operational data
CREATE ROLE airline_admin;

-- Front-line agent: bookings, check-in, baggage
CREATE ROLE airline_agent;

-- Immigration officer: immigration records, returnees, visas
CREATE ROLE immigration_officer;

-- Read-only access to audit trail (compliance / security team)
CREATE ROLE security_auditor;

-- Reporting / BI access — all views, no DML
CREATE ROLE readonly_user;
