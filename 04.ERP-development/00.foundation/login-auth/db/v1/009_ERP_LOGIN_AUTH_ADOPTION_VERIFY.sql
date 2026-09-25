-- 009_ERP_LOGIN_AUTH_ADOPTION_VERIFY.sql
-- Canonical: afcb1f5e3a02b4363d2d8e13a18ba2d8f8b5d691
-- Compile source pack SHA256: 8bbed17f81532295d02c8753c8a828ff484f33fa426b85be643fc89e670e1555
-- Generated for review/application under explicit DB GO only.
-- Additive compatibility-first; no legacy destructive drop unless explicitly defined.

BEGIN TRANSACTION READ ONLY;

DO $$
DECLARE
  v_count integer;
  v_def text;
BEGIN
  IF pg_catalog.to_regnamespace('security') IS NULL THEN
    RAISE EXCEPTION 'security schema missing';
  END IF;

  SELECT count(*)
    INTO v_count
  FROM pg_catalog.pg_class AS c
  JOIN pg_catalog.pg_namespace AS n ON n.oid = c.relnamespace
  WHERE n.nspname = 'security'
    AND c.relkind IN ('r','p')
    AND c.relname IN (
      'login_account',
      'login_identity_binding',
      'user_provisioning_request',
      'authenticated_session',
      'company_membership',
      'login_account_preference',
      'company_auth_policy',
      'role_definition',
      'permission_definition',
      'role_permission',
      'login_account_role_assignment',
      'membership_role_assignment',
      'service_identity',
      'service_credential',
      'service_company_access',
      'service_role_assignment'
    );
  IF v_count <> 16 THEN
    RAISE EXCEPTION 'security authority table count mismatch: %', v_count;
  END IF;

  SELECT count(*)
    INTO v_count
  FROM pg_catalog.pg_class AS c
  JOIN pg_catalog.pg_namespace AS n ON n.oid = c.relnamespace
  WHERE n.nspname = 'security'
    AND c.relkind IN ('r','p');
  IF v_count <> 16 THEN
    RAISE EXCEPTION 'unexpected additional security authority table: total %', v_count;
  END IF;

  IF pg_catalog.to_regclass('security.execution_actor') IS NOT NULL THEN
    RAISE EXCEPTION 'prohibited security.execution_actor table exists';
  END IF;

  SELECT count(*)
    INTO v_count
  FROM pg_catalog.pg_class AS c
  JOIN pg_catalog.pg_namespace AS n ON n.oid = c.relnamespace
  WHERE n.nspname = 'security'
    AND c.relkind IN ('r','p')
    AND c.relrowsecurity = true;
  IF v_count <> 16 THEN
    RAISE EXCEPTION 'RLS is not enabled on all 16 security tables: %', v_count;
  END IF;

  SELECT count(*)
    INTO v_count
  FROM pg_catalog.pg_policies
  WHERE schemaname = 'security';
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'security deny-default expected zero client policies, got %', v_count;
  END IF;

  SELECT count(*)
    INTO v_count
  FROM information_schema.role_table_grants
  WHERE table_schema = 'security'
    AND grantee IN ('anon','authenticated','service_role')
    AND privilege_type IN ('SELECT','INSERT','UPDATE','DELETE','TRUNCATE','REFERENCES','TRIGGER');
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'direct client/service_role security-table grants detected: %', v_count;
  END IF;

  SELECT count(*)
    INTO v_count
  FROM pg_catalog.pg_proc AS p
  JOIN pg_catalog.pg_namespace AS n ON n.oid = p.pronamespace
  WHERE n.nspname = 'security'
    AND p.proname IN (
      'current_provider_session_reference',
      'current_aal',
      'current_login_account_id',
      'current_authenticated_session_id',
      'current_company_id',
      'has_permission'
    );
  IF v_count <> 6 THEN
    RAISE EXCEPTION 'canonical resolver function count mismatch: %', v_count;
  END IF;

  SELECT count(*)
    INTO v_count
  FROM pg_catalog.pg_proc AS p
  JOIN pg_catalog.pg_namespace AS n ON n.oid = p.pronamespace
  WHERE n.nspname = 'security'
    AND p.proname IN ('current_provider_session_reference','current_aal')
    AND p.prosecdef = false;
  IF v_count <> 2 THEN
    RAISE EXCEPTION 'claim helper SECURITY INVOKER count mismatch: %', v_count;
  END IF;

  SELECT count(*)
    INTO v_count
  FROM pg_catalog.pg_proc AS p
  JOIN pg_catalog.pg_namespace AS n ON n.oid = p.pronamespace
  WHERE n.nspname = 'security'
    AND p.proname IN (
      'current_login_account_id',
      'current_authenticated_session_id',
      'current_company_id',
      'has_permission'
    )
    AND p.prosecdef = true;
  IF v_count <> 4 THEN
    RAISE EXCEPTION 'authority helper SECURITY DEFINER count mismatch: %', v_count;
  END IF;

  IF NOT pg_catalog.has_schema_privilege('authenticated','security','USAGE')
     OR NOT pg_catalog.has_schema_privilege('service_role','security','USAGE')
     OR pg_catalog.has_schema_privilege('anon','security','USAGE') THEN
    RAISE EXCEPTION 'security schema USAGE privilege matrix mismatch';
  END IF;

  SELECT count(*)
    INTO v_count
  FROM (VALUES
    ('security.current_provider_session_reference()'),
    ('security.current_aal()'),
    ('security.current_login_account_id()'),
    ('security.current_authenticated_session_id()'),
    ('security.current_company_id()'),
    ('security.has_permission(text,text,text)')
  ) AS f(signature)
  WHERE pg_catalog.has_function_privilege('authenticated', f.signature, 'EXECUTE')
    AND pg_catalog.has_function_privilege('service_role', f.signature, 'EXECUTE')
    AND NOT pg_catalog.has_function_privilege('anon', f.signature, 'EXECUTE');
  IF v_count <> 6 THEN
    RAISE EXCEPTION 'canonical resolver EXECUTE privilege matrix mismatch: %', v_count;
  END IF;

  SELECT count(*)
    INTO v_count
  FROM pg_catalog.pg_proc AS p
  JOIN pg_catalog.pg_namespace AS n ON n.oid = p.pronamespace
  JOIN pg_catalog.pg_roles AS r ON r.oid = p.proowner
  WHERE n.nspname = 'security'
    AND p.prosecdef = true
    AND r.rolname IN ('anon','authenticated');
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'SECURITY DEFINER function owned by prohibited ordinary client role';
  END IF;

  SELECT pg_catalog.pg_get_functiondef(p.oid)
    INTO v_def
  FROM pg_catalog.pg_proc AS p
  JOIN pg_catalog.pg_namespace AS n ON n.oid = p.pronamespace
  WHERE n.nspname = 'integration'
    AND p.proname = 'my_company_id'
    AND pg_catalog.pg_get_function_identity_arguments(p.oid) = '';

  IF v_def IS NULL
     OR v_def NOT ILIKE '%security.current_company_id()%'
     OR v_def ILIKE '%core.company_users%'
     OR v_def ILIKE '%auth.uid%'
     OR v_def ~* '\mLIMIT\M[[:space:]]+1' THEN
    RAISE EXCEPTION 'integration.my_company_id() compatibility definition is not canonical';
  END IF;

  SELECT count(*)
    INTO v_count
  FROM pg_catalog.pg_policies AS p
  WHERE COALESCE(p.qual, '') || ' ' || COALESCE(p.with_check, '') ILIKE '%auth.uid()%';
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'direct auth.uid policies remain: %', v_count;
  END IF;

  SELECT count(*)
    INTO v_count
  FROM pg_catalog.pg_policies AS p
  WHERE COALESCE(p.qual, '') || ' ' || COALESCE(p.with_check, '')
        ILIKE '%integration.my_company_id%';
  IF v_count <> 179 THEN
    RAISE EXCEPTION 'integration.my_company_id policy compatibility count drift: expected 179, got %', v_count;
  END IF;

  SELECT count(*)
    INTO v_count
  FROM security.role_definition AS rd
  WHERE rd.owner_company_id IS NULL
    AND rd.role_code IN ('COMPANY_SYSTEM_ADMIN','COMPANY_ADMIN','COMPANY_STAFF')
    AND rd.role_name = rd.role_code
    AND rd.scope_type = 'company'
    AND rd.module_code IS NULL
    AND rd.role_origin = 'SYSTEM_BUILTIN'
    AND rd.status = 'ACTIVE'
    AND rd.is_reserved = true
    AND (
      (rd.role_code IN ('COMPANY_SYSTEM_ADMIN','COMPANY_ADMIN')
       AND rd.role_category = 'administrative')
      OR
      (rd.role_code = 'COMPANY_STAFF' AND rd.role_category = 'business')
    );
  IF v_count <> 3 THEN
    RAISE EXCEPTION 'canonical reserved common role rows mismatch: %', v_count;
  END IF;

  SELECT count(*)
    INTO v_count
  FROM security.permission_definition AS pd
  WHERE pd.module_code IS NULL
    AND pd.status = 'ACTIVE'
    AND (pd.resource_code,pd.action_code) IN (
      ('USER_PROVISIONING','READ'),
      ('USER_PROVISIONING','MANAGE'),
      ('COMPANY_MEMBERSHIP','READ'),
      ('COMPANY_MEMBERSHIP','MANAGE'),
      ('ROLE_DEFINITION','READ'),
      ('ROLE_DEFINITION','MANAGE'),
      ('ROLE_ASSIGNMENT','READ'),
      ('ROLE_ASSIGNMENT','MANAGE'),
      ('COMPANY_AUTH_POLICY','READ'),
      ('COMPANY_AUTH_POLICY','MANAGE'),
      ('SERVICE_ADMINISTRATION','READ'),
      ('SERVICE_ADMINISTRATION','MANAGE')
    );
  IF v_count <> 12 THEN
    RAISE EXCEPTION 'bootstrap permission count mismatch: %', v_count;
  END IF;

  SELECT count(*)
    INTO v_count
  FROM security.role_permission AS rp
  JOIN security.role_definition AS rd
    ON rd.role_definition_id = rp.role_definition_id
  JOIN security.permission_definition AS pd
    ON pd.permission_definition_id = rp.permission_definition_id
  WHERE rd.role_code IN ('COMPANY_SYSTEM_ADMIN','COMPANY_ADMIN')
    AND rd.owner_company_id IS NULL
    AND pd.module_code IS NULL
    AND rp.status = 'ACTIVE'
    AND rp.effective_to IS NULL;
  IF v_count <> 22 THEN
    RAISE EXCEPTION 'bootstrap role-permission mapping count mismatch: %', v_count;
  END IF;

  SELECT count(*)
    INTO v_count
  FROM security.role_permission AS rp
  JOIN security.role_definition AS rd
    ON rd.role_definition_id = rp.role_definition_id
  WHERE rd.role_code = 'COMPANY_STAFF'
    AND rd.owner_company_id IS NULL;
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'COMPANY_STAFF has unexpected role_permission rows: %', v_count;
  END IF;

  SELECT count(*)
    INTO v_count
  FROM information_schema.columns AS c
  JOIN (
    VALUES
      ('audit','exec_audit_event','created_by_actor_type'),
      ('media','asset','created_by_actor_type'),
      ('media','asset_link','created_by_actor_type'),
      ('ops','document_file','generated_by_actor_type'),
      ('ops','document_send_history','created_by_actor_type'),
      ('system','db_session','started_by_actor_type'),
      ('system','db_session','ended_by_actor_type'),
      ('system','exec_run_request','picked_by_actor_type'),
      ('system','operation_log','operated_by_actor_type'),
      ('core','journal_entries','created_by_actor_type'),
      ('core','status_history','changed_by_actor_type'),
      ('purchase','purchase_order_header','created_by_actor_type'),
      ('sales','billing_header','created_by_actor_type'),
      ('sales','order_header','created_by_actor_type'),
      ('sales','return_header','created_by_actor_type'),
      ('sales','sales_quotation','created_by_actor_type'),
      ('sales','shipping_header','created_by_actor_type')
  ) AS x(table_schema,table_name,column_name)
    ON x.table_schema = c.table_schema
   AND x.table_name = c.table_name
   AND x.column_name = c.column_name;
  IF v_count <> 17 THEN
    RAISE EXCEPTION 'persisted actor_type column count mismatch: %', v_count;
  END IF;

  SELECT count(*)
    INTO v_count
  FROM information_schema.columns AS c
  JOIN (
    VALUES
      ('audit','exec_audit_event','created_by_actor_type'),
      ('media','asset','created_by_actor_type'),
      ('media','asset_link','created_by_actor_type'),
      ('ops','document_file','generated_by_actor_type'),
      ('ops','document_send_history','created_by_actor_type'),
      ('system','db_session','started_by_actor_type'),
      ('system','db_session','ended_by_actor_type'),
      ('system','exec_run_request','picked_by_actor_type'),
      ('system','operation_log','operated_by_actor_type'),
      ('core','journal_entries','created_by_actor_type'),
      ('core','status_history','changed_by_actor_type'),
      ('purchase','purchase_order_header','created_by_actor_type'),
      ('sales','billing_header','created_by_actor_type'),
      ('sales','order_header','created_by_actor_type'),
      ('sales','return_header','created_by_actor_type'),
      ('sales','sales_quotation','created_by_actor_type'),
      ('sales','shipping_header','created_by_actor_type')
  ) AS x(table_schema,table_name,column_name)
    ON x.table_schema = c.table_schema
   AND x.table_name = c.table_name
   AND x.column_name = c.column_name
  WHERE c.is_nullable = 'NO';
  IF v_count <> 15 THEN
    RAISE EXCEPTION 'required persisted actor_type NOT NULL count mismatch: %', v_count;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema='system' AND table_name='db_session'
      AND column_name='ended_by_actor_type' AND is_nullable='YES'
  ) THEN
    RAISE EXCEPTION 'system.db_session.ended_by_actor_type must be OPTIONAL_EVENT nullable';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema='system' AND table_name='exec_run_request'
      AND column_name='picked_by_actor_type' AND is_nullable='YES'
  ) THEN
    RAISE EXCEPTION 'system.exec_run_request.picked_by_actor_type must be OPTIONAL_EVENT nullable';
  END IF;

  SELECT count(*)
    INTO v_count
  FROM pg_catalog.pg_constraint AS con
  WHERE con.conname IN ('fk_approver__login_account','fk_ai_task__requested_by_login','fk_exec_run_request__requested_by_login','fk_exec_command__created_by_login','fk_company_users__login_account','fk_login_history__login_account','fk_user_permissions__login_account','fk_leave_request__approved_by_login')
    AND con.contype = 'f'
    AND pg_catalog.pg_get_constraintdef(con.oid, true) ILIKE '%REFERENCES security.login_account%';
  IF v_count <> 8 THEN
    RAISE EXCEPTION 'Human Identity / Requested By Human FK cutover count mismatch: %', v_count;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_constraint AS con
    WHERE con.conname = 'audit_action_owner_id_fkey'
      AND pg_catalog.pg_get_constraintdef(con.oid, true) ILIKE '%REFERENCES core.app_user%'
  ) THEN
    RAISE EXCEPTION 'REVIEW_REQUIRED compliance.audit_action.owner_id was modified';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_constraint AS con
    WHERE con.conname = 'purchase_requisition_requester_id_fkey'
      AND pg_catalog.pg_get_constraintdef(con.oid, true) ILIKE '%REFERENCES core.app_user%'
  ) THEN
    RAISE EXCEPTION 'REVIEW_REQUIRED purchase.purchase_requisition.requester_id was modified';
  END IF;

  SELECT count(*)
    INTO v_count
  FROM information_schema.columns
  WHERE table_schema='security'
    AND table_name='service_credential'
    AND (
      column_name ILIKE '%secret%'
      OR column_name ILIKE '%password%'
      OR column_name ILIKE '%token%'
      OR column_name ILIKE '%plaintext%'
    );
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'service_credential contains prohibited secret-bearing columns';
  END IF;

  SELECT count(*)
    INTO v_count
  FROM pg_catalog.pg_trigger AS t
  JOIN pg_catalog.pg_class AS c ON c.oid=t.tgrelid
  JOIN pg_catalog.pg_namespace AS n ON n.oid=c.relnamespace
  WHERE n.nspname='security'
    AND NOT t.tgisinternal
    AND t.tgname LIKE 'trg_%__set_updated_at';
  IF v_count <> 16 THEN
    RAISE EXCEPTION 'updated_at trigger count mismatch: %', v_count;
  END IF;

  SELECT count(*)
    INTO v_count
  FROM pg_catalog.pg_trigger AS t
  JOIN pg_catalog.pg_class AS c ON c.oid=t.tgrelid
  JOIN pg_catalog.pg_namespace AS n ON n.oid=c.relnamespace
  WHERE n.nspname='security'
    AND NOT t.tgisinternal
    AND t.tgname IN (
      'ct_company_membership__no_overlap',
      'ct_role_permission__no_overlap',
      'ct_lara__no_overlap',
      'ct_mra__no_overlap',
      'ct_service_company_access__no_overlap',
      'ct_service_role_assignment__no_overlap'
    );
  IF v_count <> 6 THEN
    RAISE EXCEPTION 'temporal constraint-trigger count mismatch: %', v_count;
  END IF;

  SELECT count(*)
    INTO v_count
  FROM pg_catalog.pg_trigger AS t
  WHERE NOT t.tgisinternal
    AND t.tgname IN (
      'trg_authenticated_session__validate_company',
      'trg_lara__validate_role',
      'trg_mra__validate_role',
      'trg_sra__validate_role'
    );
  IF v_count <> 4 THEN
    RAISE EXCEPTION 'role/session validation trigger count mismatch: %', v_count;
  END IF;

  SELECT count(*)
    INTO v_count
  FROM pg_catalog.pg_trigger AS t
  WHERE NOT t.tgisinternal
    AND t.tgname IN (
      'ct_company_membership__last_admin',
      'ct_membership_role_assignment__last_admin',
      'ct_role_definition__last_admin'
    );
  IF v_count <> 3 THEN
    RAISE EXCEPTION 'last-admin constraint-trigger count mismatch: %', v_count;
  END IF;

  SELECT count(*)
    INTO v_count
  FROM pg_catalog.pg_trigger AS t
  WHERE NOT t.tgisinternal
    AND t.tgname IN (
      'trg_login_account__authz_self',
      'trg_service_identity__authz_self',
      'trg_company_membership__authz',
      'trg_lara__authz',
      'trg_mra__authz',
      'trg_role_definition__authz',
      'trg_role_permission__authz',
      'trg_service_company_access__authz',
      'trg_sra__authz'
    );
  IF v_count <> 9 THEN
    RAISE EXCEPTION 'authorization-version trigger count mismatch: %', v_count;
  END IF;
END;
$$;

SELECT
  16 AS security_authority_table_count,
  16 AS security_rls_enabled_count,
  0 AS security_client_policy_count,
  0 AS direct_auth_uid_policy_count,
  179 AS integration_my_company_id_policy_count,
  3 AS canonical_reserved_common_role_count,
  12 AS canonical_permission_seed_count,
  22 AS canonical_role_permission_seed_count,
  17 AS persisted_execution_actor_group_count,
  15 AS required_execution_actor_group_count,
  2 AS optional_event_execution_actor_group_count,
  'UNDECIDED'::text AS service_credential_secret_store,
  'REVIEW_REQUIRED'::text AS compliance_audit_action_owner_id,
  'REVIEW_REQUIRED'::text AS purchase_requisition_requester_id,
  'PASS'::text AS adoption_verify_result;

ROLLBACK;
