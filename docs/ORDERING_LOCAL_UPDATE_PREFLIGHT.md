# Ordering local update preflight — 2026-11-12

User approved checking compatibility and updating Ordering only, without migrations or database changes. Result: **BLOCKED before build/deploy**. Existing Ordering and all other containers retained; no test order, login, migration or data mutation executed.

## Evidence

- Runtime image built 2026-11-04; assembly lacks ExpectedTableSession. Mobile capability guard therefore refuses add-more before POST.
- PostgreSQL target: Docker `aicos-main-postgres`, database `aicos_ordering`, schema `ordering`. Catalog/history checks executed inside BEGIN READ ONLY; transaction_read_only=on verified. This is the new main stack, not the old Windows aicos_db.
- Seven existing Ordering schema tables, including migration history. Eight applied migrations, latest `20261101173630_TableBillRequest`.
- Missing `orders.fulfillment_mode`, `kitchen_admission_outbox`, `kitchen_admission_reconcile_state`, `fulfillment_receipts`, `order_fulfillment_projection`.
- Current OrderingDbContext maps those objects. In particular normal Order queries read fulfillment_mode even with Cup flags OFF. Deploying the full current source against this schema would risk undefined_column errors.
- Pending source migrations: `20261106164220_KitchenAdmissionOutbox`, `20261106183340_OrderingCupFulfillmentFoundation`. No SQL from these migrations executed.
- Database__MigrateOnStartup=false in runtime; unchanged.
- Existing Ordering ID `5a5381dd19deb9e1c181d926ced18658b619d7a2c3215cb26f90fe5516e9aec1`, image `sha256:5b6197ba70bf4e34ce1cfa4884cf892f9a57af8a5441dbef8f4d8028a59ec1a8`, started `2026-11-12T15:20:13.435136416Z`; unchanged after checks.

Initial read probes used an unavailable postgres role and an incorrect quoted history name; both failed read-only before any mutation. Successful follow-up used configured admin name and actual lowercase history table. No credentials printed or changed.

## Options before replacing runtime

1. Prepare a separately tested schema-compatible backport of expectedSessionId validation and associated guards onto the pre-Cup source. It must include real session validation/idempotency/locking behavior, not merely advertise a capability. Keep current working tree and pending Cup development intact; build a separate local image and review before replacement. Requires source baseline/dependency assessment and tests; not implemented or certified by this preflight.
2. Review additive migration rollout separately: backup/restore, exact SQL, permissions, schema validation and explicit database approval. Only then deploy current full source with flags OFF and startup migration disabled. Migration approval is not implied by runtime-update approval.

Do not remove Mobile expectedSessionId checks or set capability true without implementing protection. No claim that the user can submit successfully yet.
