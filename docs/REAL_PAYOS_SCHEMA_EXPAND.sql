-- REAL_PAYOS_SCHEMA_EXPAND.sql: additive, nullable, idempotent. NOT YET APPLIED to any database.
-- Run only at Gate C step C1, after a verified backup of aicos_payment, with:
--   Get-Content -Raw <this file> | docker exec -i aicos-main-postgres psql -U aicos_admin -d aicos_payment -v ON_ERROR_STOP=1
BEGIN;
SET LOCAL lock_timeout = '5s';
ALTER TABLE payment.payments              ADD COLUMN IF NOT EXISTS bank_qr_payload character varying(512) NULL;
ALTER TABLE payment.session_bill_attempts ADD COLUMN IF NOT EXISTS bank_qr_payload character varying(512) NULL;
COMMIT;

-- REQUIRED with the expand: payment_svc has column-level UPDATE on session_bill_attempts, so the new column needs its own grant.
-- Without it, a Bill QR fails with 42501 after payOS has already created the link (found 2026-11-25).
GRANT UPDATE (bank_qr_payload) ON payment.session_bill_attempts TO payment_svc;
