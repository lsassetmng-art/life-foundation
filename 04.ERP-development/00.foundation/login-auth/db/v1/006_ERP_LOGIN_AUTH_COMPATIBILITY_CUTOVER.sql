-- 006_ERP_LOGIN_AUTH_COMPATIBILITY_CUTOVER.sql
-- Canonical: afcb1f5e3a02b4363d2d8e13a18ba2d8f8b5d691
-- Compile source pack SHA256: 8bbed17f81532295d02c8753c8a828ff484f33fa426b85be643fc89e670e1555
-- Generated for review/application under explicit DB GO only.
-- Additive compatibility-first; no legacy destructive drop unless explicitly defined.

BEGIN;

DO $$
BEGIN
  IF pg_catalog.to_regnamespace('integration') IS NULL THEN
    RAISE EXCEPTION 'integration schema is required for compatibility cutover';
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION integration.my_company_id()
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT security.current_company_id();
$$;

DO $$
DECLARE
  v_def text;
BEGIN
  SELECT pg_catalog.pg_get_functiondef(p.oid)
    INTO v_def
  FROM pg_catalog.pg_proc AS p
  JOIN pg_catalog.pg_namespace AS n
    ON n.oid = p.pronamespace
  WHERE n.nspname = 'integration'
    AND p.proname = 'my_company_id'
    AND pg_catalog.pg_get_function_identity_arguments(p.oid) = '';

  IF v_def IS NULL THEN
    RAISE EXCEPTION 'integration.my_company_id() replacement was not created';
  END IF;

  IF v_def ILIKE '%core.company_users%'
     OR v_def ILIKE '%auth.uid%'
     OR v_def ~* '\mLIMIT\M[[:space:]]+1' THEN
    RAISE EXCEPTION 'integration.my_company_id() retains prohibited legacy authority logic';
  END IF;

  IF v_def NOT ILIKE '%security.current_company_id()%' THEN
    RAISE EXCEPTION 'integration.my_company_id() does not delegate to security.current_company_id()';
  END IF;
END;
$$;

COMMIT;
