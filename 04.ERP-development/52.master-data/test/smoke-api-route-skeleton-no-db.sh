#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail

PORT="${ERP_52_MASTER_DATA_API_PORT:-8892}"
BASE_URL="http://127.0.0.1:${PORT}"
API_ROOT="$HOME/04.ERP-development/52.master-data/api"
RUN_DIR="${1:-$HOME/04.ERP-development/52.master-data/test/900.meta/manual_api_skeleton_smoke}"
mkdir -p "$RUN_DIR"

SERVER_LOG="$RUN_DIR/server.log"
SMOKE_LOG="$RUN_DIR/smoke.log"

: > "$SMOKE_LOG"

node --check "$API_ROOT/master-data-api-skeleton-server.mjs" >> "$SMOKE_LOG" 2>&1
node --check "$API_ROOT/routes/master-data-routes.mjs" >> "$SMOKE_LOG" 2>&1
node --check "$API_ROOT/http/http-utils.mjs" >> "$SMOKE_LOG" 2>&1
node --check "$HOME/04.ERP-development/52.master-data/domain/validation/master-data-api-contract.mjs" >> "$SMOKE_LOG" 2>&1
node --check "$HOME/04.ERP-development/52.master-data/application/services/master-data-memory-service.mjs" >> "$SMOKE_LOG" 2>&1

ERP_52_MASTER_DATA_API_PORT="$PORT" node "$API_ROOT/master-data-api-skeleton-server.mjs" > "$SERVER_LOG" 2>&1 &
SERVER_PID="$!"

cleanup() {
  if kill -0 "$SERVER_PID" >/dev/null 2>&1; then
    kill "$SERVER_PID" >/dev/null 2>&1 || true
    wait "$SERVER_PID" >/dev/null 2>&1 || true
  fi
}
trap cleanup EXIT

READY=0
for _ in 1 2 3 4 5 6 7 8 9 10; do
  if curl -fsS "$BASE_URL/health" > "$RUN_DIR/health.json" 2>> "$SMOKE_LOG"; then
    READY=1
    break
  fi
  sleep 0.5
done

if [ "$READY" -ne 1 ]; then
  echo "FAIL: server did not become ready" >> "$SMOKE_LOG"
  exit 1
fi

curl -fsS "$BASE_URL/erp/52-master-data/v1/masters/customer?company_id=00000000-0000-4000-8000-000000000001" > "$RUN_DIR/list_customer.json"

cat > "$RUN_DIR/create_customer_payload.json" <<'JSON'
{
  "request_id": "req_52md_create_draft_000001",
  "company_id": "00000000-0000-4000-8000-000000000001",
  "actor": {
    "actor_id": "user_000001",
    "actor_type": "user",
    "actor_role": "master_data_editor",
    "source_module": "52.master-data"
  },
  "idempotency_key": "idem_52md_create_draft_000001",
  "request_reason": "create customer master draft",
  "requested_at": "2026-04-29T00:00:00+09:00",
  "payload": {
    "master_domain": "customer",
    "code": "CUST-000001",
    "name": "Sample Customer",
    "display_name": "Sample Customer",
    "status": "draft",
    "effective_from": "2026-04-29",
    "effective_to": null,
    "attributes": {
      "business_partner_id": null,
      "customer_role_type": "sold_to",
      "default_currency_code": "JPY",
      "default_tax_reference": null
    },
    "identifier_set": [
      {
        "identifier_type": "internal_customer_code",
        "identifier_value": "CUST-000001",
        "primary_flag": true,
        "effective_from": "2026-04-29",
        "effective_to": null
      }
    ],
    "lineage": {
      "lineage_reference": "lin_create_customer_000001",
      "source_change_request_id": null,
      "approval_reference": null
    }
  }
}
JSON

curl -fsS \
  -H 'content-type: application/json' \
  -X POST \
  --data @"$RUN_DIR/create_customer_payload.json" \
  "$BASE_URL/erp/52-master-data/v1/masters/customer/draft" \
  > "$RUN_DIR/create_customer_response.json"

cat > "$RUN_DIR/create_publication_payload.json" <<'JSON'
{
  "request_id": "req_52md_create_publication_000001",
  "company_id": "00000000-0000-4000-8000-000000000001",
  "actor": {
    "actor_id": "system_52md",
    "actor_type": "system",
    "actor_role": "master_data_publisher",
    "source_module": "52.master-data"
  },
  "idempotency_key": "idem_52md_create_publication_000001",
  "request_reason": "publish activated customer master",
  "requested_at": "2026-04-29T00:45:00+09:00",
  "payload": {
    "master_domain": "customer",
    "publication_type": "delta_create",
    "publication_reason": "new customer activated",
    "master_record_reference_set": [
      {
        "master_record_id": "00000000-0000-4000-8000-100000000001",
        "master_version_id": "00000000-0000-4000-8000-200000000001"
      }
    ],
    "target_module_set": ["03.crm", "02.sfa", "01.sales", "05.billing", "30.accounting"],
    "publication_line_set": [
      {
        "master_record_id": "00000000-0000-4000-8000-100000000001",
        "master_version_id": "00000000-0000-4000-8000-200000000001",
        "change_type": "create",
        "effective_from": "2026-04-29",
        "effective_to": null,
        "payload_reference": "md_payload_customer_000001"
      }
    ],
    "lineage": {
      "lineage_reference": "lin_pub_000001",
      "source_change_request_id": null,
      "approval_reference": "apv_000002"
    }
  }
}
JSON

curl -fsS \
  -H 'content-type: application/json' \
  -X POST \
  --data @"$RUN_DIR/create_publication_payload.json" \
  "$BASE_URL/erp/52-master-data/v1/publications" \
  > "$RUN_DIR/create_publication_response.json"

curl -fsS "$BASE_URL/erp/52-master-data/v1/source-extension-matrix" > "$RUN_DIR/source_extension_matrix.json"
curl -fsS "$BASE_URL/erp/52-master-data/v1/bi-snapshots/customer?company_id=00000000-0000-4000-8000-000000000001" > "$RUN_DIR/bi_snapshot_customer.json"

for marker in \
  "MASTER_DRAFT_CREATED" \
  "PUBLICATION_PACKAGE_CREATED" \
  "MASTER_RECORD_LISTED" \
  "BI_SNAPSHOT_READ" \
  "source extension only"
do
  if ! grep -R -q "$marker" "$RUN_DIR"; then
    echo "FAIL: marker not found: $marker" >> "$SMOKE_LOG"
    exit 1
  fi
done

if grep -R -Eiq "DATABASE_URL|psql|insert into|update |delete from|create table|alter table|drop table|truncate" "$API_ROOT" "$HOME/04.ERP-development/52.master-data/application" "$HOME/04.ERP-development/52.master-data/domain"; then
  echo "FAIL: mutation/db term detected in API skeleton source" >> "$SMOKE_LOG"
  exit 1
fi

echo "PASS: API route skeleton no-db smoke passed" >> "$SMOKE_LOG"
