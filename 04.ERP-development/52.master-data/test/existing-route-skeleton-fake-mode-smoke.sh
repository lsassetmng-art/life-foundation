#!/data/data/com.termux/files/usr/bin/bash
set -u

RUN_DIR="${1:-}"
if [ -z "$RUN_DIR" ]; then
  RUN_DIR="$HOME/04.ERP-development/52.master-data/test/900.meta/$(date '+%Y%m%d_%H%M%S')_existing_route_skeleton_fake_mode_smoke_direct"
fi

BASE="$HOME/04.ERP-development/52.master-data"
SERVER="$BASE/api/master-data-api-fake-mode-server.mjs"
PORT="${ERP_52_MASTER_DATA_FAKE_MODE_PORT:-8921}"
BASE_URL="http://127.0.0.1:$PORT"

mkdir -p "$RUN_DIR"

LOG="$RUN_DIR/existing_route_skeleton_fake_mode_smoke.log"
SERVER_LOG="$RUN_DIR/fake_mode_server.log"
HEALTH_OUT="$RUN_DIR/health.json"
LIST_OUT="$RUN_DIR/list.json"
DRAFT_OUT="$RUN_DIR/draft.json"
ACK_OUT="$RUN_DIR/acknowledgement.json"
SNAPSHOT_OUT="$RUN_DIR/snapshot.json"

: > "$LOG"

fail(){
  echo "FAIL: $1" >> "$LOG"
  [ -n "${SERVER_PID:-}" ] && kill "$SERVER_PID" >/dev/null 2>&1 || true
  exit 1
}

pass(){
  echo "PASS: $1" >> "$LOG"
}

[ -f "$SERVER" ] || fail "fake-mode server missing"

ERP_52_MASTER_DATA_FAKE_MODE_PORT="$PORT" node "$SERVER" > "$SERVER_LOG" 2>&1 &
SERVER_PID="$!"

i=0
while [ "$i" -lt 40 ]; do
  if curl -fsS "$BASE_URL/health" >/dev/null 2>&1; then
    break
  fi
  i=$((i+1))
  sleep 0.25
done

curl -fsS "$BASE_URL/health" > "$HEALTH_OUT" || fail "health failed"
grep -q "MASTER_DATA_FAKE_MODE_HEALTH_OK" "$HEALTH_OUT" || fail "health result code missing"
pass "health"

curl -fsS "$BASE_URL/erp/52-master-data/v1/masters/item?search=item" > "$LIST_OUT" || fail "master list failed"
grep -q "MASTER_LIST_FAKE_OK" "$LIST_OUT" || fail "master list result code missing"
pass "master list"

curl -fsS \
  -H 'content-type: application/json' \
  -d '{"master_code":"ITEM-SMOKE","display_name":"Smoke Item"}' \
  "$BASE_URL/erp/52-master-data/v1/masters/item/draft" > "$DRAFT_OUT" || fail "draft failed"
grep -q "MASTER_DRAFT_FAKE_ACCEPTED" "$DRAFT_OUT" || fail "draft result code missing"
pass "draft"

curl -fsS \
  -H 'content-type: application/json' \
  -d '{"publication_id":"fake-publication-001"}' \
  "$BASE_URL/erp/52-master-data/v1/acknowledgements" > "$ACK_OUT" || fail "acknowledgement failed"
grep -q "ACKNOWLEDGEMENT_FAKE_ACCEPTED" "$ACK_OUT" || fail "acknowledgement result code missing"
pass "acknowledgement"

curl -fsS "$BASE_URL/erp/52-master-data/v1/bi-snapshots/item" > "$SNAPSHOT_OUT" || fail "snapshot failed"
grep -q "BI_SNAPSHOT_FAKE_OK" "$SNAPSHOT_OUT" || fail "snapshot result code missing"
pass "snapshot"

grep -R -q '"db_connection": false' "$HEALTH_OUT" "$LIST_OUT" "$DRAFT_OUT" "$ACK_OUT" "$SNAPSHOT_OUT" || fail "no-DB marker missing"
pass "no-DB marker"

kill "$SERVER_PID" >/dev/null 2>&1 || true

echo "PASS_MASTER_DATA_EXISTING_ROUTE_SKELETON_FAKE_MODE_SMOKE" >> "$LOG"
echo "FINAL_RESULT=PASS_MASTER_DATA_EXISTING_ROUTE_SKELETON_FAKE_MODE_SMOKE" >> "$LOG"
echo "DB_APPLY_STATUS=STOPPED" >> "$LOG"
echo "DDL_APPLY=NO" >> "$LOG"
echo "RLS_APPLY=NO" >> "$LOG"
echo "DB_CONNECTION=NO" >> "$LOG"
echo "DB_MUTATION=NO" >> "$LOG"
echo "PSQL_EXECUTED=NO" >> "$LOG"
