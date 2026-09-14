\set ON_ERROR_STOP on

-- ============================================================
-- P0 MASTER DATA FORWARD MIGRATION
-- canonical_exact_sha256: 79a34b4cd95b272fb6b4622450ec4afe479190d79419aa5c53e0485ab9e92f95
-- CUT1_SHA256: d2c3eb4c5c50957f3e04b1e1711d3f11c0a7c622069856240c8bf9f752b62554
-- CUT2_SHA256: f975acae0dc73d2327a350951d9fcc64c9110767edba7bd0393c5db8a78cab6f
-- CUT3_SHA256: 4d4f73bb60f3179b6f1a8d97121cdc7efec708d7654ee8584c15fbb6b1b7991a
--
-- FORWARD ONLY.
--
-- PRE_P0_EXACT classification belongs to the state-aware wrapper.
-- This SQL does not invent a synthetic pre-state object count.
--
-- The three accepted successful changesets retain their original
-- preconditions and execute inside this single outer transaction.
--
-- Accepted P0 post-state replay is explicitly rejected below.
-- ============================================================

BEGIN;

-- ============================================================
-- ACCEPTED P0 POST-STATE REPLAY GUARD
--
-- This is not a PRE_P0_EXACT classifier.
-- It only prevents direct replay when the accepted post-state is
-- already present.
-- ============================================================

WITH expected_signature(proname, identity_args) AS (
  VALUES
    ('act_approval', 'p_request_id uuid, p_action text, p_note text'),
    ('api_dashboard_summary', 'p_company_id uuid'),
    ('api_decide_and_apply', 'p_company_id uuid, p_approval_request_id bigint, p_decision text, p_approved_by text, p_note text'),
    ('api_pending_approvals', 'p_company_id uuid'),
    ('api_propose_policy_change', 'p_company_id uuid, p_policy_key text, p_policy_yaml text, p_requested_by text'),
    ('api_recent_audit', 'p_company_id uuid'),
    ('api_recent_healthcheck', 'p_company_id uuid'),
    ('approve_request', 'p_request_id uuid, p_actor_id uuid, p_note text'),
    ('create_ai_job', 'p_company_id uuid, p_job_type text, p_params jsonb, p_decided_by text'),
    ('create_approval_request', 'p_domain text, p_entity_type text, p_entity_id text, p_reason text, p_severity text, p_policy_id text'),
    ('enqueue_notification', 'p_company_id uuid, p_channel text, p_destination text, p_payload jsonb'),
    ('get_approval_requests', 'p_limit integer'),
    ('get_ng_events', 'p_company_id uuid'),
    ('get_ng_events', 'p_limit integer'),
    ('get_ng_events_all', ''),
    ('get_pending_ai_jobs', 'p_company_id uuid'),
    ('get_pending_ai_jobs_all', ''),
    ('get_pending_notifications', ''),
    ('is_admin', ''),
    ('is_ai_enabled', 'p_scope text'),
    ('mark_ai_event_swept', 'p_ai_event_id bigint'),
    ('mark_ai_job_done', 'p_ai_job_id bigint'),
    ('mark_ai_job_failed', 'p_ai_job_id bigint, p_err text'),
    ('mark_ai_job_running', 'p_ai_job_id bigint'),
    ('mark_notification_failed', 'p_id bigint, p_err text'),
    ('mark_notification_sent', 'p_id bigint'),
    ('my_company_id', ''),
    ('reject_request', 'p_request_id uuid, p_actor_id uuid, p_note text'),
    ('sweep_ai_event', 'p_company_id uuid, p_keep_days integer')
),
m AS (
  SELECT
    (
      SELECT count(*)
      FROM (
        VALUES
          ('master_data.master_record'),
          ('master_data.product_core'),
          ('master_data.item_core'),
          ('master_data.master_identifier'),
          ('master_data.unit_of_measure'),
          ('master_data.unit_of_measure_conversion'),
          ('master_data.warehouse_reference'),
          ('master_data.location_core'),
          ('master_data.supplier_core'),
          ('master_data.customer_core'),
          ('inventory.stock_movement_reason'),
          ('inventory.inventory_adjustment_reason'),
          ('sales.return_reason')
      ) x(object_name)
      WHERE to_regclass(object_name) IS NOT NULL
    ) AS p0_object_count,

    (
      SELECT count(*)
      FROM (
        VALUES
          ('sales.customer'),
          ('purchase.supplier_master'),
          ('sales.item'),
          ('core.uom'),
          ('core.uom_conversion')
      ) x(object_name)
      WHERE to_regclass(object_name) IS NOT NULL
    ) AS legacy_relation_count,

    (
      SELECT count(*)
      FROM pg_namespace
      WHERE nspname = 'master'
    ) AS legacy_master_schema_count,

    (
      SELECT count(*)
      FROM pg_class c
      JOIN pg_namespace n
        ON n.oid = c.relnamespace
      WHERE n.nspname = 'public'
        AND c.relkind = 'v'
    ) AS public_view_count,

    (
      SELECT count(*)
      FROM pg_class c
      JOIN pg_namespace n
        ON n.oid = c.relnamespace
      WHERE n.nspname = 'public'
        AND c.relkind IN ('r','p','m','S','f')
    ) AS public_non_view_relation_count,

    (
      SELECT count(*)
      FROM pg_proc p
      JOIN pg_namespace n
        ON n.oid = p.pronamespace
      WHERE n.nspname = 'public'
    ) AS public_routine_count,

    (
      SELECT count(*)
      FROM pg_trigger t
      JOIN pg_class c
        ON c.oid = t.tgrelid
      JOIN pg_namespace n
        ON n.oid = c.relnamespace
      WHERE n.nspname = 'public'
        AND NOT t.tgisinternal
    ) AS public_user_trigger_count,

    (
      SELECT count(*)
      FROM pg_proc p
      JOIN pg_namespace n
        ON n.oid = p.pronamespace
      JOIN expected_signature e
        ON e.proname = p.proname
       AND e.identity_args = pg_get_function_identity_arguments(p.oid)
      WHERE n.nspname = 'public'
        AND p.prokind = 'f'
    ) AS public_p0_signature_count,

    (
      SELECT count(*)
      FROM pg_proc p
      JOIN pg_namespace n
        ON n.oid = p.pronamespace
      JOIN expected_signature e
        ON e.proname = p.proname
       AND e.identity_args = pg_get_function_identity_arguments(p.oid)
      WHERE n.nspname = 'integration'
        AND p.prokind = 'f'
    ) AS integration_p0_signature_count,

    COALESCE((
      SELECT
        coalesce(c.reloptions, ARRAY[]::text[])
        @> ARRAY['security_barrier=true']
      FROM pg_class c
      JOIN pg_namespace n
        ON n.oid = c.relnamespace
      WHERE n.nspname = 'sales'
        AND c.relname = 'v_order_header_read'
    ), false) AS order_header_security_barrier,

    COALESCE((
      SELECT
        pg_get_viewdef(c.oid, true)
        LIKE '%integration.my_company_id()%'
      FROM pg_class c
      JOIN pg_namespace n
        ON n.oid = c.relnamespace
      WHERE n.nspname = 'sales'
        AND c.relname = 'v_order_header_read'
    ), false) AS order_header_company_scope
)
SELECT
  1 / (
    CASE
      WHEN
        p0_object_count = 13
        AND legacy_relation_count = 0
        AND legacy_master_schema_count = 0
        AND public_view_count = 131
        AND public_non_view_relation_count = 0
        AND public_routine_count = 0
        AND public_user_trigger_count = 0
        AND public_p0_signature_count = 0
        AND integration_p0_signature_count = 29
        AND order_header_security_barrier
        AND order_header_company_scope
      THEN 0
      ELSE 1
    END
  ) AS accepted_p0_post_state_replay_guard
FROM m;


-- ============================================================
-- BEGIN ACCEPTED CHANGESET: CUT1_CUSTOMER_SUPPLIER
-- SOURCE_SHA256: d2c3eb4c5c50957f3e04b1e1711d3f11c0a7c622069856240c8bf9f752b62554
-- ============================================================
\set ON_ERROR_STOP on


SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '180s';

-- ============================================================
-- 1. PRECONDITIONS
-- ============================================================

DO $$
BEGIN
  IF to_regclass('sales.customer') IS NULL THEN
    RAISE EXCEPTION 'PRECONDITION: sales.customer missing';
  END IF;

  IF to_regclass('purchase.supplier_master') IS NULL THEN
    RAISE EXCEPTION 'PRECONDITION: purchase.supplier_master missing';
  END IF;

  IF to_regclass('sales.customer_extension') IS NOT NULL THEN
    RAISE EXCEPTION 'PRECONDITION: sales.customer_extension already exists';
  END IF;

  IF to_regclass('purchase.supplier_extension') IS NOT NULL THEN
    RAISE EXCEPTION 'PRECONDITION: purchase.supplier_extension already exists';
  END IF;

  IF EXISTS (SELECT 1 FROM sales.customer LIMIT 1) THEN
    RAISE EXCEPTION 'PRECONDITION: sales.customer not empty';
  END IF;

  IF EXISTS (SELECT 1 FROM purchase.supplier_master LIMIT 1) THEN
    RAISE EXCEPTION 'PRECONDITION: purchase.supplier_master not empty';
  END IF;
END
$$;

-- References may only be NULL because old masters contain no rows.

DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM sales.billing_header
    WHERE customer_id IS NOT NULL LIMIT 1
  ) OR EXISTS (
    SELECT 1 FROM sales.customer_address
    WHERE customer_id IS NOT NULL LIMIT 1
  ) OR EXISTS (
    SELECT 1 FROM sales.customer_contact
    WHERE customer_id IS NOT NULL LIMIT 1
  ) OR EXISTS (
    SELECT 1 FROM sales.customer_payment_term
    WHERE customer_id IS NOT NULL LIMIT 1
  ) OR EXISTS (
    SELECT 1 FROM sales.order_header
    WHERE customer_id IS NOT NULL LIMIT 1
  ) OR EXISTS (
    SELECT 1 FROM sales.sales_quotation
    WHERE customer_id IS NOT NULL LIMIT 1
  ) THEN
    RAISE EXCEPTION 'PRECONDITION: non-null legacy customer reference exists';
  END IF;

  IF EXISTS (
    SELECT 1 FROM purchase.purchase_invoice
    WHERE supplier_id IS NOT NULL LIMIT 1
  ) OR EXISTS (
    SELECT 1 FROM purchase.purchase_order_header
    WHERE supplier_id IS NOT NULL LIMIT 1
  ) OR EXISTS (
    SELECT 1 FROM purchase.purchase_quotation
    WHERE supplier_id IS NOT NULL LIMIT 1
  ) OR EXISTS (
    SELECT 1 FROM purchase.supplier_address
    WHERE supplier_id IS NOT NULL LIMIT 1
  ) OR EXISTS (
    SELECT 1 FROM purchase.supplier_contact
    WHERE supplier_id IS NOT NULL LIMIT 1
  ) OR EXISTS (
    SELECT 1 FROM purchase.supplier_payment_term
    WHERE supplier_id IS NOT NULL LIMIT 1
  ) THEN
    RAISE EXCEPTION 'PRECONDITION: non-null legacy supplier reference exists';
  END IF;
END
$$;

-- ============================================================
-- 2. EXACT TYPE-CHANGE COLUMN SET
-- ============================================================

CREATE TEMP TABLE _p0_target_columns AS
SELECT
  c.oid AS relid,
  a.attnum
FROM (
  VALUES
    ('sales','customer','customer_id'),
    ('sales','billing_header','customer_id'),
    ('sales','customer_address','customer_id'),
    ('sales','customer_contact','customer_id'),
    ('sales','customer_payment_term','customer_id'),
    ('sales','order_header','customer_id'),
    ('sales','sales_quotation','customer_id'),

    ('purchase','supplier_master','supplier_id'),
    ('purchase','purchase_invoice','supplier_id'),
    ('purchase','purchase_order_header','supplier_id'),
    ('purchase','purchase_quotation','supplier_id'),
    ('purchase','supplier_address','supplier_id'),
    ('purchase','supplier_contact','supplier_id'),
    ('purchase','supplier_payment_term','supplier_id')
) AS x(schema_name,table_name,column_name)
JOIN pg_catalog.pg_namespace n
  ON n.nspname=x.schema_name
JOIN pg_catalog.pg_class c
  ON c.relnamespace=n.oid
 AND c.relname=x.table_name
JOIN pg_catalog.pg_attribute a
  ON a.attrelid=c.oid
 AND a.attname=x.column_name
 AND a.attnum > 0
 AND NOT a.attisdropped;

DO $$
DECLARE
  n integer;
BEGIN
  SELECT count(*) INTO n
  FROM _p0_target_columns;

  IF n <> 14 THEN
    RAISE EXCEPTION
      'EXPECTED_14_TARGET_COLUMNS_ACTUAL=%',
      n;
  END IF;
END
$$;

-- ============================================================
-- 3. DIRECT COLUMN-DEPENDENT VIEWS
-- ============================================================

CREATE TEMP TABLE _p0_direct_views AS
SELECT DISTINCT
  v.oid AS view_oid
FROM _p0_target_columns tc
JOIN pg_catalog.pg_depend d
  ON d.refobjid=tc.relid
 AND d.refobjsubid=tc.attnum
JOIN pg_catalog.pg_rewrite rw
  ON rw.oid=d.objid
JOIN pg_catalog.pg_class v
  ON v.oid=rw.ev_class
WHERE v.relkind='v'
  AND v.oid <> tc.relid;

-- ============================================================
-- 4. FULL VIEW-ON-VIEW DEPENDENCY CLOSURE
-- ============================================================

CREATE TEMP TABLE _p0_affected_views AS
WITH RECURSIVE closure(view_oid,depth,path) AS (
  SELECT
    view_oid,
    1,
    ARRAY[view_oid]
  FROM _p0_direct_views

  UNION ALL

  SELECT DISTINCT
    child.oid,
    c.depth + 1,
    c.path || child.oid
  FROM closure c
  JOIN pg_catalog.pg_depend d
    ON d.refobjid=c.view_oid
  JOIN pg_catalog.pg_rewrite rw
    ON rw.oid=d.objid
  JOIN pg_catalog.pg_class child
    ON child.oid=rw.ev_class
  WHERE child.relkind='v'
    AND child.oid <> c.view_oid
    AND NOT child.oid=ANY(c.path)
    AND c.depth < 20
)
SELECT
  view_oid,
  max(depth) AS depth
FROM closure
GROUP BY view_oid;

DO $$
DECLARE
  direct_count integer;
  closure_count integer;
BEGIN
  SELECT count(*) INTO direct_count
  FROM _p0_direct_views;

  SELECT count(*) INTO closure_count
  FROM _p0_affected_views;

  IF direct_count <> 19 THEN
    RAISE EXCEPTION
      'EXPECTED_DIRECT_VIEW_COUNT_19_ACTUAL=%',
      direct_count;
  END IF;

  IF closure_count <> 21 THEN
    RAISE EXCEPTION
      'EXPECTED_VIEW_CLOSURE_COUNT_21_ACTUAL=%',
      closure_count;
  END IF;
END
$$;

-- ============================================================
-- 5. SAVE DEFINITIONS / OWNER / OPTIONS
-- ============================================================

CREATE TEMP TABLE _p0_view_defs AS
SELECT
  a.view_oid,
  a.depth,
  n.nspname AS schema_name,
  c.relname AS view_name,
  pg_get_viewdef(c.oid,true) AS definition,
  pg_get_userbyid(c.relowner) AS owner_name,
  c.reloptions
FROM _p0_affected_views a
JOIN pg_catalog.pg_class c
  ON c.oid=a.view_oid
JOIN pg_catalog.pg_namespace n
  ON n.oid=c.relnamespace;

CREATE TEMP TABLE _p0_view_grants AS
SELECT
  g.table_schema AS schema_name,
  g.table_name AS view_name,
  g.grantee,
  g.privilege_type,
  g.is_grantable
FROM information_schema.role_table_grants g
JOIN _p0_view_defs d
  ON d.schema_name=g.table_schema
 AND d.view_name=g.table_name;

-- ============================================================
-- 6. SAVE PUBLIC WRITE-BRIDGE FUNCTIONS
-- ============================================================

CREATE TEMP TABLE _p0_public_trigger_functions AS
SELECT DISTINCT
  p.oid AS function_oid,
  pn.nspname AS function_schema,
  p.proname AS function_name,
  pg_get_function_identity_arguments(p.oid) AS identity_args
FROM _p0_affected_views a
JOIN pg_catalog.pg_class v
  ON v.oid=a.view_oid
JOIN pg_catalog.pg_namespace vn
  ON vn.oid=v.relnamespace
JOIN pg_catalog.pg_trigger t
  ON t.tgrelid=v.oid
 AND NOT t.tgisinternal
JOIN pg_catalog.pg_proc p
  ON p.oid=t.tgfoid
JOIN pg_catalog.pg_namespace pn
  ON pn.oid=p.pronamespace
WHERE vn.nspname='public';

-- Non-public affected views must not have IUD triggers.

DO $$
DECLARE
  n integer;
BEGIN
  SELECT count(*)
  INTO n
  FROM _p0_affected_views a
  JOIN pg_catalog.pg_class v
    ON v.oid=a.view_oid
  JOIN pg_catalog.pg_namespace vn
    ON vn.oid=v.relnamespace
  JOIN pg_catalog.pg_trigger t
    ON t.tgrelid=v.oid
   AND NOT t.tgisinternal
  WHERE vn.nspname <> 'public';

  IF n <> 0 THEN
    RAISE EXCEPTION
      'NONPUBLIC_AFFECTED_VIEW_TRIGGER_COUNT=%',
      n;
  END IF;
END
$$;

-- ============================================================
-- 7. NO UNKNOWN VIEW OF RENAMED MASTER TABLE
-- ============================================================

DO $$
DECLARE
  n integer;
BEGIN
  SELECT count(*)
  INTO n
  FROM information_schema.view_table_usage u
  WHERE (
       (u.table_schema='sales'
        AND u.table_name='customer')
    OR (u.table_schema='purchase'
        AND u.table_name='supplier_master')
  )
  AND NOT EXISTS (
    SELECT 1
    FROM _p0_view_defs d
    WHERE d.schema_name=u.view_schema
      AND d.view_name=u.view_name
  );

  IF n <> 0 THEN
    RAISE EXCEPTION
      'UNKNOWN_VIEW_DEPENDS_ON_RENAMED_MASTER_COUNT=%',
      n;
  END IF;
END
$$;

-- ============================================================
-- 8. NO UNKNOWN NON-PUBLIC ROUTINE OF RENAMED MASTER
-- ============================================================

DO $$
DECLARE
  n integer;
BEGIN
  WITH f AS MATERIALIZED (
    SELECT
      pn.nspname,
      p.proname,
      pg_get_functiondef(p.oid) AS definition
    FROM pg_catalog.pg_proc p
    JOIN pg_catalog.pg_namespace pn
      ON pn.oid=p.pronamespace
    WHERE p.prokind IN ('f','p')
      AND pn.nspname <> 'public'
  )
  SELECT count(*)
  INTO n
  FROM f
  WHERE definition ~*
    '(sales[.]customer|purchase[.]supplier_master)';

  IF n <> 0 THEN
    RAISE EXCEPTION
      'NONPUBLIC_ROUTINE_LEGACY_MASTER_REFERENCE_COUNT=%',
      n;
  END IF;
END
$$;

-- ============================================================
-- 9. UNIQUE CANONICAL FK TARGETS
-- ============================================================

CREATE UNIQUE INDEX IF NOT EXISTS
  ux_customer_core_master_record_id
ON master_data.customer_core(master_record_id);

CREATE UNIQUE INDEX IF NOT EXISTS
  ux_supplier_core_master_record_id
ON master_data.supplier_core(master_record_id);

-- ============================================================
-- 10. DROP VIEW CLOSURE: DEPENDENTS FIRST
-- ============================================================

DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT *
    FROM _p0_view_defs
    ORDER BY depth DESC, schema_name, view_name
  LOOP
    EXECUTE format(
      'DROP VIEW %I.%I',
      r.schema_name,
      r.view_name
    );
  END LOOP;
END
$$;

-- Public writable-view functions for these affected views
-- are deliberately not preserved.

DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT *
    FROM _p0_public_trigger_functions
    ORDER BY function_schema,function_name
  LOOP
    EXECUTE format(
      'DROP FUNCTION %I.%I(%s)',
      r.function_schema,
      r.function_name,
      r.identity_args
    );
  END LOOP;
END
$$;

-- ============================================================
-- 11. DROP OLD FK
-- ============================================================

ALTER TABLE sales.billing_header
  DROP CONSTRAINT billing_header_customer_id_fkey;

ALTER TABLE sales.customer_address
  DROP CONSTRAINT customer_address_customer_id_fkey;

ALTER TABLE sales.customer_contact
  DROP CONSTRAINT customer_contact_customer_id_fkey;

ALTER TABLE sales.customer_payment_term
  DROP CONSTRAINT customer_payment_term_customer_id_fkey;

ALTER TABLE sales.order_header
  DROP CONSTRAINT order_header_customer_id_fkey;

ALTER TABLE sales.sales_quotation
  DROP CONSTRAINT sales_quotation_customer_id_fkey;


ALTER TABLE purchase.purchase_invoice
  DROP CONSTRAINT purchase_invoice_supplier_id_fkey;

ALTER TABLE purchase.purchase_order_header
  DROP CONSTRAINT purchase_order_header_supplier_id_fkey;

ALTER TABLE purchase.purchase_quotation
  DROP CONSTRAINT purchase_quotation_supplier_id_fkey;

ALTER TABLE purchase.supplier_address
  DROP CONSTRAINT supplier_address_supplier_id_fkey;

ALTER TABLE purchase.supplier_contact
  DROP CONSTRAINT supplier_contact_supplier_id_fkey;

ALTER TABLE purchase.supplier_payment_term
  DROP CONSTRAINT supplier_payment_term_supplier_id_fkey;

-- ============================================================
-- 12. OLD MASTER TABLE -> DOMAIN EXTENSION
-- ============================================================

ALTER TABLE sales.customer
  RENAME TO customer_extension;

ALTER TABLE purchase.supplier_master
  RENAME TO supplier_extension;

ALTER TABLE sales.customer_extension
  ALTER COLUMN customer_id DROP IDENTITY IF EXISTS;

ALTER TABLE sales.customer_extension
  ALTER COLUMN customer_id DROP DEFAULT;

ALTER TABLE purchase.supplier_extension
  ALTER COLUMN supplier_id DROP IDENTITY IF EXISTS;

ALTER TABLE purchase.supplier_extension
  ALTER COLUMN supplier_id DROP DEFAULT;

-- Do not delete the old extension columns in this change unit.
-- They are empty and can be normalized separately after trigger/API audit.

ALTER TABLE sales.customer_extension
  ALTER COLUMN customer_id TYPE uuid
  USING NULL::uuid;

ALTER TABLE purchase.supplier_extension
  ALTER COLUMN supplier_id TYPE uuid
  USING NULL::uuid;

-- ============================================================
-- 13. CONVERT CONSUMER REFERENCES
-- ============================================================

ALTER TABLE sales.billing_header
  ALTER COLUMN customer_id TYPE uuid
  USING NULL::uuid;

ALTER TABLE sales.customer_address
  ALTER COLUMN customer_id TYPE uuid
  USING NULL::uuid;

ALTER TABLE sales.customer_contact
  ALTER COLUMN customer_id TYPE uuid
  USING NULL::uuid;

ALTER TABLE sales.customer_payment_term
  ALTER COLUMN customer_id TYPE uuid
  USING NULL::uuid;

ALTER TABLE sales.order_header
  ALTER COLUMN customer_id TYPE uuid
  USING NULL::uuid;

ALTER TABLE sales.sales_quotation
  ALTER COLUMN customer_id TYPE uuid
  USING NULL::uuid;


ALTER TABLE purchase.purchase_invoice
  ALTER COLUMN supplier_id TYPE uuid
  USING NULL::uuid;

ALTER TABLE purchase.purchase_order_header
  ALTER COLUMN supplier_id TYPE uuid
  USING NULL::uuid;

ALTER TABLE purchase.purchase_quotation
  ALTER COLUMN supplier_id TYPE uuid
  USING NULL::uuid;

ALTER TABLE purchase.supplier_address
  ALTER COLUMN supplier_id TYPE uuid
  USING NULL::uuid;

ALTER TABLE purchase.supplier_contact
  ALTER COLUMN supplier_id TYPE uuid
  USING NULL::uuid;

ALTER TABLE purchase.supplier_payment_term
  ALTER COLUMN supplier_id TYPE uuid
  USING NULL::uuid;

-- ============================================================
-- 14. CONNECT EXTENSIONS TO MASTER_DATA
-- ============================================================

ALTER TABLE sales.customer_extension
  ADD CONSTRAINT customer_extension_master_record_fkey
  FOREIGN KEY (customer_id)
  REFERENCES master_data.customer_core(master_record_id);

ALTER TABLE purchase.supplier_extension
  ADD CONSTRAINT supplier_extension_master_record_fkey
  FOREIGN KEY (supplier_id)
  REFERENCES master_data.supplier_core(master_record_id);

-- ============================================================
-- 15. CONNECT CONSUMERS TO MASTER_DATA
-- No ON DELETE CASCADE: canonical retirement is logical.
-- ============================================================

ALTER TABLE sales.billing_header
  ADD CONSTRAINT billing_header_customer_id_fkey
  FOREIGN KEY (customer_id)
  REFERENCES master_data.customer_core(master_record_id);

ALTER TABLE sales.customer_address
  ADD CONSTRAINT customer_address_customer_id_fkey
  FOREIGN KEY (customer_id)
  REFERENCES master_data.customer_core(master_record_id);

ALTER TABLE sales.customer_contact
  ADD CONSTRAINT customer_contact_customer_id_fkey
  FOREIGN KEY (customer_id)
  REFERENCES master_data.customer_core(master_record_id);

ALTER TABLE sales.customer_payment_term
  ADD CONSTRAINT customer_payment_term_customer_id_fkey
  FOREIGN KEY (customer_id)
  REFERENCES master_data.customer_core(master_record_id);

ALTER TABLE sales.order_header
  ADD CONSTRAINT order_header_customer_id_fkey
  FOREIGN KEY (customer_id)
  REFERENCES master_data.customer_core(master_record_id);

ALTER TABLE sales.sales_quotation
  ADD CONSTRAINT sales_quotation_customer_id_fkey
  FOREIGN KEY (customer_id)
  REFERENCES master_data.customer_core(master_record_id);


ALTER TABLE purchase.purchase_invoice
  ADD CONSTRAINT purchase_invoice_supplier_id_fkey
  FOREIGN KEY (supplier_id)
  REFERENCES master_data.supplier_core(master_record_id);

ALTER TABLE purchase.purchase_order_header
  ADD CONSTRAINT purchase_order_header_supplier_id_fkey
  FOREIGN KEY (supplier_id)
  REFERENCES master_data.supplier_core(master_record_id);

ALTER TABLE purchase.purchase_quotation
  ADD CONSTRAINT purchase_quotation_supplier_id_fkey
  FOREIGN KEY (supplier_id)
  REFERENCES master_data.supplier_core(master_record_id);

ALTER TABLE purchase.supplier_address
  ADD CONSTRAINT supplier_address_supplier_id_fkey
  FOREIGN KEY (supplier_id)
  REFERENCES master_data.supplier_core(master_record_id);

ALTER TABLE purchase.supplier_contact
  ADD CONSTRAINT supplier_contact_supplier_id_fkey
  FOREIGN KEY (supplier_id)
  REFERENCES master_data.supplier_core(master_record_id);

ALTER TABLE purchase.supplier_payment_term
  ADD CONSTRAINT supplier_payment_term_supplier_id_fkey
  FOREIGN KEY (supplier_id)
  REFERENCES master_data.supplier_core(master_record_id);

-- ============================================================
-- 16. RECREATE CANONICAL PUBLIC MASTER VIEWS FIRST
-- ============================================================

CREATE VIEW public.customer AS
SELECT
  cc.master_record_id AS customer_id,
  cc.company_id,
  mr.master_code AS customer_code,
  COALESCE(mr.display_name,mr.master_name) AS customer_name,
  ce.billing_address,
  ce.shipping_address,
  ce.payment_term,
  ce.credit_limit,
  (mr.master_status='active') AS is_active,
  mr.created_at
FROM master_data.customer_core cc
JOIN master_data.master_record mr
  ON mr.master_record_id=cc.master_record_id
LEFT JOIN sales.customer_extension ce
  ON ce.customer_id=cc.master_record_id;

CREATE VIEW public.v_sales_customer AS
SELECT
  cc.master_record_id AS customer_id,
  cc.company_id,
  mr.master_code AS customer_code,
  COALESCE(mr.display_name,mr.master_name) AS customer_name,
  ce.billing_address,
  ce.shipping_address,
  ce.payment_term,
  ce.credit_limit,
  (mr.master_status='active') AS is_active,
  mr.created_at
FROM master_data.customer_core cc
JOIN master_data.master_record mr
  ON mr.master_record_id=cc.master_record_id
LEFT JOIN sales.customer_extension ce
  ON ce.customer_id=cc.master_record_id;

CREATE VIEW public.supplier_master AS
SELECT
  sc.master_record_id AS supplier_id,
  sc.company_id,
  mr.master_code AS supplier_code,
  COALESCE(mr.display_name,mr.master_name) AS supplier_name,
  se.tax_handling,
  (mr.master_status='active') AS is_active,
  mr.created_at
FROM master_data.supplier_core sc
JOIN master_data.master_record mr
  ON mr.master_record_id=sc.master_record_id
LEFT JOIN purchase.supplier_extension se
  ON se.supplier_id=sc.master_record_id;

-- ============================================================
-- 17. RECREATE OTHER VIEWS: BASE FIRST, DEPENDENTS LAST
-- ============================================================

DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT *
    FROM _p0_view_defs
    WHERE NOT (
      schema_name='public'
      AND view_name IN (
        'customer',
        'v_sales_customer',
        'supplier_master'
      )
    )
    ORDER BY depth ASC, schema_name, view_name
  LOOP
    EXECUTE format(
      'CREATE VIEW %I.%I AS %s',
      r.schema_name,
      r.view_name,
      r.definition
    );
  END LOOP;
END
$$;

-- ============================================================
-- 18. RESTORE OWNER + RELOPTIONS
-- ============================================================

DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT *
    FROM _p0_view_defs
    ORDER BY depth ASC,schema_name,view_name
  LOOP
    EXECUTE format(
      'ALTER VIEW %I.%I OWNER TO %I',
      r.schema_name,
      r.view_name,
      r.owner_name
    );

    IF r.reloptions IS NOT NULL THEN
      EXECUTE format(
        'ALTER VIEW %I.%I SET (%s)',
        r.schema_name,
        r.view_name,
        array_to_string(r.reloptions,',')
      );
    END IF;
  END LOOP;
END
$$;

-- ============================================================
-- 19. RESTORE GRANTS
-- Public affected views: SELECT only.
-- Non-public views: original grants.
-- ============================================================

DO $$
DECLARE
  r record;
  role_sql text;
BEGIN
  FOR r IN
    SELECT *
    FROM _p0_view_grants
    WHERE schema_name <> 'public'
       OR privilege_type='SELECT'
    ORDER BY schema_name,view_name,grantee,privilege_type
  LOOP
    IF r.grantee='PUBLIC' THEN
      role_sql := 'PUBLIC';
    ELSE
      role_sql := quote_ident(r.grantee);
    END IF;

    EXECUTE
      'GRANT ' || r.privilege_type ||
      ' ON TABLE ' ||
      quote_ident(r.schema_name) || '.' ||
      quote_ident(r.view_name) ||
      ' TO ' || role_sql ||
      CASE
        WHEN r.is_grantable='YES'
        THEN ' WITH GRANT OPTION'
        ELSE ''
      END;
  END LOOP;
END
$$;

-- ============================================================
-- 20. IN-TRANSACTION ACCEPTANCE
-- ============================================================

DO $$
DECLARE
  n integer;
BEGIN
  IF to_regclass('sales.customer') IS NOT NULL THEN
    RAISE EXCEPTION 'ACCEPTANCE: legacy sales.customer remains';
  END IF;

  IF to_regclass('purchase.supplier_master') IS NOT NULL THEN
    RAISE EXCEPTION 'ACCEPTANCE: legacy purchase.supplier_master remains';
  END IF;

  IF to_regclass('sales.customer_extension') IS NULL THEN
    RAISE EXCEPTION 'ACCEPTANCE: customer_extension missing';
  END IF;

  IF to_regclass('purchase.supplier_extension') IS NULL THEN
    RAISE EXCEPTION 'ACCEPTANCE: supplier_extension missing';
  END IF;

  IF to_regclass('public.customer') IS NULL
     OR to_regclass('public.v_sales_customer') IS NULL
     OR to_regclass('public.supplier_master') IS NULL
  THEN
    RAISE EXCEPTION 'ACCEPTANCE: canonical public master view missing';
  END IF;

  IF to_regclass('approval.v_bad_candidate_all') IS NULL THEN
    RAISE EXCEPTION 'ACCEPTANCE: approval.v_bad_candidate_all missing';
  END IF;

  IF to_regclass('public.v_order_status_list') IS NULL THEN
    RAISE EXCEPTION 'ACCEPTANCE: public.v_order_status_list missing';
  END IF;

  IF to_regclass('public.v_sales_order_header_read') IS NULL THEN
    RAISE EXCEPTION 'ACCEPTANCE: public.v_sales_order_header_read missing';
  END IF;

  SELECT count(*)
  INTO n
  FROM pg_catalog.pg_trigger t
  JOIN pg_catalog.pg_class c
    ON c.oid=t.tgrelid
  JOIN pg_catalog.pg_namespace ns
    ON ns.oid=c.relnamespace
  JOIN _p0_view_defs d
    ON d.schema_name=ns.nspname
   AND d.view_name=c.relname
  WHERE NOT t.tgisinternal
    AND ns.nspname='public';

  IF n <> 0 THEN
    RAISE EXCEPTION
      'ACCEPTANCE: affected public write triggers remain=%',
      n;
  END IF;
END
$$;


-- ============================================================
-- END ACCEPTED CHANGESET: CUT1_CUSTOMER_SUPPLIER
-- ============================================================

-- ============================================================
-- BEGIN ACCEPTED CHANGESET: CUT2_ITEM_UOM_WAREHOUSE
-- SOURCE_SHA256: f975acae0dc73d2327a350951d9fcc64c9110767edba7bd0393c5db8a78cab6f
-- ============================================================
\set ON_ERROR_STOP on


SET LOCAL lock_timeout='10s';
SET LOCAL statement_timeout='300s';

-- ============================================================
-- 1. PRECONDITIONS
-- ============================================================

DO $$
BEGIN
  IF to_regclass('sales.item') IS NULL THEN
    RAISE EXCEPTION 'PRECONDITION: sales.item missing';
  END IF;

  IF to_regclass('sales.item_uom') IS NULL THEN
    RAISE EXCEPTION 'PRECONDITION: sales.item_uom missing';
  END IF;

  IF to_regclass('master.item') IS NULL
     OR to_regclass('master.warehouse') IS NULL
     OR to_regclass('master.storage_location') IS NULL
     OR to_regclass('master.shelf') IS NULL
  THEN
    RAISE EXCEPTION 'PRECONDITION: legacy master object missing';
  END IF;

  IF to_regclass('core.uom') IS NULL
     OR to_regclass('core.uom_conversion') IS NULL
  THEN
    RAISE EXCEPTION 'PRECONDITION: legacy core UOM missing';
  END IF;

  IF to_regclass('master_data.item_core') IS NULL
     OR to_regclass('master_data.product_core') IS NULL
     OR to_regclass('master_data.unit_of_measure') IS NULL
     OR to_regclass('master_data.location_core') IS NULL
     OR to_regclass('master_data.master_record') IS NULL
  THEN
    RAISE EXCEPTION 'PRECONDITION: canonical master_data object missing';
  END IF;

  IF to_regclass('master_data.unit_of_measure_conversion') IS NOT NULL THEN
    RAISE EXCEPTION 'PRECONDITION: unit_of_measure_conversion already exists';
  END IF;

  IF to_regclass('master_data.warehouse_reference') IS NOT NULL THEN
    RAISE EXCEPTION 'PRECONDITION: warehouse_reference already exists';
  END IF;
END
$$;

-- ============================================================
-- 2. ITEM CONSUMER SET
--
-- staging.* intentionally excluded:
-- staging is validation/input state and may carry unresolved values.
-- ============================================================

CREATE TEMP TABLE _p0_item_consumers (
  schema_name text NOT NULL,
  table_name  text NOT NULL,
  PRIMARY KEY(schema_name,table_name)
);

INSERT INTO _p0_item_consumers VALUES
('governance','contract_item_price'),
('inventory','event'),
('inventory','reflected_event'),
('manufacturing','manufacturing_execution_detail'),
('manufacturing','mps_plan'),
('manufacturing','mrp_requirement'),
('manufacturing','routing_header'),
('manufacturing','work_order'),
('planning','reservation_candidate'),
('purchase','purchase_invoice_detail'),
('purchase','purchase_order_detail'),
('purchase','purchase_quotation_detail'),
('purchase','purchase_receipt_detail'),
('purchase','purchase_requisition_detail'),
('purchase','supplier_item_price'),
('sales','billing_detail'),
('sales','item_price_master'),
('sales','item_uom'),
('sales','order_detail'),
('sales','price_history'),
('sales','return_detail'),
('sales','sale_event'),
('sales','sales_quotation_detail'),
('sales','shipping_detail'),
('shipping','confirmed_event'),
('shipping','shipment_line');

DO $$
DECLARE
  r record;
  n integer;
BEGIN
  SELECT count(*) INTO n FROM _p0_item_consumers;

  IF n <> 26 THEN
    RAISE EXCEPTION 'EXPECTED_26_ITEM_CONSUMERS_ACTUAL=%', n;
  END IF;

  FOR r IN
    SELECT *
    FROM _p0_item_consumers
  LOOP
    IF to_regclass(format('%I.%I',r.schema_name,r.table_name)) IS NULL THEN
      RAISE EXCEPTION
        'ITEM_CONSUMER_MISSING %.%',
        r.schema_name,r.table_name;
    END IF;

    IF NOT EXISTS (
      SELECT 1
      FROM information_schema.columns c
      WHERE c.table_schema=r.schema_name
        AND c.table_name=r.table_name
        AND c.column_name='item_id'
        AND c.udt_name='uuid'
    ) THEN
      RAISE EXCEPTION
        'ITEM_ID_NOT_UUID %.%',
        r.schema_name,r.table_name;
    END IF;
  END LOOP;
END
$$;

-- ============================================================
-- 3. LOCK ALL PERSISTENTLY AFFECTED TABLES
-- ============================================================

LOCK TABLE
  sales.item,
  sales.item_uom,
  core.uom,
  core.uom_conversion,
  master.item,
  master.shelf,
  master.storage_location,
  master.warehouse,
  master_data.master_record,
  master_data.item_core,
  master_data.product_core,
  master_data.unit_of_measure,
  master_data.location_core
IN ACCESS EXCLUSIVE MODE;

DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT *
    FROM _p0_item_consumers
    ORDER BY schema_name,table_name
  LOOP
    EXECUTE format(
      'LOCK TABLE %I.%I IN ACCESS EXCLUSIVE MODE',
      r.schema_name,r.table_name
    );
  END LOOP;
END
$$;

-- ============================================================
-- 4. LEGACY ZERO-DATA ASSERTION
-- ============================================================

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM sales.item LIMIT 1) THEN
    RAISE EXCEPTION 'LEGACY_NOT_EMPTY: sales.item';
  END IF;

  IF EXISTS (SELECT 1 FROM sales.item_uom LIMIT 1) THEN
    RAISE EXCEPTION 'LEGACY_NOT_EMPTY: sales.item_uom';
  END IF;

  IF EXISTS (SELECT 1 FROM core.uom LIMIT 1) THEN
    RAISE EXCEPTION 'LEGACY_NOT_EMPTY: core.uom';
  END IF;

  IF EXISTS (SELECT 1 FROM core.uom_conversion LIMIT 1) THEN
    RAISE EXCEPTION 'LEGACY_NOT_EMPTY: core.uom_conversion';
  END IF;

  IF EXISTS (SELECT 1 FROM master.item LIMIT 1) THEN
    RAISE EXCEPTION 'LEGACY_NOT_EMPTY: master.item';
  END IF;

  IF EXISTS (SELECT 1 FROM master.shelf LIMIT 1) THEN
    RAISE EXCEPTION 'LEGACY_NOT_EMPTY: master.shelf';
  END IF;

  IF EXISTS (SELECT 1 FROM master.storage_location LIMIT 1) THEN
    RAISE EXCEPTION 'LEGACY_NOT_EMPTY: master.storage_location';
  END IF;

  IF EXISTS (SELECT 1 FROM master.warehouse LIMIT 1) THEN
    RAISE EXCEPTION 'LEGACY_NOT_EMPTY: master.warehouse';
  END IF;
END
$$;

-- ============================================================
-- 5. EXISTING ITEM VALUES MUST ALREADY BE CANONICAL
-- ============================================================

DO $$
DECLARE
  r record;
  bad boolean;
BEGIN
  FOR r IN
    SELECT *
    FROM _p0_item_consumers
    ORDER BY schema_name,table_name
  LOOP
    EXECUTE format(
      'SELECT EXISTS (
         SELECT 1
         FROM %I.%I s
         LEFT JOIN master_data.item_core i
           ON i.master_record_id=s.item_id
         WHERE s.item_id IS NOT NULL
           AND i.master_record_id IS NULL
         LIMIT 1
       )',
      r.schema_name,r.table_name
    )
    INTO bad;

    IF bad THEN
      RAISE EXCEPTION
        'NONCANONICAL_ITEM_ID_FOUND %.%',
        r.schema_name,r.table_name;
    END IF;
  END LOOP;
END
$$;

-- ============================================================
-- 6. VIEW CLOSURE FOR sales.item + sales.item_uom
-- ============================================================

CREATE TEMP TABLE _p0_direct_views AS
SELECT DISTINCT child.oid AS view_oid
FROM (
  SELECT 'sales.item'::regclass::oid AS base_oid
  UNION ALL
  SELECT 'sales.item_uom'::regclass::oid
) b
JOIN pg_catalog.pg_depend d
  ON d.refobjid=b.base_oid
JOIN pg_catalog.pg_rewrite rw
  ON rw.oid=d.objid
JOIN pg_catalog.pg_class child
  ON child.oid=rw.ev_class
WHERE child.relkind IN ('v','m')
  AND child.oid <> b.base_oid;

CREATE TEMP TABLE _p0_affected_views AS
WITH RECURSIVE closure(view_oid,depth,path) AS (
  SELECT
    view_oid,
    1,
    ARRAY[view_oid]
  FROM _p0_direct_views

  UNION ALL

  SELECT DISTINCT
    child.oid,
    c.depth+1,
    c.path || child.oid
  FROM closure c
  JOIN pg_catalog.pg_depend d
    ON d.refobjid=c.view_oid
  JOIN pg_catalog.pg_rewrite rw
    ON rw.oid=d.objid
  JOIN pg_catalog.pg_class child
    ON child.oid=rw.ev_class
  WHERE child.relkind IN ('v','m')
    AND child.oid <> c.view_oid
    AND NOT child.oid=ANY(c.path)
    AND c.depth < 20
)
SELECT
  view_oid,
  max(depth) AS depth
FROM closure
GROUP BY view_oid;

DO $$
DECLARE
  n integer;
BEGIN
  SELECT count(*)
  INTO n
  FROM _p0_affected_views a
  JOIN pg_catalog.pg_class c
    ON c.oid=a.view_oid
  WHERE c.relkind='m';

  IF n <> 0 THEN
    RAISE EXCEPTION
      'MATERIALIZED_VIEW_DEPENDENCY_REQUIRES_REVIEW=%',
      n;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM _p0_affected_views a
    WHERE a.view_oid='public.v_sales_item'::regclass
  ) THEN
    RAISE EXCEPTION 'EXPECTED public.v_sales_item dependency missing';
  END IF;
END
$$;

CREATE TEMP TABLE _p0_view_defs AS
SELECT
  a.view_oid,
  a.depth,
  n.nspname AS schema_name,
  c.relname AS view_name,
  pg_get_viewdef(c.oid,true) AS definition,
  pg_get_userbyid(c.relowner) AS owner_name,
  c.reloptions
FROM _p0_affected_views a
JOIN pg_catalog.pg_class c
  ON c.oid=a.view_oid
JOIN pg_catalog.pg_namespace n
  ON n.oid=c.relnamespace;

CREATE TEMP TABLE _p0_view_grants AS
SELECT
  g.table_schema AS schema_name,
  g.table_name AS view_name,
  g.grantee,
  g.privilege_type,
  g.is_grantable
FROM information_schema.role_table_grants g
JOIN _p0_view_defs d
  ON d.schema_name=g.table_schema
 AND d.view_name=g.table_name;

-- Non-public view triggers require separate handling; reject rather than lose.

DO $$
DECLARE
  n integer;
BEGIN
  SELECT count(*)
  INTO n
  FROM _p0_affected_views a
  JOIN pg_catalog.pg_class c
    ON c.oid=a.view_oid
  JOIN pg_catalog.pg_namespace ns
    ON ns.oid=c.relnamespace
  JOIN pg_catalog.pg_trigger t
    ON t.tgrelid=c.oid
   AND NOT t.tgisinternal
  WHERE ns.nspname <> 'public';

  IF n <> 0 THEN
    RAISE EXCEPTION
      'NONPUBLIC_VIEW_TRIGGER_DEPENDENCY=%',
      n;
  END IF;
END
$$;

-- ============================================================
-- 7. CANONICAL REFERENCE UNIQUENESS
-- ============================================================

CREATE UNIQUE INDEX IF NOT EXISTS ux_item_core_master_record_id
  ON master_data.item_core(master_record_id);

CREATE UNIQUE INDEX IF NOT EXISTS ux_product_core_master_record_id
  ON master_data.product_core(master_record_id);

CREATE UNIQUE INDEX IF NOT EXISTS ux_location_core_master_record_id
  ON master_data.location_core(master_record_id);

CREATE UNIQUE INDEX IF NOT EXISTS ux_unit_of_measure_master_record_id
  ON master_data.unit_of_measure(master_record_id);

-- ============================================================
-- 8. STRENGTHEN EXISTING DOMAIN REFERENCES
-- ============================================================

ALTER TABLE master_data.item_core
  DROP CONSTRAINT item_core_base_uom_record_id_fkey;

ALTER TABLE master_data.item_core
  ADD CONSTRAINT item_core_base_uom_record_id_fkey
  FOREIGN KEY (base_uom_record_id)
  REFERENCES master_data.unit_of_measure(master_record_id);

ALTER TABLE master_data.product_core
  DROP CONSTRAINT product_core_default_item_record_id_fkey;

ALTER TABLE master_data.product_core
  ADD CONSTRAINT product_core_default_item_record_id_fkey
  FOREIGN KEY (default_item_record_id)
  REFERENCES master_data.item_core(master_record_id);

ALTER TABLE master_data.location_core
  DROP CONSTRAINT location_core_parent_location_record_id_fkey;

ALTER TABLE master_data.location_core
  ADD CONSTRAINT location_core_parent_location_record_id_fkey
  FOREIGN KEY (parent_location_record_id)
  REFERENCES master_data.location_core(master_record_id);

-- ============================================================
-- 9. CREATE CANONICAL UOM CONVERSION
-- ============================================================

CREATE TABLE master_data.unit_of_measure_conversion (
  unit_of_measure_conversion_id uuid
    PRIMARY KEY DEFAULT gen_random_uuid(),

  master_record_id uuid NOT NULL UNIQUE,

  company_id uuid,

  from_uom_record_id uuid NOT NULL,
  to_uom_record_id uuid NOT NULL,

  conversion_rate numeric(38,12) NOT NULL,

  attributes jsonb NOT NULL DEFAULT '{}'::jsonb,

  lineage_reference text NOT NULL,

  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT unit_of_measure_conversion_master_record_fkey
    FOREIGN KEY (master_record_id)
    REFERENCES master_data.master_record(master_record_id),

  CONSTRAINT unit_of_measure_conversion_from_uom_fkey
    FOREIGN KEY (from_uom_record_id)
    REFERENCES master_data.unit_of_measure(master_record_id),

  CONSTRAINT unit_of_measure_conversion_to_uom_fkey
    FOREIGN KEY (to_uom_record_id)
    REFERENCES master_data.unit_of_measure(master_record_id),

  CONSTRAINT unit_of_measure_conversion_rate_ck
    CHECK (conversion_rate > 0),

  CONSTRAINT unit_of_measure_conversion_distinct_uom_ck
    CHECK (from_uom_record_id <> to_uom_record_id)
);

CREATE INDEX idx_unit_of_measure_conversion_from
  ON master_data.unit_of_measure_conversion(from_uom_record_id);

CREATE INDEX idx_unit_of_measure_conversion_to
  ON master_data.unit_of_measure_conversion(to_uom_record_id);

ALTER TABLE master_data.unit_of_measure_conversion
  ENABLE ROW LEVEL SECURITY;

-- ============================================================
-- 10. CREATE CANONICAL WAREHOUSE REFERENCE
-- ============================================================

CREATE TABLE master_data.warehouse_reference (
  warehouse_reference_id uuid
    PRIMARY KEY DEFAULT gen_random_uuid(),

  master_record_id uuid NOT NULL UNIQUE,

  company_id uuid NOT NULL,

  site_record_id uuid,
  location_record_id uuid,

  warehouse_type text,

  attributes jsonb NOT NULL DEFAULT '{}'::jsonb,

  lineage_reference text NOT NULL,

  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT warehouse_reference_master_record_fkey
    FOREIGN KEY (master_record_id)
    REFERENCES master_data.master_record(master_record_id),

  CONSTRAINT warehouse_reference_site_record_fkey
    FOREIGN KEY (site_record_id)
    REFERENCES master_data.master_record(master_record_id),

  CONSTRAINT warehouse_reference_location_record_fkey
    FOREIGN KEY (location_record_id)
    REFERENCES master_data.location_core(master_record_id)
);

CREATE INDEX idx_warehouse_reference_site
  ON master_data.warehouse_reference(site_record_id);

CREATE INDEX idx_warehouse_reference_location
  ON master_data.warehouse_reference(location_record_id);

ALTER TABLE master_data.warehouse_reference
  ENABLE ROW LEVEL SECURITY;

-- ============================================================
-- 11. DROP AFFECTED VIEW CLOSURE: DEPENDENTS FIRST
-- ============================================================

DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT *
    FROM _p0_view_defs
    ORDER BY depth DESC,schema_name,view_name
  LOOP
    EXECUTE format(
      'DROP VIEW %I.%I',
      r.schema_name,r.view_name
    );
  END LOOP;
END
$$;

-- ============================================================
-- 12. PUBLIC ITEM FAMILY -> READ ONLY
-- Drop IUD triggers first, then their public functions.
-- ============================================================

DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT
      ns.nspname AS relation_schema,
      c.relname AS relation_name,
      t.tgname
    FROM pg_catalog.pg_trigger t
    JOIN pg_catalog.pg_class c
      ON c.oid=t.tgrelid
    JOIN pg_catalog.pg_namespace ns
      ON ns.oid=c.relnamespace
    JOIN pg_catalog.pg_proc p
      ON p.oid=t.tgfoid
    JOIN pg_catalog.pg_namespace pn
      ON pn.oid=p.pronamespace
    WHERE NOT t.tgisinternal
      AND pn.nspname='public'
      AND p.proname IN (
        'trg_v_sales_item_iud',
        'trg_v_sales_item_uom_iud',
        'trg_v_sales_item_category_iud'
      )
  LOOP
    EXECUTE format(
      'DROP TRIGGER %I ON %I.%I',
      r.tgname,
      r.relation_schema,
      r.relation_name
    );
  END LOOP;
END
$$;

DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT
      n.nspname,
      p.proname,
      pg_get_function_identity_arguments(p.oid) AS args
    FROM pg_catalog.pg_proc p
    JOIN pg_catalog.pg_namespace n
      ON n.oid=p.pronamespace
    WHERE n.nspname='public'
      AND p.prokind='f'
      AND p.proname IN (
        'trg_v_sales_item_iud',
        'trg_v_sales_item_uom_iud',
        'trg_v_sales_item_category_iud'
      )
  LOOP
    EXECUTE format(
      'DROP FUNCTION %I.%I(%s)',
      r.nspname,r.proname,r.args
    );
  END LOOP;
END
$$;

-- ============================================================
-- 13. sales.item_uom -> canonical Item + UOM references
-- ============================================================

ALTER TABLE sales.item_uom
  ALTER COLUMN uom TYPE uuid
  USING NULL::uuid;

ALTER TABLE sales.item_uom
  ADD CONSTRAINT item_uom_uom_master_record_fkey
  FOREIGN KEY (uom)
  REFERENCES master_data.unit_of_measure(master_record_id);

COMMENT ON COLUMN sales.item_uom.uom IS
'Canonical UOM identity: master_data.unit_of_measure.master_record_id';

-- ============================================================
-- 14. ALL NON-STAGING ITEM CONSUMERS -> item_core
-- ============================================================

DO $$
DECLARE
  r record;
  existing integer;
BEGIN
  FOR r IN
    SELECT *
    FROM _p0_item_consumers
    ORDER BY schema_name,table_name
  LOOP
    SELECT count(*)
    INTO existing
    FROM pg_catalog.pg_constraint con
    WHERE con.conrelid=
      to_regclass(format('%I.%I',r.schema_name,r.table_name))
      AND con.conname='p0_item_master_record_fkey';

    IF existing <> 0 THEN
      RAISE EXCEPTION
        'CONSTRAINT_ALREADY_EXISTS %.%',
        r.schema_name,r.table_name;
    END IF;

    EXECUTE format(
      'ALTER TABLE %I.%I
         ADD CONSTRAINT p0_item_master_record_fkey
         FOREIGN KEY (item_id)
         REFERENCES master_data.item_core(master_record_id)',
      r.schema_name,r.table_name
    );
  END LOOP;
END
$$;

-- ============================================================
-- 15. RETIRE LEGACY ITEM / UOM / WAREHOUSE MASTER STRUCTURES
-- ============================================================

DROP TABLE sales.item;

DROP TABLE core.uom_conversion;
DROP TABLE core.uom;

DROP TABLE master.shelf;
DROP TABLE master.storage_location;
DROP TABLE master.warehouse;
DROP TABLE master.item;

-- No CASCADE. If anything undiscovered remains, transaction must fail.
DROP SCHEMA master;

-- ============================================================
-- 16. REBUILD public.v_sales_item FROM CANONICAL MASTER
-- ============================================================

CREATE VIEW public.v_sales_item AS
SELECT
  ic.master_record_id AS item_id,
  mr.master_code AS item_code,
  COALESCE(mr.display_name,mr.master_name) AS item_name
FROM master_data.item_core ic
JOIN master_data.master_record mr
  ON mr.master_record_id=ic.master_record_id;

-- ============================================================
-- 17. RESTORE OTHER AFFECTED VIEWS
-- ============================================================

DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT *
    FROM _p0_view_defs
    WHERE NOT (
      schema_name='public'
      AND view_name='v_sales_item'
    )
    ORDER BY depth ASC,schema_name,view_name
  LOOP
    EXECUTE format(
      'CREATE VIEW %I.%I AS %s',
      r.schema_name,r.view_name,r.definition
    );
  END LOOP;
END
$$;

-- ============================================================
-- 18. RESTORE VIEW OWNER / OPTIONS
-- ============================================================

DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT *
    FROM _p0_view_defs
    ORDER BY depth ASC,schema_name,view_name
  LOOP
    EXECUTE format(
      'ALTER VIEW %I.%I OWNER TO %I',
      r.schema_name,r.view_name,r.owner_name
    );

    IF r.reloptions IS NOT NULL THEN
      EXECUTE format(
        'ALTER VIEW %I.%I SET (%s)',
        r.schema_name,
        r.view_name,
        array_to_string(r.reloptions,',')
      );
    END IF;
  END LOOP;
END
$$;

-- ============================================================
-- 19. RESTORE GRANTS
-- Public views remain read-only: SELECT only.
-- ============================================================

DO $$
DECLARE
  r record;
  role_sql text;
BEGIN
  FOR r IN
    SELECT *
    FROM _p0_view_grants
    WHERE schema_name <> 'public'
       OR privilege_type='SELECT'
    ORDER BY schema_name,view_name,grantee,privilege_type
  LOOP
    IF r.grantee='PUBLIC' THEN
      role_sql := 'PUBLIC';
    ELSE
      role_sql := quote_ident(r.grantee);
    END IF;

    EXECUTE
      'GRANT ' || r.privilege_type ||
      ' ON TABLE ' ||
      quote_ident(r.schema_name) || '.' ||
      quote_ident(r.view_name) ||
      ' TO ' || role_sql ||
      CASE
        WHEN r.is_grantable='YES'
        THEN ' WITH GRANT OPTION'
        ELSE ''
      END;
  END LOOP;
END
$$;

-- ============================================================
-- 20. IN-TRANSACTION ACCEPTANCE
-- ============================================================

DO $$
DECLARE
  n integer;
BEGIN
  IF to_regclass('sales.item') IS NOT NULL THEN
    RAISE EXCEPTION 'ACCEPTANCE: sales.item remains';
  END IF;

  IF to_regclass('core.uom') IS NOT NULL
     OR to_regclass('core.uom_conversion') IS NOT NULL
  THEN
    RAISE EXCEPTION 'ACCEPTANCE: legacy core UOM remains';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM pg_catalog.pg_namespace
    WHERE nspname='master'
  ) THEN
    RAISE EXCEPTION 'ACCEPTANCE: master schema remains';
  END IF;

  IF to_regclass('master_data.unit_of_measure_conversion') IS NULL THEN
    RAISE EXCEPTION 'ACCEPTANCE: UOM conversion missing';
  END IF;

  IF to_regclass('master_data.warehouse_reference') IS NULL THEN
    RAISE EXCEPTION 'ACCEPTANCE: warehouse reference missing';
  END IF;

  IF to_regclass('public.v_sales_item') IS NULL THEN
    RAISE EXCEPTION 'ACCEPTANCE: public.v_sales_item missing';
  END IF;

  SELECT count(*)
  INTO n
  FROM pg_catalog.pg_constraint con
  WHERE con.contype='f'
    AND con.confrelid='master_data.item_core'::regclass
    AND con.conname='p0_item_master_record_fkey';

  IF n <> 26 THEN
    RAISE EXCEPTION
      'ACCEPTANCE: ITEM_CONSUMER_FK_COUNT=%',
      n;
  END IF;

  SELECT count(*)
  INTO n
  FROM pg_catalog.pg_trigger t
  JOIN pg_catalog.pg_proc p
    ON p.oid=t.tgfoid
  JOIN pg_catalog.pg_namespace pn
    ON pn.oid=p.pronamespace
  WHERE NOT t.tgisinternal
    AND pn.nspname='public'
    AND p.proname IN (
      'trg_v_sales_item_iud',
      'trg_v_sales_item_uom_iud',
      'trg_v_sales_item_category_iud'
    );

  IF n <> 0 THEN
    RAISE EXCEPTION
      'ACCEPTANCE: ITEM_PUBLIC_WRITE_TRIGGER_COUNT=%',
      n;
  END IF;
END
$$;


-- ============================================================
-- END ACCEPTED CHANGESET: CUT2_ITEM_UOM_WAREHOUSE
-- ============================================================

-- ============================================================
-- BEGIN ACCEPTED CHANGESET: CUT3_PUBLIC_VIEW_ONLY_REASON_MASTER
-- SOURCE_SHA256: 4d4f73bb60f3179b6f1a8d97121cdc7efec708d7654ee8584c15fbb6b1b7991a
-- ============================================================
\set ON_ERROR_STOP on


SET LOCAL lock_timeout='10s';
SET LOCAL statement_timeout='300s';

-- ============================================================
-- 1. PRECONDITIONS
-- ============================================================

DO $$
DECLARE
  public_views integer;
  public_routines integer;
  public_triggers integer;
  trigger_functions integer;
  normal_functions integer;
  non_view_relations integer;
BEGIN
  IF to_regnamespace('integration') IS NULL THEN
    RAISE EXCEPTION 'PRECONDITION: integration schema missing';
  END IF;

  IF to_regnamespace('inventory') IS NULL THEN
    RAISE EXCEPTION 'PRECONDITION: inventory schema missing';
  END IF;

  IF to_regnamespace('sales') IS NULL THEN
    RAISE EXCEPTION 'PRECONDITION: sales schema missing';
  END IF;

  IF to_regclass('core.company') IS NULL THEN
    RAISE EXCEPTION 'PRECONDITION: core.company missing';
  END IF;

  IF to_regclass('core.reason_code_master') IS NULL THEN
    RAISE EXCEPTION 'PRECONDITION: core.reason_code_master missing';
  END IF;

  IF to_regclass('inventory.stock_movement_reason') IS NOT NULL THEN
    RAISE EXCEPTION
      'PRECONDITION: inventory.stock_movement_reason already exists';
  END IF;

  IF to_regclass('inventory.inventory_adjustment_reason') IS NOT NULL THEN
    RAISE EXCEPTION
      'PRECONDITION: inventory.inventory_adjustment_reason already exists';
  END IF;

  IF to_regclass('sales.return_reason') IS NOT NULL THEN
    RAISE EXCEPTION
      'PRECONDITION: sales.return_reason already exists';
  END IF;

  SELECT count(*)
  INTO public_views
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n
    ON n.oid=c.relnamespace
  WHERE n.nspname='public'
    AND c.relkind='v';

  SELECT count(*)
  INTO non_view_relations
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n
    ON n.oid=c.relnamespace
  WHERE n.nspname='public'
    AND c.relkind IN ('r','p','m','S','f');

  SELECT count(*)
  INTO public_routines
  FROM pg_catalog.pg_proc p
  JOIN pg_catalog.pg_namespace n
    ON n.oid=p.pronamespace
  WHERE n.nspname='public';

  SELECT count(*)
  INTO public_triggers
  FROM pg_catalog.pg_trigger t
  JOIN pg_catalog.pg_class c
    ON c.oid=t.tgrelid
  JOIN pg_catalog.pg_namespace n
    ON n.oid=c.relnamespace
  WHERE n.nspname='public'
    AND NOT t.tgisinternal;

  SELECT count(*)
  INTO trigger_functions
  FROM pg_catalog.pg_proc p
  JOIN pg_catalog.pg_namespace n
    ON n.oid=p.pronamespace
  WHERE n.nspname='public'
    AND p.prokind='f'
    AND p.prorettype='pg_catalog.trigger'::regtype;

  SELECT count(*)
  INTO normal_functions
  FROM pg_catalog.pg_proc p
  JOIN pg_catalog.pg_namespace n
    ON n.oid=p.pronamespace
  WHERE n.nspname='public'
    AND p.prokind='f'
    AND p.prorettype <> 'pg_catalog.trigger'::regtype;

  IF public_views <> 131 THEN
    RAISE EXCEPTION
      'EXPECTED_PUBLIC_VIEW_COUNT_131_ACTUAL=%',
      public_views;
  END IF;

  IF non_view_relations <> 0 THEN
    RAISE EXCEPTION
      'PUBLIC_NON_VIEW_RELATION_COUNT=%',
      non_view_relations;
  END IF;

  IF public_routines <> 79 THEN
    RAISE EXCEPTION
      'EXPECTED_PUBLIC_ROUTINE_COUNT_79_ACTUAL=%',
      public_routines;
  END IF;

  IF public_triggers <> 27 THEN
    RAISE EXCEPTION
      'EXPECTED_PUBLIC_TRIGGER_COUNT_27_ACTUAL=%',
      public_triggers;
  END IF;

  IF normal_functions <> 29 THEN
    RAISE EXCEPTION
      'EXPECTED_PUBLIC_NONTRIGGER_FUNCTION_COUNT_29_ACTUAL=%',
      normal_functions;
  END IF;

  IF trigger_functions <> 50 THEN
    RAISE EXCEPTION
      'EXPECTED_PUBLIC_TRIGGER_FUNCTION_COUNT_50_ACTUAL=%',
      trigger_functions;
  END IF;
END
$$;

-- ============================================================
-- 2. SNAPSHOT 29 PUBLIC INTERFACE FUNCTIONS
-- ALTER FUNCTION SET SCHEMA preserves OID / ACL / dependencies.
-- ============================================================

CREATE TEMP TABLE _p0_public_interface_functions AS
SELECT
  p.oid AS function_oid,
  p.proname,
  pg_get_function_identity_arguments(p.oid) AS identity_args,
  p.proargtypes
FROM pg_catalog.pg_proc p
JOIN pg_catalog.pg_namespace n
  ON n.oid=p.pronamespace
WHERE n.nspname='public'
  AND p.prokind='f'
  AND p.prorettype <> 'pg_catalog.trigger'::regtype;

DO $$
DECLARE
  n integer;
BEGIN
  SELECT count(*) INTO n
  FROM _p0_public_interface_functions;

  IF n <> 29 THEN
    RAISE EXCEPTION
      'INTERFACE_FUNCTION_SNAPSHOT_COUNT=%',
      n;
  END IF;
END
$$;

-- Destination signature collisions prohibited.

DO $$
DECLARE
  n integer;
BEGIN
  SELECT count(*)
  INTO n
  FROM _p0_public_interface_functions s
  JOIN pg_catalog.pg_proc d
    ON d.proname=s.proname
   AND d.proargtypes=s.proargtypes
  JOIN pg_catalog.pg_namespace dn
    ON dn.oid=d.pronamespace
  WHERE dn.nspname='integration';

  IF n <> 0 THEN
    RAISE EXCEPTION
      'INTEGRATION_FUNCTION_SIGNATURE_COLLISION_COUNT=%',
      n;
  END IF;
END
$$;

-- ============================================================
-- 3. SNAPSHOT PUBLIC TRIGGER FUNCTIONS
-- ============================================================

CREATE TEMP TABLE _p0_public_trigger_functions AS
SELECT
  p.oid AS function_oid,
  p.proname,
  pg_get_function_identity_arguments(p.oid) AS identity_args
FROM pg_catalog.pg_proc p
JOIN pg_catalog.pg_namespace n
  ON n.oid=p.pronamespace
WHERE n.nspname='public'
  AND p.prokind='f'
  AND p.prorettype='pg_catalog.trigger'::regtype;

DO $$
DECLARE
  n integer;
BEGIN
  SELECT count(*) INTO n
  FROM _p0_public_trigger_functions;

  IF n <> 50 THEN
    RAISE EXCEPTION
      'TRIGGER_FUNCTION_SNAPSHOT_COUNT=%',
      n;
  END IF;
END
$$;

-- No public trigger function may be attached outside public.

DO $$
DECLARE
  n integer;
BEGIN
  SELECT count(*)
  INTO n
  FROM pg_catalog.pg_trigger t
  JOIN pg_catalog.pg_class c
    ON c.oid=t.tgrelid
  JOIN pg_catalog.pg_namespace rn
    ON rn.oid=c.relnamespace
  JOIN _p0_public_trigger_functions f
    ON f.function_oid=t.tgfoid
  WHERE NOT t.tgisinternal
    AND rn.nspname <> 'public';

  IF n <> 0 THEN
    RAISE EXCEPTION
      'PUBLIC_TRIGGER_FUNCTION_USED_OUTSIDE_PUBLIC_COUNT=%',
      n;
  END IF;
END
$$;

-- ============================================================
-- 4. DROP ALL PUBLIC VIEW IUD TRIGGERS
-- ============================================================

DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT
      c.relname AS relation_name,
      t.tgname AS trigger_name
    FROM pg_catalog.pg_trigger t
    JOIN pg_catalog.pg_class c
      ON c.oid=t.tgrelid
    JOIN pg_catalog.pg_namespace n
      ON n.oid=c.relnamespace
    WHERE n.nspname='public'
      AND NOT t.tgisinternal
    ORDER BY c.relname,t.tgname
  LOOP
    EXECUTE format(
      'DROP TRIGGER %I ON public.%I',
      r.trigger_name,
      r.relation_name
    );
  END LOOP;
END
$$;

-- ============================================================
-- 5. REMOVE PUBLIC TRIGGER FUNCTIONS
-- No CASCADE.
-- ============================================================

DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT *
    FROM _p0_public_trigger_functions
    ORDER BY proname,identity_args
  LOOP
    EXECUTE format(
      'DROP FUNCTION public.%I(%s)',
      r.proname,
      r.identity_args
    );
  END LOOP;
END
$$;

-- ============================================================
-- 6. RELOCATE PUBLIC RPC/API FUNCTIONS TO integration
-- ============================================================

DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT *
    FROM _p0_public_interface_functions
    ORDER BY proname,identity_args
  LOOP
    EXECUTE format(
      'ALTER FUNCTION public.%I(%s) SET SCHEMA integration',
      r.proname,
      r.identity_args
    );
  END LOOP;
END
$$;

-- ============================================================
-- 7. PUBLIC VIEWS -> SELECT ONLY
-- ============================================================

DO $$
DECLARE
  r record;
  role_sql text;
BEGIN
  FOR r IN
    SELECT DISTINCT
      g.table_name,
      g.grantee,
      g.privilege_type
    FROM information_schema.role_table_grants g
    JOIN pg_catalog.pg_views v
      ON v.schemaname=g.table_schema
     AND v.viewname=g.table_name
    WHERE g.table_schema='public'
      AND g.privilege_type IN (
        'INSERT',
        'UPDATE',
        'DELETE',
        'TRUNCATE',
        'REFERENCES',
        'TRIGGER'
      )
    ORDER BY g.table_name,g.grantee,g.privilege_type
  LOOP
    IF r.grantee='PUBLIC' THEN
      role_sql := 'PUBLIC';
    ELSE
      role_sql := quote_ident(r.grantee);
    END IF;

    EXECUTE
      'REVOKE ' || r.privilege_type ||
      ' ON TABLE public.' || quote_ident(r.table_name) ||
      ' FROM ' || role_sql;
  END LOOP;
END
$$;

-- ============================================================
-- 8. P0 #9 - STOCK MOVEMENT REASON
-- owner_module: 12.inventory
-- ============================================================

CREATE TABLE inventory.stock_movement_reason (
  stock_movement_reason_id uuid
    PRIMARY KEY DEFAULT gen_random_uuid(),

  company_id uuid NOT NULL,

  reason_code text NOT NULL,
  reason_name text NOT NULL,
  description text,

  is_active boolean NOT NULL DEFAULT true,

  effective_from date NOT NULL DEFAULT current_date,
  effective_to date,

  created_at timestamptz NOT NULL DEFAULT now(),
  created_by text NOT NULL DEFAULT 'system',
  updated_at timestamptz NOT NULL DEFAULT now(),
  updated_by text,

  CONSTRAINT stock_movement_reason_company_fkey
    FOREIGN KEY (company_id)
    REFERENCES core.company(company_id),

  CONSTRAINT stock_movement_reason_code_not_blank_ck
    CHECK (btrim(reason_code) <> ''),

  CONSTRAINT stock_movement_reason_name_not_blank_ck
    CHECK (btrim(reason_name) <> ''),

  CONSTRAINT stock_movement_reason_effective_date_ck
    CHECK (
      effective_to IS NULL
      OR effective_to >= effective_from
    ),

  CONSTRAINT stock_movement_reason_company_code_key
    UNIQUE (company_id,reason_code)
);

CREATE INDEX idx_stock_movement_reason_active
  ON inventory.stock_movement_reason(
    company_id,
    is_active,
    effective_from
  );

ALTER TABLE inventory.stock_movement_reason
  ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE inventory.stock_movement_reason IS
'P0 domain-specific stock movement reason code set. owner_module=12.inventory. Not core.reason_code_master.';

-- ============================================================
-- 9. P0 #10 - INVENTORY ADJUSTMENT REASON
-- owner_module: 12.inventory
-- ============================================================

CREATE TABLE inventory.inventory_adjustment_reason (
  inventory_adjustment_reason_id uuid
    PRIMARY KEY DEFAULT gen_random_uuid(),

  company_id uuid NOT NULL,

  reason_code text NOT NULL,
  reason_name text NOT NULL,
  description text,

  is_active boolean NOT NULL DEFAULT true,

  effective_from date NOT NULL DEFAULT current_date,
  effective_to date,

  created_at timestamptz NOT NULL DEFAULT now(),
  created_by text NOT NULL DEFAULT 'system',
  updated_at timestamptz NOT NULL DEFAULT now(),
  updated_by text,

  CONSTRAINT inventory_adjustment_reason_company_fkey
    FOREIGN KEY (company_id)
    REFERENCES core.company(company_id),

  CONSTRAINT inventory_adjustment_reason_code_not_blank_ck
    CHECK (btrim(reason_code) <> ''),

  CONSTRAINT inventory_adjustment_reason_name_not_blank_ck
    CHECK (btrim(reason_name) <> ''),

  CONSTRAINT inventory_adjustment_reason_effective_date_ck
    CHECK (
      effective_to IS NULL
      OR effective_to >= effective_from
    ),

  CONSTRAINT inventory_adjustment_reason_company_code_key
    UNIQUE (company_id,reason_code)
);

CREATE INDEX idx_inventory_adjustment_reason_active
  ON inventory.inventory_adjustment_reason(
    company_id,
    is_active,
    effective_from
  );

ALTER TABLE inventory.inventory_adjustment_reason
  ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE inventory.inventory_adjustment_reason IS
'P0 domain-specific inventory adjustment reason code set. owner_module=12.inventory. Not core.reason_code_master.';

-- ============================================================
-- 10. P0 #11 - RETURN REASON
-- logical owner_module: 04.order-management
-- Existing physical Order Management relations use sales schema.
-- ============================================================

CREATE TABLE sales.return_reason (
  return_reason_id uuid
    PRIMARY KEY DEFAULT gen_random_uuid(),

  company_id uuid NOT NULL,

  reason_code text NOT NULL,
  reason_name text NOT NULL,
  description text,

  is_active boolean NOT NULL DEFAULT true,

  effective_from date NOT NULL DEFAULT current_date,
  effective_to date,

  created_at timestamptz NOT NULL DEFAULT now(),
  created_by text NOT NULL DEFAULT 'system',
  updated_at timestamptz NOT NULL DEFAULT now(),
  updated_by text,

  CONSTRAINT return_reason_company_fkey
    FOREIGN KEY (company_id)
    REFERENCES core.company(company_id),

  CONSTRAINT return_reason_code_not_blank_ck
    CHECK (btrim(reason_code) <> ''),

  CONSTRAINT return_reason_name_not_blank_ck
    CHECK (btrim(reason_name) <> ''),

  CONSTRAINT return_reason_effective_date_ck
    CHECK (
      effective_to IS NULL
      OR effective_to >= effective_from
    ),

  CONSTRAINT return_reason_company_code_key
    UNIQUE (company_id,reason_code)
);

CREATE INDEX idx_return_reason_active
  ON sales.return_reason(
    company_id,
    is_active,
    effective_from
  );

ALTER TABLE sales.return_reason
  ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE sales.return_reason IS
'P0 domain-specific return reason code set. owner_module=04.order-management. Not core.reason_code_master.';

-- ============================================================
-- 11. IN-TRANSACTION ACCEPTANCE
-- ============================================================

DO $$
DECLARE
  n integer;
BEGIN
  SELECT count(*)
  INTO n
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace ns
    ON ns.oid=c.relnamespace
  WHERE ns.nspname='public'
    AND c.relkind IN ('r','p','m','S','f');

  IF n <> 0 THEN
    RAISE EXCEPTION
      'ACCEPTANCE: PUBLIC_NON_VIEW_RELATIONS=%',
      n;
  END IF;

  SELECT count(*)
  INTO n
  FROM pg_catalog.pg_proc p
  JOIN pg_catalog.pg_namespace ns
    ON ns.oid=p.pronamespace
  WHERE ns.nspname='public';

  IF n <> 0 THEN
    RAISE EXCEPTION
      'ACCEPTANCE: PUBLIC_ROUTINES=%',
      n;
  END IF;

  SELECT count(*)
  INTO n
  FROM pg_catalog.pg_trigger t
  JOIN pg_catalog.pg_class c
    ON c.oid=t.tgrelid
  JOIN pg_catalog.pg_namespace ns
    ON ns.oid=c.relnamespace
  WHERE ns.nspname='public'
    AND NOT t.tgisinternal;

  IF n <> 0 THEN
    RAISE EXCEPTION
      'ACCEPTANCE: PUBLIC_USER_TRIGGERS=%',
      n;
  END IF;

  SELECT count(*)
  INTO n
  FROM information_schema.role_table_grants g
  JOIN pg_catalog.pg_views v
    ON v.schemaname=g.table_schema
   AND v.viewname=g.table_name
  WHERE g.table_schema='public'
    AND g.privilege_type IN (
      'INSERT',
      'UPDATE',
      'DELETE',
      'TRUNCATE',
      'REFERENCES',
      'TRIGGER'
    );

  IF n <> 0 THEN
    RAISE EXCEPTION
      'ACCEPTANCE: PUBLIC_VIEW_DML_GRANTS=%',
      n;
  END IF;

  SELECT count(*)
  INTO n
  FROM _p0_public_interface_functions s
  JOIN pg_catalog.pg_proc p
    ON p.oid=s.function_oid
  JOIN pg_catalog.pg_namespace ns
    ON ns.oid=p.pronamespace
  WHERE ns.nspname='integration';

  IF n <> 29 THEN
    RAISE EXCEPTION
      'ACCEPTANCE: INTEGRATION_RELOCATED_FUNCTIONS=%',
      n;
  END IF;

  IF to_regprocedure('integration.my_company_id()') IS NULL THEN
    RAISE EXCEPTION
      'ACCEPTANCE: integration.my_company_id missing';
  END IF;

  IF to_regclass('sales.v_order_header_read') IS NULL THEN
    RAISE EXCEPTION
      'ACCEPTANCE: sales.v_order_header_read missing';
  END IF;

  IF to_regclass('inventory.stock_movement_reason') IS NULL THEN
    RAISE EXCEPTION
      'ACCEPTANCE: stock movement reason missing';
  END IF;

  IF to_regclass('inventory.inventory_adjustment_reason') IS NULL THEN
    RAISE EXCEPTION
      'ACCEPTANCE: inventory adjustment reason missing';
  END IF;

  IF to_regclass('sales.return_reason') IS NULL THEN
    RAISE EXCEPTION
      'ACCEPTANCE: return reason missing';
  END IF;

  IF to_regclass('core.reason_code_master') IS NULL THEN
    RAISE EXCEPTION
      'ACCEPTANCE: core.reason_code_master removed';
  END IF;
END
$$;


-- ============================================================
-- END ACCEPTED CHANGESET: CUT3_PUBLIC_VIEW_ONLY_REASON_MASTER
-- ============================================================

-- ============================================================
-- COMMIT ONLY AFTER ALL THREE ORIGINAL SUCCESSFUL CHANGESET
-- PRECONDITIONS, MUTATIONS AND RETAINED CHECKS HAVE PASSED.
-- ============================================================

COMMIT;
