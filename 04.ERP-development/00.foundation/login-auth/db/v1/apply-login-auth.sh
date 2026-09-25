#!/data/data/com.termux/files/usr/bin/bash
# apply-login-auth.sh
# Canonical: afcb1f5e3a02b4363d2d8e13a18ba2d8f8b5d691
# Compile source pack SHA256: 8bbed17f81532295d02c8753c8a828ff484f33fa426b85be643fc89e670e1555
# Generated for review/application under explicit DB GO only.
# Additive compatibility-first; no automatic retry.

set -eu

: "${DATABASE_URL:?DATABASE_URL is required}"
: "${ERP_LOGIN_AUTH_DB_APPLY_GO:=}"

if [ "$ERP_LOGIN_AUTH_DB_APPLY_GO" != "YES" ]; then
  echo "RESULT=HOLD"
  echo "REASON=EXPLICIT_DB_APPLY_GO_REQUIRED"
  echo "REQUIRED_ENV=ERP_LOGIN_AUTH_DB_APPLY_GO=YES"
  exit 2
fi

for cmd in psql sha256sum awk date mkdir dirname; do
  command -v "$cmd" >/dev/null 2>&1 || {
    echo "RESULT=HOLD"
    echo "MISSING_COMMAND=$cmd"
    exit 1
  }
done

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
LOG_ROOT=${ERP_LOGIN_AUTH_APPLY_LOG_ROOT:-/data/data/com.termux/files/home/storage/downloads/ERP_logs}
TS=$(date '+%Y%m%d_%H%M%S')
OUT="$LOG_ROOT/${TS}_erp_login_auth_db_apply"
mkdir -p "$OUT"

check_file() {
  name=$1
  expected=$2
  path="$SCRIPT_DIR/$name"

  [ -f "$path" ] || {
    echo "RESULT=HOLD"
    echo "MISSING_FILE=$path"
    exit 1
  }

  actual=$(sha256sum "$path" | awk '{print $1}')
  [ "$actual" = "$expected" ] || {
    echo "RESULT=HOLD"
    echo "HASH_MISMATCH=$name"
    echo "EXPECTED=$expected"
    echo "ACTUAL=$actual"
    exit 1
  }
}

check_file "001_ERP_LOGIN_AUTH_SECURITY_SCHEMA_TABLES.sql" "179858977cc7c6d6642acb69632404ff26ef05798e740310da870336a7269312"
check_file "002_ERP_LOGIN_AUTH_INDEXES_CONSTRAINTS.sql" "439d59005d2e20a9a687a10f3fdf708940962ecbfeabdd21c6044ce022444e25"
check_file "003_ERP_LOGIN_AUTH_FUNCTIONS_TRIGGERS.sql" "eeca0fc3f2f5fe1f5c66ff05bd43e78c70d77aab1efb76e6d23716bbb1ea191c"
check_file "004_ERP_LOGIN_AUTH_RLS_GRANTS.sql" "40636fb9b2d9f46c9a4002eea6f036217c317c5c11da4e6ed3782799384af880"
check_file "005_ERP_LOGIN_AUTH_CANONICAL_SEED.sql" "6b1a2d7f1861eba6b3555c7eb18e7161e67c512706f7a2a13d5b1962d0e9314b"
check_file "006_ERP_LOGIN_AUTH_COMPATIBILITY_CUTOVER.sql" "5a50ab08adde1cf7166ca87f263cc16608cfb16b23d3c11b92b1f6a6fd51e0d1"
check_file "007_ERP_LOGIN_AUTH_DIRECT_AUTH_UID_REMEDIATION.sql" "383baf49be9f878c5865b82bb23ee9e04dc4fcd8424f0de0dc7a630b88c7f5db"
check_file "008_ERP_LOGIN_AUTH_ACTOR_MIGRATION.sql" "40984d4a7d4cdb5f23d16ec66f774028ddc1e6628a30d7de7c3f596bf4d7d04f"
check_file "009_ERP_LOGIN_AUTH_ADOPTION_VERIFY.sql" "a60498ddd59ef6f9819893b4a0b928082159834b24be357a1ae1e8fe43b88936"

apply_one() {
  name=$1
  log="$OUT/${name%.sql}.log"

  echo "APPLY_START=$name"
  set +e
  psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -f "$SCRIPT_DIR/$name" >"$log" 2>&1
  rc=$?
  set -e

  cat "$log"

  if [ "$rc" -ne 0 ]; then
    echo "RESULT=HOLD"
    echo "FAILED_FILE=$name"
    echo "EXIT_CODE=$rc"
    echo "AUTOMATIC_RETRY=NO"
    echo "LOG_DIR=$OUT"
    exit "$rc"
  fi

  echo "APPLY_PASS=$name"
}

apply_one 001_ERP_LOGIN_AUTH_SECURITY_SCHEMA_TABLES.sql
apply_one 002_ERP_LOGIN_AUTH_INDEXES_CONSTRAINTS.sql
apply_one 003_ERP_LOGIN_AUTH_FUNCTIONS_TRIGGERS.sql
apply_one 004_ERP_LOGIN_AUTH_RLS_GRANTS.sql
apply_one 005_ERP_LOGIN_AUTH_CANONICAL_SEED.sql
apply_one 006_ERP_LOGIN_AUTH_COMPATIBILITY_CUTOVER.sql
apply_one 007_ERP_LOGIN_AUTH_DIRECT_AUTH_UID_REMEDIATION.sql
apply_one 008_ERP_LOGIN_AUTH_ACTOR_MIGRATION.sql
apply_one 009_ERP_LOGIN_AUTH_ADOPTION_VERIFY.sql

echo "RESULT=PASS"
echo "ACTION=ERP_LOGIN_AUTH_DB_APPLY"
echo "CANONICAL=afcb1f5e3a02b4363d2d8e13a18ba2d8f8b5d691"
echo "APPLIED_SQL_FILE_COUNT=9"
echo "AUTOMATIC_RETRY=NO"
echo "ADOPTION_VERIFY=PASS"
echo "LOG_DIR=$OUT"
