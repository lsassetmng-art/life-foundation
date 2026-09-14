# P0 Master Data Database Persistence

status: implementation_source
canonical_exact_sha256: 79a34b4cd95b272fb6b4622450ec4afe479190d79419aa5c53e0485ab9e92f95

## Authority

The live database is not design authority.

Authority order:

1. canonical design under `02.ERP-system`
2. P0 physical authority exact
3. P0 database migration persistence exact
4. this implementation bundle
5. live database state

Canonical persistence exact:

`02.ERP-system/52.master-data/920.meta/9252000010_P0_MASTER_DATA_DB_MIGRATION_PERSISTENCE_EXACT.md`

## Bundle

- `p0/001_P0_MASTER_DATA_FORWARD.sql`
- `p0/002_P0_MASTER_DATA_ADOPTION_VERIFY.sql`
- `p0/apply-p0-master-data.sh`

## Forward source provenance

The forward migration is composed from the three accepted successful P0
database changesets, with only their outer transaction boundaries removed
so the complete P0 transition can execute atomically as one transaction.

- CUT1 Customer/Supplier:
  `d2c3eb4c5c50957f3e04b1e1711d3f11c0a7c622069856240c8bf9f752b62554`
- CUT2 Item/UOM/Warehouse:
  `f975acae0dc73d2327a350951d9fcc64c9110767edba7bd0393c5db8a78cab6f`
- CUT3 public VIEW-only / reason ownership:
  `4d4f73bb60f3179b6f1a8d97121cdc7efec708d7654ee8584c15fbb6b1b7991a`

No historical proposal SQL is executable authority.

## State model

The wrapper classifies the target as exactly one of:

- `PRE_P0_EXACT`
- `P0_POST_STATE`
- `UNKNOWN_OR_PARTIAL`

Behavior:

- `P0_POST_STATE`: never replay forward; run read-only adoption verification
- `PRE_P0_EXACT`: forward execution requires separate explicit DB GO
- `UNKNOWN_OR_PARTIAL`: fail closed; no repair

The currently accepted live environment is:

`P0_POST_STATE_ADOPTION`

Therefore the forward migration must not be replayed against the current live database.

## Public schema

`PUBLIC_SCHEMA_POLICY=VIEW_ONLY`

Accepted P0 post-state:

- ordinary public views: 131
- public non-view relations: 0
- public routines: 0
- public user triggers: 0
- explicit public-view DML grants: 0

The P0 interface relocation set contains 29 exact function signatures in
`integration`.

The `integration` schema is not exclusive to Master Data. Unrelated
integration functions do not affect the P0 signature count.

## Master authority

- Product: `master_data.product_core`
- Item: `master_data.item_core`
- SKU: `master_data.master_identifier`, `identifier_type=SKU`
- UOM: `master_data.unit_of_measure`
- Unit Conversion: `master_data.unit_of_measure_conversion`
- Warehouse shared reference: `master_data.warehouse_reference`
- Location: `master_data.location_core`
- Supplier: `master_data.supplier_core`
- Customer: `master_data.customer_core`
- Shared identity: `master_data.master_record.master_record_id`

Business reason ownership:

- Stock Movement Reason: `inventory.stock_movement_reason`
- Inventory Adjustment Reason: `inventory.inventory_adjustment_reason`
- Return Reason: `sales.return_reason`
- Generic audit/mutation reason: `core.reason_code_master`

## Out of scope

This P0 change does not relocate or redefine:

- company authority
- authentication/login account authority
- session authority
- authorization/role authority
- operational bigint warehouse identifiers
- staging/raw input identity boundaries

## Execution

Execution mechanism:

`psql "$DATABASE_URL"`

Never log the value of `DATABASE_URL`.

No automatic retry is permitted.

No automatic reverse/down migration is provided.

After a committed defect:

1. investigate read-only
2. make a canonical decision if required
3. obtain explicit repair GO
4. apply a forward repair

Greenfield full bootstrap is outside this change unit.

No migration ledger table is introduced by P0.
