\set ON_ERROR_STOP on

-- ============================================================
-- P0 MASTER DATA ADOPTION / POST-FORWARD VERIFY
-- READ ONLY
-- NO REPAIR
-- ============================================================

BEGIN TRANSACTION READ ONLY;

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
base AS (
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
      FROM information_schema.role_table_grants g
      WHERE g.table_schema = 'public'
        AND g.privilege_type IN (
          'INSERT',
          'UPDATE',
          'DELETE',
          'TRUNCATE',
          'REFERENCES',
          'TRIGGER'
        )
    ) AS public_view_dml_grant_count,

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
    ) AS p0_integration_signature_count,

    (
      SELECT count(*)
      FROM pg_proc p
      JOIN pg_namespace n
        ON n.oid = p.pronamespace
      WHERE n.nspname = 'integration'
        AND p.prokind = 'f'
    ) AS integration_total_function_count,

    to_regprocedure('integration.my_company_id()') IS NOT NULL
      AS my_company_id_present,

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
    ), false) AS order_header_company_scope,

    to_regclass('core.reason_code_master') IS NOT NULL
      AS generic_reason_master_present,

    EXISTS (
      SELECT 1
      FROM information_schema.columns
      WHERE table_schema = 'master_data'
        AND table_name = 'master_identifier'
        AND column_name = 'identifier_type'
    ) AS identifier_type_present
),
fk AS (
  SELECT
    count(*) FILTER (
      WHERE dst.relname = 'item_core'
    ) AS item_fk_count,

    count(*) FILTER (
      WHERE dst.relname = 'item_core'
        AND array_length(con.conkey,1) = 1
        AND array_length(con.confkey,1) = 1
        AND da.attname = 'master_record_id'
        AND format_type(sa.atttypid, sa.atttypmod) = 'uuid'
        AND con.convalidated
    ) AS item_fk_semantic_count,

    count(*) FILTER (
      WHERE dst.relname = 'customer_core'
    ) AS customer_fk_count,

    count(*) FILTER (
      WHERE dst.relname = 'customer_core'
        AND array_length(con.conkey,1) = 1
        AND array_length(con.confkey,1) = 1
        AND da.attname = 'master_record_id'
        AND format_type(sa.atttypid, sa.atttypmod) = 'uuid'
        AND con.convalidated
    ) AS customer_fk_semantic_count,

    count(*) FILTER (
      WHERE dst.relname = 'supplier_core'
    ) AS supplier_fk_count,

    count(*) FILTER (
      WHERE dst.relname = 'supplier_core'
        AND array_length(con.conkey,1) = 1
        AND array_length(con.confkey,1) = 1
        AND da.attname = 'master_record_id'
        AND format_type(sa.atttypid, sa.atttypmod) = 'uuid'
        AND con.convalidated
    ) AS supplier_fk_semantic_count

  FROM pg_constraint con
  JOIN pg_class src
    ON src.oid = con.conrelid
  JOIN pg_namespace src_ns
    ON src_ns.oid = src.relnamespace
  JOIN pg_class dst
    ON dst.oid = con.confrelid
  JOIN pg_namespace dst_ns
    ON dst_ns.oid = dst.relnamespace
  LEFT JOIN pg_attribute sa
    ON sa.attrelid = src.oid
   AND array_length(con.conkey,1) = 1
   AND sa.attnum = con.conkey[1]
  LEFT JOIN pg_attribute da
    ON da.attrelid = dst.oid
   AND array_length(con.confkey,1) = 1
   AND da.attnum = con.confkey[1]
  WHERE con.contype = 'f'
    AND src_ns.nspname <> 'master_data'
    AND dst_ns.nspname = 'master_data'
    AND dst.relname IN (
      'item_core',
      'customer_core',
      'supplier_core'
    )
),
specific AS (
  SELECT
    EXISTS (
      SELECT 1
      FROM pg_constraint con
      JOIN pg_class src
        ON src.oid = con.conrelid
      JOIN pg_namespace sns
        ON sns.oid = src.relnamespace
      JOIN pg_class dst
        ON dst.oid = con.confrelid
      JOIN pg_namespace dns
        ON dns.oid = dst.relnamespace
      JOIN pg_attribute sa
        ON sa.attrelid = src.oid
       AND sa.attnum = con.conkey[1]
      JOIN pg_attribute da
        ON da.attrelid = dst.oid
       AND da.attnum = con.confkey[1]
      WHERE con.contype = 'f'
        AND array_length(con.conkey,1) = 1
        AND array_length(con.confkey,1) = 1
        AND sns.nspname = 'master_data'
        AND src.relname = 'item_core'
        AND sa.attname = 'base_uom_record_id'
        AND dns.nspname = 'master_data'
        AND dst.relname = 'unit_of_measure'
        AND da.attname = 'master_record_id'
    ) AS item_base_uom_fk,

    EXISTS (
      SELECT 1
      FROM pg_constraint con
      JOIN pg_class src
        ON src.oid = con.conrelid
      JOIN pg_namespace sns
        ON sns.oid = src.relnamespace
      JOIN pg_class dst
        ON dst.oid = con.confrelid
      JOIN pg_namespace dns
        ON dns.oid = dst.relnamespace
      JOIN pg_attribute sa
        ON sa.attrelid = src.oid
       AND sa.attnum = con.conkey[1]
      JOIN pg_attribute da
        ON da.attrelid = dst.oid
       AND da.attnum = con.confkey[1]
      WHERE con.contype = 'f'
        AND array_length(con.conkey,1) = 1
        AND array_length(con.confkey,1) = 1
        AND sns.nspname = 'master_data'
        AND src.relname = 'product_core'
        AND sa.attname = 'default_item_record_id'
        AND dns.nspname = 'master_data'
        AND dst.relname = 'item_core'
        AND da.attname = 'master_record_id'
    ) AS product_default_item_fk,

    EXISTS (
      SELECT 1
      FROM pg_constraint con
      JOIN pg_class src
        ON src.oid = con.conrelid
      JOIN pg_namespace sns
        ON sns.oid = src.relnamespace
      JOIN pg_class dst
        ON dst.oid = con.confrelid
      JOIN pg_namespace dns
        ON dns.oid = dst.relnamespace
      JOIN pg_attribute sa
        ON sa.attrelid = src.oid
       AND sa.attnum = con.conkey[1]
      JOIN pg_attribute da
        ON da.attrelid = dst.oid
       AND da.attnum = con.confkey[1]
      WHERE con.contype = 'f'
        AND array_length(con.conkey,1) = 1
        AND array_length(con.confkey,1) = 1
        AND sns.nspname = 'master_data'
        AND src.relname = 'location_core'
        AND sa.attname = 'parent_location_record_id'
        AND dns.nspname = 'master_data'
        AND dst.relname = 'location_core'
        AND da.attname = 'master_record_id'
    ) AS location_parent_fk,

    (
      SELECT count(*) = 2
      FROM information_schema.columns
      WHERE
        (
          table_schema = 'manufacturing'
          AND table_name = 'manufacturing_execution'
          AND column_name = 'warehouse_id'
          AND udt_name = 'int8'
        )
        OR
        (
          table_schema = 'purchase'
          AND table_name = 'purchase_receipt'
          AND column_name = 'warehouse_id'
          AND udt_name = 'int8'
        )
    ) AS operational_warehouse_bigint_preserved
),
rls AS (
  SELECT
    count(*) FILTER (
      WHERE c.relrowsecurity
        AND NOT c.relforcerowsecurity
        AND pol.polname IS NULL
    ) = 5 AS accepted_rls_state
  FROM pg_class c
  JOIN pg_namespace n
    ON n.oid = c.relnamespace
  LEFT JOIN pg_policy pol
    ON pol.polrelid = c.oid
  WHERE (n.nspname,c.relname) IN (
    ('master_data','unit_of_measure_conversion'),
    ('master_data','warehouse_reference'),
    ('inventory','stock_movement_reason'),
    ('inventory','inventory_adjustment_reason'),
    ('sales','return_reason')
  )
),
result AS (
  SELECT
    b.*,
    f.*,
    s.*,
    r.accepted_rls_state,

    (
      b.p0_object_count = 13
      AND b.legacy_relation_count = 0
      AND b.legacy_master_schema_count = 0
      AND b.public_view_count = 131
      AND b.public_non_view_relation_count = 0
      AND b.public_routine_count = 0
      AND b.public_user_trigger_count = 0
      AND b.public_view_dml_grant_count = 0
      AND b.p0_integration_signature_count = 29
      AND b.my_company_id_present
      AND b.order_header_security_barrier
      AND b.order_header_company_scope
      AND b.generic_reason_master_present
      AND b.identifier_type_present
      AND f.item_fk_count = 26
      AND f.item_fk_semantic_count = 26
      AND f.customer_fk_count = 7
      AND f.customer_fk_semantic_count = 7
      AND f.supplier_fk_count = 7
      AND f.supplier_fk_semantic_count = 7
      AND s.item_base_uom_fk
      AND s.product_default_item_fk
      AND s.location_parent_fk
      AND s.operational_warehouse_bigint_preserved
      AND r.accepted_rls_state
    ) AS accepted
  FROM base b
  CROSS JOIN fk f
  CROSS JOIN specific s
  CROSS JOIN rls r
)
SELECT
  'P0_OBJECT_COUNT=' || p0_object_count || E'\n' ||
  'LEGACY_RELATION_COUNT=' || legacy_relation_count || E'\n' ||
  'LEGACY_MASTER_SCHEMA_COUNT=' || legacy_master_schema_count || E'\n' ||
  'PUBLIC_VIEWS=' || public_view_count || E'\n' ||
  'PUBLIC_NON_VIEW_RELATIONS=' || public_non_view_relation_count || E'\n' ||
  'PUBLIC_ROUTINES=' || public_routine_count || E'\n' ||
  'PUBLIC_USER_TRIGGERS=' || public_user_trigger_count || E'\n' ||
  'PUBLIC_VIEW_DML_GRANTS=' || public_view_dml_grant_count || E'\n' ||
  'INTEGRATION_TOTAL_FUNCTIONS=' || integration_total_function_count || E'\n' ||
  'P0_INTEGRATION_SIGNATURES=' || p0_integration_signature_count || E'\n' ||
  'ITEM_FK_COUNT=' || item_fk_count || E'\n' ||
  'ITEM_FK_SEMANTIC_COUNT=' || item_fk_semantic_count || E'\n' ||
  'CUSTOMER_FK_COUNT=' || customer_fk_count || E'\n' ||
  'CUSTOMER_FK_SEMANTIC_COUNT=' || customer_fk_semantic_count || E'\n' ||
  'SUPPLIER_FK_COUNT=' || supplier_fk_count || E'\n' ||
  'SUPPLIER_FK_SEMANTIC_COUNT=' || supplier_fk_semantic_count || E'\n' ||
  'P0_ADOPTION_ACCEPTED=' || accepted
    AS verification_report,

  1 / (accepted::integer)
    AS p0_adoption_assertion

FROM result;

\echo P0_ADOPTION_VERIFY=PASS

ROLLBACK;
