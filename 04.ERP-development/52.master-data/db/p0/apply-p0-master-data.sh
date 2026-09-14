#!/data/data/com.termux/files/usr/bin/sh
set -eu

SELF_DIR="$(
  CDPATH= cd -- "$(dirname -- "$0")" &&
  pwd
)"

FORWARD="$SELF_DIR/001_P0_MASTER_DATA_FORWARD.sql"
VERIFY="$SELF_DIR/002_P0_MASTER_DATA_ADOPTION_VERIFY.sql"

[ -n "${DATABASE_URL:-}" ] || {
  echo "FAIL: DATABASE_URL_NOT_SET"
  exit 1
}

[ -f "$FORWARD" ] || {
  echo "FAIL: FORWARD_SQL_MISSING"
  exit 1
}

[ -f "$VERIFY" ] || {
  echo "FAIL: VERIFY_SQL_MISSING"
  exit 1
}

# ============================================================
# PHASE 1
# Catalog/object-only classification.
# No direct SELECT from a legacy table that may no longer exist.
# ============================================================

BASIC_STATE="$(
  psql "$DATABASE_URL" \
    -X \
    -v ON_ERROR_STOP=1 \
    -At \
    -F '|' <<'SQL'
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
m AS (
  SELECT
    -- --------------------------------------------------------
    -- P0 post-state metrics
    -- --------------------------------------------------------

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
    ) AS post_p0_object_count,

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
    ) AS post_legacy_relation_count,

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
    ) AS public_views,

    (
      SELECT count(*)
      FROM pg_class c
      JOIN pg_namespace n
        ON n.oid = c.relnamespace
      WHERE n.nspname = 'public'
        AND c.relkind IN ('r','p','m','S','f')
    ) AS public_non_view_relations,

    (
      SELECT count(*)
      FROM pg_proc p
      JOIN pg_namespace n
        ON n.oid = p.pronamespace
      WHERE n.nspname = 'public'
    ) AS public_routines,

    (
      SELECT count(*)
      FROM pg_trigger t
      JOIN pg_class c
        ON c.oid = t.tgrelid
      JOIN pg_namespace n
        ON n.oid = c.relnamespace
      WHERE n.nspname = 'public'
        AND NOT t.tgisinternal
    ) AS public_triggers,

    (
      SELECT count(*)
      FROM pg_proc p
      JOIN pg_namespace n
        ON n.oid = p.pronamespace
      WHERE n.nspname = 'public'
        AND p.prokind = 'f'
        AND p.prorettype = 'pg_catalog.trigger'::regtype
    ) AS public_trigger_functions,

    (
      SELECT count(*)
      FROM pg_proc p
      JOIN pg_namespace n
        ON n.oid = p.pronamespace
      WHERE n.nspname = 'public'
        AND p.prokind = 'f'
        AND p.prorettype <> 'pg_catalog.trigger'::regtype
    ) AS public_normal_functions,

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
    ) AS public_p0_signatures,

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
    ) AS integration_p0_signatures,

    COALESCE((
      SELECT
        coalesce(c.reloptions, ARRAY[]::text[])
        @> ARRAY['security_barrier=true']
      FROM pg_class c
      JOIN pg_namespace n
        ON n.oid = c.relnamespace
      WHERE n.nspname = 'sales'
        AND c.relname = 'v_order_header_read'
    ), false) AS post_security_barrier,

    COALESCE((
      SELECT
        pg_get_viewdef(c.oid, true)
        LIKE '%integration.my_company_id()%'
      FROM pg_class c
      JOIN pg_namespace n
        ON n.oid = c.relnamespace
      WHERE n.nspname = 'sales'
        AND c.relname = 'v_order_header_read'
    ), false) AS post_integration_company_scope,

    -- --------------------------------------------------------
    -- Source-derived initial PRE_P0 object conditions
    -- --------------------------------------------------------

    to_regclass('sales.customer') IS NOT NULL
      AS pre_sales_customer,

    to_regclass('purchase.supplier_master') IS NOT NULL
      AS pre_supplier_master,

    to_regclass('sales.customer_extension') IS NULL
      AS pre_customer_extension_absent,

    to_regclass('purchase.supplier_extension') IS NULL
      AS pre_supplier_extension_absent,

    to_regclass('sales.item') IS NOT NULL
      AS pre_sales_item,

    to_regclass('sales.item_uom') IS NOT NULL
      AS pre_sales_item_uom,

    to_regclass('master.item') IS NOT NULL
      AS pre_master_item,

    to_regclass('master.warehouse') IS NOT NULL
      AS pre_master_warehouse,

    to_regclass('master.storage_location') IS NOT NULL
      AS pre_master_storage_location,

    to_regclass('master.shelf') IS NOT NULL
      AS pre_master_shelf,

    to_regclass('core.uom') IS NOT NULL
      AS pre_core_uom,

    to_regclass('core.uom_conversion') IS NOT NULL
      AS pre_core_uom_conversion,

    to_regclass('master_data.item_core') IS NOT NULL
      AS pre_item_core,

    to_regclass('master_data.product_core') IS NOT NULL
      AS pre_product_core,

    to_regclass('master_data.unit_of_measure') IS NOT NULL
      AS pre_unit_of_measure,

    to_regclass('master_data.location_core') IS NOT NULL
      AS pre_location_core,

    to_regclass('master_data.master_record') IS NOT NULL
      AS pre_master_record,

    to_regclass('master_data.unit_of_measure_conversion') IS NULL
      AS pre_conversion_absent,

    to_regclass('master_data.warehouse_reference') IS NULL
      AS pre_warehouse_reference_absent,

    to_regnamespace('integration') IS NOT NULL
      AS pre_integration_schema,

    to_regnamespace('inventory') IS NOT NULL
      AS pre_inventory_schema,

    to_regnamespace('sales') IS NOT NULL
      AS pre_sales_schema,

    to_regclass('core.company') IS NOT NULL
      AS pre_company,

    to_regclass('core.reason_code_master') IS NOT NULL
      AS pre_generic_reason,

    to_regclass('inventory.stock_movement_reason') IS NULL
      AS pre_stock_reason_absent,

    to_regclass('inventory.inventory_adjustment_reason') IS NULL
      AS pre_adjustment_reason_absent,

    to_regclass('sales.return_reason') IS NULL
      AS pre_return_reason_absent
)
SELECT
  CASE
    -- Accepted P0 structural candidate.
    -- Full P0_POST_STATE classification is completed by VERIFY.
    WHEN
      post_p0_object_count = 13
      AND post_legacy_relation_count = 0
      AND legacy_master_schema_count = 0
      AND public_views = 131
      AND public_non_view_relations = 0
      AND public_routines = 0
      AND public_triggers = 0
      AND public_p0_signatures = 0
      AND integration_p0_signatures = 29
      AND post_security_barrier
      AND post_integration_company_scope
    THEN 'P0_POST_CANDIDATE'

    -- Source-derived initial PRE_P0 object/catalog conditions.
    WHEN
      pre_sales_customer
      AND pre_supplier_master
      AND pre_customer_extension_absent
      AND pre_supplier_extension_absent

      AND pre_sales_item
      AND pre_sales_item_uom

      AND pre_master_item
      AND pre_master_warehouse
      AND pre_master_storage_location
      AND pre_master_shelf

      AND pre_core_uom
      AND pre_core_uom_conversion

      AND pre_item_core
      AND pre_product_core
      AND pre_unit_of_measure
      AND pre_location_core
      AND pre_master_record

      AND pre_conversion_absent
      AND pre_warehouse_reference_absent

      AND pre_integration_schema
      AND pre_inventory_schema
      AND pre_sales_schema

      AND pre_company
      AND pre_generic_reason

      AND pre_stock_reason_absent
      AND pre_adjustment_reason_absent
      AND pre_return_reason_absent

      AND public_views = 131
      AND public_non_view_relations = 0
      AND public_routines = 79
      AND public_triggers = 27
      AND public_normal_functions = 29
      AND public_trigger_functions = 50

      -- Strengthen the successful-source count condition with
      -- the accepted exact P0 signature set.
      AND public_p0_signatures = 29
      AND integration_p0_signatures = 0
    THEN 'PRE_P0_CANDIDATE'

    ELSE 'UNKNOWN_OR_PARTIAL'
  END
FROM m;

ROLLBACK;
SQL
)"

BASIC_STATE="$(
  printf '%s\n' "$BASIC_STATE" |
  awk '
    $0=="P0_POST_CANDIDATE" ||
    $0=="PRE_P0_CANDIDATE" ||
    $0=="UNKNOWN_OR_PARTIAL" {
      print
    }
  '
)"

[ "$(printf '%s\n' "$BASIC_STATE" | sed '/^$/d' | wc -l | tr -d ' ')" -eq 1 ] || {
  echo "FAIL: BASIC_STATE_CLASSIFICATION_INVALID"
  printf '%s\n' "$BASIC_STATE"
  exit 1
}

case "$BASIC_STATE" in
  P0_POST_CANDIDATE)
    echo "STATE_CANDIDATE=P0_POST_STATE"
    echo "FORWARD_EXECUTION=NO"
    echo "MODE=P0_POST_STATE_ADOPTION"

    if psql "$DATABASE_URL" \
      -X \
      -v ON_ERROR_STOP=1 \
      -f "$VERIFY"
    then
      echo "P0_DB_STATE=P0_POST_STATE"
      echo "RESULT=ADOPTED_ALREADY_APPLIED"
      exit 0
    else
      echo "FAIL: P0_POST_CANDIDATE_FAILED_FULL_ADOPTION_VERIFY"
      echo "P0_DB_STATE=UNKNOWN_OR_PARTIAL"
      echo "FORWARD_EXECUTION=NO"
      echo "AUTO_REPAIR=NO"
      exit 1
    fi
    ;;

  PRE_P0_CANDIDATE)
    echo "STATE_CANDIDATE=PRE_P0_EXACT"
    echo "PRE_P0_DATA_VALIDATION=START"

    # --------------------------------------------------------
    # PHASE 2
    # Direct legacy-data validation.
    #
    # Phase 1 already established that every legacy relation
    # referenced here exists.
    #
    # These checks mirror CUT1 successful-source preconditions.
    # --------------------------------------------------------

    PRE_DATA_STATE="$(
      psql "$DATABASE_URL" \
        -X \
        -v ON_ERROR_STOP=1 \
        -At \
        -F '|' <<'SQL'
BEGIN TRANSACTION READ ONLY;

SELECT
  CASE
    WHEN
      NOT EXISTS (
        SELECT 1
        FROM sales.customer
        LIMIT 1
      )

      AND NOT EXISTS (
        SELECT 1
        FROM purchase.supplier_master
        LIMIT 1
      )

      AND NOT EXISTS (
        SELECT 1
        FROM sales.billing_header
        WHERE customer_id IS NOT NULL
        LIMIT 1
      )

      AND NOT EXISTS (
        SELECT 1
        FROM sales.customer_address
        WHERE customer_id IS NOT NULL
        LIMIT 1
      )

      AND NOT EXISTS (
        SELECT 1
        FROM sales.customer_contact
        WHERE customer_id IS NOT NULL
        LIMIT 1
      )

      AND NOT EXISTS (
        SELECT 1
        FROM sales.customer_payment_term
        WHERE customer_id IS NOT NULL
        LIMIT 1
      )

      AND NOT EXISTS (
        SELECT 1
        FROM sales.order_header
        WHERE customer_id IS NOT NULL
        LIMIT 1
      )

      AND NOT EXISTS (
        SELECT 1
        FROM sales.sales_quotation
        WHERE customer_id IS NOT NULL
        LIMIT 1
      )

      AND NOT EXISTS (
        SELECT 1
        FROM purchase.purchase_invoice
        WHERE supplier_id IS NOT NULL
        LIMIT 1
      )

      AND NOT EXISTS (
        SELECT 1
        FROM purchase.purchase_order_header
        WHERE supplier_id IS NOT NULL
        LIMIT 1
      )

      AND NOT EXISTS (
        SELECT 1
        FROM purchase.purchase_quotation
        WHERE supplier_id IS NOT NULL
        LIMIT 1
      )

      AND NOT EXISTS (
        SELECT 1
        FROM purchase.supplier_address
        WHERE supplier_id IS NOT NULL
        LIMIT 1
      )

      AND NOT EXISTS (
        SELECT 1
        FROM purchase.supplier_contact
        WHERE supplier_id IS NOT NULL
        LIMIT 1
      )

      AND NOT EXISTS (
        SELECT 1
        FROM purchase.supplier_payment_term
        WHERE supplier_id IS NOT NULL
        LIMIT 1
      )

    THEN 'PRE_DATA_EXACT'
    ELSE 'PRE_DATA_MISMATCH'
  END;

ROLLBACK;
SQL
    )"

    PRE_DATA_STATE="$(
      printf '%s\n' "$PRE_DATA_STATE" |
      awk '
        $0=="PRE_DATA_EXACT" ||
        $0=="PRE_DATA_MISMATCH" {
          print
        }
      '
    )"

    [ "$(printf '%s\n' "$PRE_DATA_STATE" | sed '/^$/d' | wc -l | tr -d ' ')" -eq 1 ] || {
      echo "FAIL: PRE_DATA_STATE_INVALID"
      echo "P0_DB_STATE=UNKNOWN_OR_PARTIAL"
      echo "FORWARD_EXECUTION=NO"
      exit 1
    }

    if [ "$PRE_DATA_STATE" != "PRE_DATA_EXACT" ]; then
      echo "FAIL: PRE_P0_SOURCE_DATA_PRECONDITION_MISMATCH"
      echo "P0_DB_STATE=UNKNOWN_OR_PARTIAL"
      echo "FORWARD_EXECUTION=NO"
      echo "AUTO_REPAIR=NO"
      exit 1
    fi

    echo "PRE_P0_DATA_VALIDATION=PASS"
    echo "P0_DB_STATE=PRE_P0_EXACT"

    if [ "${ERP_P0_DB_APPLY_GO:-}" != \
         "ERP_DB_P0_MASTER_DATA_PERSISTENCE_FORWARD_GO" ]; then
      echo "FAIL: EXPLICIT_DB_APPLY_GO_REQUIRED"
      echo "FORWARD_EXECUTION=NO"
      exit 1
    fi

    echo "FORWARD_EXECUTION=YES"
    echo "AUTO_RETRY=NO"

    psql "$DATABASE_URL" \
      -X \
      -v ON_ERROR_STOP=1 \
      -f "$FORWARD"

    echo "FORWARD_EXECUTION_RESULT=PASS"
    echo "POST_FORWARD_VERIFY=START"

    psql "$DATABASE_URL" \
      -X \
      -v ON_ERROR_STOP=1 \
      -f "$VERIFY"

    echo "RESULT=FORWARD_APPLIED_AND_VERIFIED"
    ;;

  UNKNOWN_OR_PARTIAL)
    echo "P0_DB_STATE=UNKNOWN_OR_PARTIAL"
    echo "FAIL: UNKNOWN_OR_PARTIAL"
    echo "FORWARD_EXECUTION=NO"
    echo "AUTO_REPAIR=NO"
    echo "READ_ONLY_INVESTIGATION_REQUIRED=YES"
    exit 1
    ;;

  *)
    echo "FAIL: INVALID_BASIC_STATE=$BASIC_STATE"
    echo "FORWARD_EXECUTION=NO"
    exit 1
    ;;
esac
