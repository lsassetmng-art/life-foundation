-- 005_ERP_LOGIN_AUTH_CANONICAL_SEED.sql
-- Canonical: afcb1f5e3a02b4363d2d8e13a18ba2d8f8b5d691
-- Compile source pack SHA256: 8bbed17f81532295d02c8753c8a828ff484f33fa426b85be643fc89e670e1555
-- Generated for review/application under explicit DB GO only.
-- Additive compatibility-first; no legacy destructive drop unless explicitly defined.

BEGIN;

DO $$
DECLARE
  r record;
  v_role_id uuid;
BEGIN
  FOR r IN
    SELECT *
    FROM (VALUES
      ('COMPANY_SYSTEM_ADMIN'::text, 'COMPANY_SYSTEM_ADMIN'::text, 'company'::text, 'administrative'::text),
      ('COMPANY_ADMIN'::text,        'COMPANY_ADMIN'::text,        'company'::text, 'administrative'::text),
      ('COMPANY_STAFF'::text,        'COMPANY_STAFF'::text,        'company'::text, 'business'::text)
    ) AS v(role_code, role_name, scope_type, role_category)
  LOOP
    v_role_id := NULL;

    SELECT rd.role_definition_id
      INTO v_role_id
    FROM security.role_definition AS rd
    WHERE rd.owner_company_id IS NULL
      AND rd.role_code = r.role_code;

    IF v_role_id IS NULL THEN
      INSERT INTO security.role_definition (
        role_code,
        role_name,
        scope_type,
        role_category,
        module_code,
        role_origin,
        owner_company_id,
        status,
        is_reserved
      )
      VALUES (
        r.role_code,
        r.role_name,
        r.scope_type,
        r.role_category,
        NULL,
        'SYSTEM_BUILTIN',
        NULL,
        'ACTIVE',
        true
      );
    ELSE
      IF NOT EXISTS (
        SELECT 1
        FROM security.role_definition AS rd
        WHERE rd.role_definition_id = v_role_id
          AND rd.role_name = r.role_name
          AND rd.scope_type = r.scope_type
          AND rd.role_category = r.role_category
          AND rd.module_code IS NULL
          AND rd.role_origin = 'SYSTEM_BUILTIN'
          AND rd.owner_company_id IS NULL
          AND rd.status = 'ACTIVE'
          AND rd.is_reserved = true
      ) THEN
        RAISE EXCEPTION 'canonical bootstrap role conflicts with existing row: %', r.role_code;
      END IF;
    END IF;
  END LOOP;
END;
$$;

DO $$
DECLARE
  r record;
  v_permission_id uuid;
BEGIN
  FOR r IN
    SELECT *
    FROM (VALUES
      ('USER_PROVISIONING'::text,      'READ'::text,   'Read company user provisioning state'::text),
      ('USER_PROVISIONING'::text,      'MANAGE'::text, 'Manage company application and invitation provisioning'::text),
      ('COMPANY_MEMBERSHIP'::text,     'READ'::text,   'Read company membership state'::text),
      ('COMPANY_MEMBERSHIP'::text,     'MANAGE'::text, 'Manage membership in the current company'::text),
      ('ROLE_DEFINITION'::text,        'READ'::text,   'Read effective and available role definitions'::text),
      ('ROLE_DEFINITION'::text,        'MANAGE'::text, 'Manage permitted Company Custom Role definitions'::text),
      ('ROLE_ASSIGNMENT'::text,        'READ'::text,   'Read company role assignments'::text),
      ('ROLE_ASSIGNMENT'::text,        'MANAGE'::text, 'Manage permitted company role assignments'::text),
      ('COMPANY_AUTH_POLICY'::text,    'READ'::text,   'Read company authentication policy'::text),
      ('COMPANY_AUTH_POLICY'::text,    'MANAGE'::text, 'Manage company authentication policy'::text),
      ('SERVICE_ADMINISTRATION'::text, 'READ'::text,   'Read company-scoped Service Identity administration state'::text),
      ('SERVICE_ADMINISTRATION'::text, 'MANAGE'::text, 'Manage company-scoped Service Identity administration'::text)
    ) AS v(resource_code, action_code, description)
  LOOP
    v_permission_id := NULL;

    SELECT pd.permission_definition_id
      INTO v_permission_id
    FROM security.permission_definition AS pd
    WHERE pd.module_code IS NULL
      AND pd.resource_code = r.resource_code
      AND pd.action_code = r.action_code;

    IF v_permission_id IS NULL THEN
      INSERT INTO security.permission_definition (
        module_code,
        resource_code,
        action_code,
        description,
        status
      )
      VALUES (
        NULL,
        r.resource_code,
        r.action_code,
        r.description,
        'ACTIVE'
      );
    ELSE
      IF NOT EXISTS (
        SELECT 1
        FROM security.permission_definition AS pd
        WHERE pd.permission_definition_id = v_permission_id
          AND pd.module_code IS NULL
          AND pd.resource_code = r.resource_code
          AND pd.action_code = r.action_code
          AND pd.description = r.description
          AND pd.status = 'ACTIVE'
      ) THEN
        RAISE EXCEPTION 'canonical bootstrap permission conflicts with existing row: %/%',
          r.resource_code, r.action_code;
      END IF;
    END IF;
  END LOOP;
END;
$$;

DO $$
DECLARE
  r record;
  v_role_id uuid;
  v_permission_id uuid;
  v_existing_count integer;
BEGIN
  FOR r IN
    SELECT *
    FROM (VALUES
      ('COMPANY_SYSTEM_ADMIN'::text,'USER_PROVISIONING'::text,'READ'::text),
      ('COMPANY_SYSTEM_ADMIN'::text,'USER_PROVISIONING'::text,'MANAGE'::text),
      ('COMPANY_SYSTEM_ADMIN'::text,'COMPANY_MEMBERSHIP'::text,'READ'::text),
      ('COMPANY_SYSTEM_ADMIN'::text,'COMPANY_MEMBERSHIP'::text,'MANAGE'::text),
      ('COMPANY_SYSTEM_ADMIN'::text,'ROLE_DEFINITION'::text,'READ'::text),
      ('COMPANY_SYSTEM_ADMIN'::text,'ROLE_DEFINITION'::text,'MANAGE'::text),
      ('COMPANY_SYSTEM_ADMIN'::text,'ROLE_ASSIGNMENT'::text,'READ'::text),
      ('COMPANY_SYSTEM_ADMIN'::text,'ROLE_ASSIGNMENT'::text,'MANAGE'::text),
      ('COMPANY_SYSTEM_ADMIN'::text,'COMPANY_AUTH_POLICY'::text,'READ'::text),
      ('COMPANY_SYSTEM_ADMIN'::text,'COMPANY_AUTH_POLICY'::text,'MANAGE'::text),
      ('COMPANY_SYSTEM_ADMIN'::text,'SERVICE_ADMINISTRATION'::text,'READ'::text),
      ('COMPANY_SYSTEM_ADMIN'::text,'SERVICE_ADMINISTRATION'::text,'MANAGE'::text),

      ('COMPANY_ADMIN'::text,'USER_PROVISIONING'::text,'READ'::text),
      ('COMPANY_ADMIN'::text,'USER_PROVISIONING'::text,'MANAGE'::text),
      ('COMPANY_ADMIN'::text,'COMPANY_MEMBERSHIP'::text,'READ'::text),
      ('COMPANY_ADMIN'::text,'COMPANY_MEMBERSHIP'::text,'MANAGE'::text),
      ('COMPANY_ADMIN'::text,'ROLE_DEFINITION'::text,'READ'::text),
      ('COMPANY_ADMIN'::text,'ROLE_DEFINITION'::text,'MANAGE'::text),
      ('COMPANY_ADMIN'::text,'ROLE_ASSIGNMENT'::text,'READ'::text),
      ('COMPANY_ADMIN'::text,'ROLE_ASSIGNMENT'::text,'MANAGE'::text),
      ('COMPANY_ADMIN'::text,'COMPANY_AUTH_POLICY'::text,'READ'::text),
      ('COMPANY_ADMIN'::text,'SERVICE_ADMINISTRATION'::text,'READ'::text)
    ) AS v(role_code, resource_code, action_code)
  LOOP
    SELECT rd.role_definition_id
      INTO STRICT v_role_id
    FROM security.role_definition AS rd
    WHERE rd.owner_company_id IS NULL
      AND rd.role_code = r.role_code;

    SELECT pd.permission_definition_id
      INTO STRICT v_permission_id
    FROM security.permission_definition AS pd
    WHERE pd.module_code IS NULL
      AND pd.resource_code = r.resource_code
      AND pd.action_code = r.action_code;

    SELECT count(*)
      INTO v_existing_count
    FROM security.role_permission AS rp
    WHERE rp.role_definition_id = v_role_id
      AND rp.permission_definition_id = v_permission_id;

    IF v_existing_count = 0 THEN
      INSERT INTO security.role_permission (
        role_definition_id,
        permission_definition_id,
        status,
        effective_to,
        granted_by_login_account_id
      )
      VALUES (
        v_role_id,
        v_permission_id,
        'ACTIVE',
        NULL,
        NULL
      );
    ELSIF v_existing_count = 1 THEN
      IF NOT EXISTS (
        SELECT 1
        FROM security.role_permission AS rp
        WHERE rp.role_definition_id = v_role_id
          AND rp.permission_definition_id = v_permission_id
          AND rp.status = 'ACTIVE'
          AND rp.effective_to IS NULL
          AND rp.granted_by_login_account_id IS NULL
      ) THEN
        RAISE EXCEPTION 'canonical role-permission mapping conflicts: % %/%',
          r.role_code, r.resource_code, r.action_code;
      END IF;
    ELSE
      RAISE EXCEPTION 'multiple canonical role-permission rows conflict: % %/%',
        r.role_code, r.resource_code, r.action_code;
    END IF;
  END LOOP;
END;
$$;

DO $$
DECLARE
  v_count integer;
BEGIN
  SELECT count(*) INTO v_count
  FROM security.role_definition
  WHERE owner_company_id IS NULL
    AND role_code IN ('COMPANY_SYSTEM_ADMIN','COMPANY_ADMIN','COMPANY_STAFF')
    AND role_origin = 'SYSTEM_BUILTIN'
    AND scope_type = 'company'
    AND status = 'ACTIVE'
    AND is_reserved = true;
  IF v_count <> 3 THEN
    RAISE EXCEPTION 'canonical bootstrap role acceptance failed: expected 3, got %', v_count;
  END IF;

  SELECT count(*) INTO v_count
  FROM security.permission_definition
  WHERE module_code IS NULL
    AND status = 'ACTIVE'
    AND (resource_code, action_code) IN (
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
    RAISE EXCEPTION 'canonical bootstrap permission acceptance failed: expected 12, got %', v_count;
  END IF;

  SELECT count(*) INTO v_count
  FROM security.role_permission AS rp
  JOIN security.role_definition AS rd
    ON rd.role_definition_id = rp.role_definition_id
  JOIN security.permission_definition AS pd
    ON pd.permission_definition_id = rp.permission_definition_id
  WHERE rd.role_code = 'COMPANY_SYSTEM_ADMIN'
    AND rd.owner_company_id IS NULL
    AND pd.module_code IS NULL
    AND rp.status = 'ACTIVE'
    AND rp.effective_to IS NULL;
  IF v_count <> 12 THEN
    RAISE EXCEPTION 'COMPANY_SYSTEM_ADMIN bootstrap mapping count failed: expected 12, got %', v_count;
  END IF;

  SELECT count(*) INTO v_count
  FROM security.role_permission AS rp
  JOIN security.role_definition AS rd
    ON rd.role_definition_id = rp.role_definition_id
  JOIN security.permission_definition AS pd
    ON pd.permission_definition_id = rp.permission_definition_id
  WHERE rd.role_code = 'COMPANY_ADMIN'
    AND rd.owner_company_id IS NULL
    AND pd.module_code IS NULL
    AND rp.status = 'ACTIVE'
    AND rp.effective_to IS NULL;
  IF v_count <> 10 THEN
    RAISE EXCEPTION 'COMPANY_ADMIN bootstrap mapping count failed: expected 10, got %', v_count;
  END IF;

  SELECT count(*) INTO v_count
  FROM security.role_permission AS rp
  JOIN security.role_definition AS rd
    ON rd.role_definition_id = rp.role_definition_id
  WHERE rd.role_code = 'COMPANY_STAFF'
    AND rd.owner_company_id IS NULL;
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'COMPANY_STAFF must have zero bootstrap role_permission rows';
  END IF;
END;
$$;

COMMIT;
