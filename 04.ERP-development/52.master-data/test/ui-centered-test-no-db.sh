#!/data/data/com.termux/files/usr/bin/bash
set -u

RUN_DIR="${1:-$HOME/04.ERP-development/52.master-data/test/900.meta/manual_ui_centered_no_db}"
PORT="${ERP_52_MASTER_DATA_UI_PORT:-8894}"
BASE_URL="http://127.0.0.1:${PORT}"
IMPL_ROOT="$HOME/04.ERP-development/52.master-data"
SERVER="$IMPL_ROOT/presentation/server/master-data-ui-static-server.mjs"

mkdir -p "$RUN_DIR"

SERVER_LOG="$RUN_DIR/ui_server.log"
TEST_LOG="$RUN_DIR/ui_test.log"
SERVER_PID=""

cleanup() {
  if [ -n "${SERVER_PID:-}" ] && kill -0 "$SERVER_PID" >/dev/null 2>&1; then
    kill "$SERVER_PID" >/dev/null 2>&1 || true
    wait "$SERVER_PID" >/dev/null 2>&1 || true
  fi
}
trap cleanup EXIT

: > "$TEST_LOG"

node --check "$SERVER" >> "$TEST_LOG" 2>&1 || exit 1
grep -v '^import ' "$IMPL_ROOT/presentation/static/master-data-ui.js" > "$RUN_DIR/master-data-ui.syntax-check.mjs"
node --check "$RUN_DIR/master-data-ui.syntax-check.mjs" >> "$TEST_LOG" 2>&1 || exit 1
node --check "$IMPL_ROOT/_commonos/adapter/master-data-commonos-adapter.mjs" >> "$TEST_LOG" 2>&1 || exit 1
node --check "$IMPL_ROOT/_commonos/mapper/master-data-commonos-mapper.mjs" >> "$TEST_LOG" 2>&1 || exit 1
node --check "$IMPL_ROOT/_commonos/presenter/master-data-commonos-presenter.mjs" >> "$TEST_LOG" 2>&1 || exit 1
node "$IMPL_ROOT/_commonos/test/ui-contract-test.mjs" >> "$TEST_LOG" 2>&1 || exit 1

ERP_52_MASTER_DATA_UI_PORT="$PORT" node "$SERVER" > "$SERVER_LOG" 2>&1 &
SERVER_PID="$!"

READY=0
for _ in 1 2 3 4 5 6 7 8 9 10; do
  if curl -fsS "$BASE_URL/health" > "$RUN_DIR/health.json" 2>> "$TEST_LOG"; then
    READY=1
    break
  fi
  sleep 0.5
done

if [ "$READY" -ne 1 ]; then
  echo "FAIL: UI server did not become ready" >> "$TEST_LOG"
  exit 1
fi

curl -fsS "$BASE_URL/" > "$RUN_DIR/index.html" 2>> "$TEST_LOG" || exit 1
curl -fsS "$BASE_URL/static/styles.css" > "$RUN_DIR/styles.css" 2>> "$TEST_LOG" || exit 1
curl -fsS "$BASE_URL/static/master-data-ui.js" > "$RUN_DIR/master-data-ui.js" 2>> "$TEST_LOG" || exit 1
curl -fsS "$BASE_URL/_commonos/theme/master-data-commonos-theme.css" > "$RUN_DIR/commonos-theme.css" 2>> "$TEST_LOG" || exit 1
curl -fsS "$BASE_URL/_commonos/adapter/master-data-commonos-adapter.mjs" > "$RUN_DIR/adapter.mjs" 2>> "$TEST_LOG" || exit 1
curl -fsS "$BASE_URL/_commonos/mapper/master-data-commonos-mapper.mjs" > "$RUN_DIR/mapper.mjs" 2>> "$TEST_LOG" || exit 1
curl -fsS "$BASE_URL/_commonos/presenter/master-data-commonos-presenter.mjs" > "$RUN_DIR/presenter.mjs" 2>> "$TEST_LOG" || exit 1

for marker in \
  'data-testid="topbar"' \
  'data-testid="side-nav"' \
  'data-testid="summary-grid"' \
  'data-testid="toolbar"' \
  'data-testid="master-table"' \
  'data-testid="detail-panel"' \
  'data-testid="publication-panel"' \
  'data-testid="boundary-panel"' \
  'data-testid="validation-panel"' \
  'Validate Draft Payload' \
  'DB: DISABLED' \
  'CommonOS: ERP Dense'
do
  if ! grep -q "$marker" "$RUN_DIR/index.html"; then
    echo "FAIL: UI marker missing: $marker" >> "$TEST_LOG"
    exit 1
  fi
done

for marker in \
  'Sample Customer' \
  'source extension only' \
  'UI_DRAFT_PAYLOAD_PREVIEW_VALID' \
  'Database connection disabled' \
  'Database mutation disabled'
do
  if ! grep -q "$marker" "$RUN_DIR/master-data-ui.js"; then
    echo "FAIL: JS marker missing: $marker" >> "$TEST_LOG"
    exit 1
  fi
done

if grep -R -Eiq "DATABASE_URL|psql|insert into|delete from|create table|alter table|drop table|truncate" \
  "$IMPL_ROOT/presentation" "$IMPL_ROOT/_commonos" 2>/dev/null
then
  echo "FAIL: DB/write term detected in UI/CommonOS source" >> "$TEST_LOG"
  exit 1
fi

echo "PASS_UI_CENTERED_NO_DB" >> "$TEST_LOG"
printf "%s\n" "PASS_UI_CENTERED_NO_DB_R2" >> "$TEST_LOG"
