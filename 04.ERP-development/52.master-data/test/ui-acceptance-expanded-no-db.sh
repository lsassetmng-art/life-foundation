#!/data/data/com.termux/files/usr/bin/bash
set -u

RUN_DIR="${1:-}"
if [ -z "$RUN_DIR" ]; then
  RUN_DIR="$HOME/04.ERP-development/52.master-data/test/900.meta/$(date '+%Y%m%d_%H%M%S')_ui_acceptance_expanded_no_db_direct"
fi

BASE="$HOME/04.ERP-development/52.master-data"
SERVER="$BASE/presentation/server/master-data-ui-static-server.mjs"
HTML="$BASE/presentation/static/index.html"
CSS="$BASE/presentation/static/styles.css"
JS="$BASE/presentation/static/master-data-ui.js"
COMMONOS_TEST="$BASE/_commonos/test/ui-contract-test.mjs"
CENTERED_TEST="$BASE/test/ui-centered-test-no-db.sh"

PORT="${ERP_52_MASTER_DATA_UI_ACCEPT_PORT:-8901}"
BASE_URL="http://127.0.0.1:$PORT"

mkdir -p "$RUN_DIR"

TEST_LOG="$RUN_DIR/ui_acceptance_expanded_no_db.log"
SERVER_LOG="$RUN_DIR/ui_acceptance_server.log"
HTML_OUT="$RUN_DIR/index.html"
CSS_OUT="$RUN_DIR/styles.css"
JS_OUT="$RUN_DIR/master-data-ui.js"
CENTERED_RUN="$RUN_DIR/ui_centered_subtest"

: > "$TEST_LOG"

fail(){
  echo "FAIL: $1" >> "$TEST_LOG"
  [ -n "${SERVER_PID:-}" ] && kill "$SERVER_PID" >/dev/null 2>&1 || true
  exit 1
}

pass(){
  echo "PASS: $1" >> "$TEST_LOG"
}

[ -f "$SERVER" ] || fail "server missing"
[ -f "$HTML" ] || fail "html missing"
[ -f "$CSS" ] || fail "css missing"
[ -f "$JS" ] || fail "js missing"
[ -f "$COMMONOS_TEST" ] || fail "commonos test missing"
[ -f "$CENTERED_TEST" ] || fail "centered test missing"

grep -v '^import ' "$JS" > "$RUN_DIR/master-data-ui.syntax-check.mjs"
node --check "$RUN_DIR/master-data-ui.syntax-check.mjs" >> "$TEST_LOG" 2>&1 || fail "browser UI JS syntax check failed"
pass "browser UI JS syntax check"

node "$COMMONOS_TEST" >> "$TEST_LOG" 2>&1 || fail "CommonOS UI contract test failed"
pass "CommonOS UI contract test"

ERP_52_MASTER_DATA_UI_PORT="$PORT" node "$SERVER" > "$SERVER_LOG" 2>&1 &
SERVER_PID="$!"

i=0
while [ "$i" -lt 40 ]; do
  if curl -fsS "$BASE_URL/health" >/dev/null 2>&1; then
    break
  fi
  i=$((i+1))
  sleep 0.25
done

curl -fsS "$BASE_URL/health" >/dev/null 2>&1 || fail "UI server did not become ready"
pass "UI server health"

curl -fsS "$BASE_URL/" > "$HTML_OUT" || fail "index fetch failed"
curl -fsS "$BASE_URL/static/styles.css" > "$CSS_OUT" || fail "css fetch failed"
curl -fsS "$BASE_URL/static/master-data-ui.js" > "$JS_OUT" || fail "js fetch failed"

pass "static files fetched"

check_any_marker(){
  label="$1"
  file="$2"
  shift 2
  for marker in "$@"; do
    if grep -qi "$marker" "$file"; then
      pass "$label marker found: $marker"
      return 0
    fi
  done
  fail "$label marker missing"
}

check_any_marker "search" "$HTML_OUT" "search" "検索"
check_any_marker "domain filter" "$HTML_OUT" "domain" "master" "マスタ"
check_any_marker "detail" "$HTML_OUT" "detail" "lineage" "詳細"
check_any_marker "publication" "$HTML_OUT" "publication" "acknowledgement" "公開" "承認"
check_any_marker "validation" "$HTML_OUT" "validation" "result" "検証"
check_any_marker "commonos" "$HTML_OUT" "CommonOS" "_commonos"

check_any_marker "js result code" "$JS_OUT" "UI_DRAFT_PAYLOAD_PREVIEW_VALID"
check_any_marker "js no-db boundary" "$JS_OUT" "Database connection disabled"
check_any_marker "js no-mutation boundary" "$JS_OUT" "Database mutation disabled"
check_any_marker "js source extension boundary" "$JS_OUT" "source extension only"

if grep -R -Eiq "DATABASE_URL|psql|insert into|delete from|create table|alter table|drop table|truncate" \
  "$BASE/presentation" "$BASE/_commonos" 2>/dev/null
then
  fail "DB/write term detected in UI/CommonOS source"
else
  pass "UI/CommonOS DB/write boundary scan clean"
fi

ERP_52_MASTER_DATA_UI_PORT="$((PORT+1))" "$CENTERED_TEST" "$CENTERED_RUN" >> "$TEST_LOG" 2>&1 || fail "existing UI-centered test failed"

if grep -q "PASS_UI_CENTERED_NO_DB_R2" "$CENTERED_RUN/ui_test.log" 2>/dev/null; then
  pass "existing UI-centered PASS marker found"
else
  fail "existing UI-centered PASS marker missing"
fi

kill "$SERVER_PID" >/dev/null 2>&1 || true

echo "PASS_UI_ACCEPTANCE_EXPANDED_NO_DB" >> "$TEST_LOG"
echo "FINAL_RESULT=PASS_UI_ACCEPTANCE_EXPANDED_NO_DB" >> "$TEST_LOG"
echo "DB_APPLY_STATUS=STOPPED" >> "$TEST_LOG"
echo "DDL_APPLY=NO" >> "$TEST_LOG"
echo "RLS_APPLY=NO" >> "$TEST_LOG"
echo "DB_CONNECTION=NO" >> "$TEST_LOG"
echo "DB_MUTATION=NO" >> "$TEST_LOG"
echo "PSQL_EXECUTED=NO" >> "$TEST_LOG"
