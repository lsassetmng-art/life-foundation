-- 003_ERP_LOGIN_AUTH_FUNCTIONS_TRIGGERS.sql
-- Canonical: afcb1f5e3a02b4363d2d8e13a18ba2d8f8b5d691
-- Compile source pack SHA256: 8bbed17f81532295d02c8753c8a828ff484f33fa426b85be643fc89e670e1555
-- Generated for review/application under explicit DB GO only.
-- Additive compatibility-first; no legacy destructive drop unless explicitly defined.

BEGIN;

-- ---------------------------------------------------------------------
-- Claim-only helpers
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION security.current_provider_session_reference()
RETURNS text
LANGUAGE sql
STABLE
SECURITY INVOKER
AS $$
  SELECT NULLIF(auth.jwt() ->> 'session_id', '');
$$;

CREATE OR REPLACE FUNCTION security.current_aal()
RETURNS text
LANGUAGE sql
STABLE
SECURITY INVOKER
AS $$
  SELECT NULLIF(auth.jwt() ->> 'aal', '');
$$;

-- ---------------------------------------------------------------------
-- Authority-reading helpers
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION security.current_login_account_id()
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT la.login_account_id
  FROM security.login_identity_binding AS lib
  JOIN security.login_account AS la
    ON la.login_account_id = lib.login_account_id
  WHERE lib.authentication_provider_code = 'SUPABASE_AUTH'
    AND lib.authentication_subject_reference = auth.uid()::text
    AND lib.binding_status = 'ACTIVE'
    AND la.status = 'ACTIVE';
$$;

CREATE OR REPLACE FUNCTION security.current_authenticated_session_id()
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT s.authenticated_session_id
  FROM security.authenticated_session AS s
  JOIN security.login_account AS la
    ON la.login_account_id = s.login_account_id
  WHERE s.login_account_id = security.current_login_account_id()
    AND s.authentication_provider_code = 'SUPABASE_AUTH'
    AND s.provider_session_reference = security.current_provider_session_reference()
    AND s.status = 'ACTIVE'
    AND s.expires_at > pg_catalog.now()
    AND s.authorization_version = la.authorization_version
    AND la.status = 'ACTIVE';
$$;

CREATE OR REPLACE FUNCTION security.current_company_id()
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT s.selected_company_id
  FROM security.authenticated_session AS s
  JOIN security.company_membership AS cm
    ON cm.company_id = s.selected_company_id
   AND cm.login_account_id = s.login_account_id
  LEFT JOIN security.company_auth_policy AS cap
    ON cap.company_id = s.selected_company_id
   AND cap.status = 'ACTIVE'
  WHERE s.authenticated_session_id = security.current_authenticated_session_id()
    AND s.selected_company_id IS NOT NULL
    AND cm.status = 'ACTIVE'
    AND cm.effective_from <= pg_catalog.now()
    AND (cm.effective_to IS NULL OR pg_catalog.now() < cm.effective_to)
    AND (
      CASE COALESCE(cap.required_aal, 'aal1')
        WHEN 'aal2' THEN security.current_aal() = 'aal2'
        ELSE security.current_aal() IN ('aal1','aal2')
      END
    );
$$;

CREATE OR REPLACE FUNCTION security.has_permission(
  p_module_code text,
  p_resource_code text,
  p_action_code text
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT COALESCE(EXISTS (
    SELECT 1
    FROM security.permission_definition AS pd
    JOIN security.role_permission AS rp
      ON rp.permission_definition_id = pd.permission_definition_id
    JOIN security.role_definition AS rd
      ON rd.role_definition_id = rp.role_definition_id
    WHERE pd.status = 'ACTIVE'
      AND rd.status = 'ACTIVE'
      AND rp.status = 'ACTIVE'
      AND rp.effective_from <= pg_catalog.now()
      AND (rp.effective_to IS NULL OR pg_catalog.now() < rp.effective_to)
      AND (
        (p_module_code IS NULL AND pd.module_code IS NULL)
        OR pd.module_code = p_module_code
      )
      AND pd.resource_code = p_resource_code
      AND pd.action_code = p_action_code
      AND (
        EXISTS (
          SELECT 1
          FROM security.login_account_role_assignment AS lara
          WHERE lara.login_account_id = security.current_login_account_id()
            AND lara.role_definition_id = rd.role_definition_id
            AND rd.scope_type = 'system'
            AND rd.role_category <> 'service'
            AND lara.status = 'ACTIVE'
            AND lara.effective_from <= pg_catalog.now()
            AND (lara.effective_to IS NULL OR pg_catalog.now() < lara.effective_to)
        )
        OR
        EXISTS (
          SELECT 1
          FROM security.company_membership AS cm
          JOIN security.membership_role_assignment AS mra
            ON mra.company_membership_id = cm.company_membership_id
          WHERE cm.login_account_id = security.current_login_account_id()
            AND cm.company_id = security.current_company_id()
            AND cm.status = 'ACTIVE'
            AND cm.effective_from <= pg_catalog.now()
            AND (cm.effective_to IS NULL OR pg_catalog.now() < cm.effective_to)
            AND mra.role_definition_id = rd.role_definition_id
            AND rd.scope_type = 'company'
            AND rd.role_category <> 'service'
            AND mra.status = 'ACTIVE'
            AND mra.effective_from <= pg_catalog.now()
            AND (mra.effective_to IS NULL OR pg_catalog.now() < mra.effective_to)
        )
      )
  ), false);
$$;

-- ---------------------------------------------------------------------
-- Generic updated_at / own authorization version
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION security.fn_set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  NEW.updated_at := pg_catalog.now();
  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION security.fn_bump_own_authorization_version()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NEW.authorization_version < OLD.authorization_version THEN
    RAISE EXCEPTION 'authorization_version decrement is prohibited';
  END IF;

  IF NEW.status IS DISTINCT FROM OLD.status THEN
    NEW.authorization_version := OLD.authorization_version + 1;
  END IF;

  RETURN NEW;
END;
$$;

-- ---------------------------------------------------------------------
-- Temporal overlap guards
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION security.fn_guard_company_membership_overlap()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtext('security.company_membership'),
    pg_catalog.hashtext(NEW.company_id::text || ':' || NEW.login_account_id::text)
  );

  IF EXISTS (
    SELECT 1
    FROM security.company_membership AS x
    WHERE x.company_id = NEW.company_id
      AND x.login_account_id = NEW.login_account_id
      AND x.company_membership_id <> NEW.company_membership_id
      AND (x.effective_to IS NULL OR x.effective_to > NEW.effective_from)
      AND (NEW.effective_to IS NULL OR NEW.effective_to > x.effective_from)
  ) THEN
    RAISE EXCEPTION 'company_membership effective period overlaps an existing membership';
  END IF;

  RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION security.fn_guard_role_permission_overlap()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtext('security.role_permission'),
    pg_catalog.hashtext(NEW.role_definition_id::text || ':' || NEW.permission_definition_id::text)
  );

  IF EXISTS (
    SELECT 1
    FROM security.role_permission AS x
    WHERE x.role_definition_id = NEW.role_definition_id
      AND x.permission_definition_id = NEW.permission_definition_id
      AND x.role_permission_id <> NEW.role_permission_id
      AND (x.effective_to IS NULL OR x.effective_to > NEW.effective_from)
      AND (NEW.effective_to IS NULL OR NEW.effective_to > x.effective_from)
  ) THEN
    RAISE EXCEPTION 'role_permission effective period overlaps an existing mapping';
  END IF;

  RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION security.fn_guard_login_account_role_overlap()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtext('security.login_account_role_assignment'),
    pg_catalog.hashtext(NEW.login_account_id::text || ':' || NEW.role_definition_id::text)
  );

  IF EXISTS (
    SELECT 1
    FROM security.login_account_role_assignment AS x
    WHERE x.login_account_id = NEW.login_account_id
      AND x.role_definition_id = NEW.role_definition_id
      AND x.login_account_role_assignment_id <> NEW.login_account_role_assignment_id
      AND (x.effective_to IS NULL OR x.effective_to > NEW.effective_from)
      AND (NEW.effective_to IS NULL OR NEW.effective_to > x.effective_from)
  ) THEN
    RAISE EXCEPTION 'login_account_role_assignment effective period overlaps an existing assignment';
  END IF;

  RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION security.fn_guard_membership_role_overlap()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtext('security.membership_role_assignment'),
    pg_catalog.hashtext(NEW.company_membership_id::text || ':' || NEW.role_definition_id::text)
  );

  IF EXISTS (
    SELECT 1
    FROM security.membership_role_assignment AS x
    WHERE x.company_membership_id = NEW.company_membership_id
      AND x.role_definition_id = NEW.role_definition_id
      AND x.membership_role_assignment_id <> NEW.membership_role_assignment_id
      AND (x.effective_to IS NULL OR x.effective_to > NEW.effective_from)
      AND (NEW.effective_to IS NULL OR NEW.effective_to > x.effective_from)
  ) THEN
    RAISE EXCEPTION 'membership_role_assignment effective period overlaps an existing assignment';
  END IF;

  RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION security.fn_guard_service_company_access_overlap()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtext('security.service_company_access'),
    pg_catalog.hashtext(NEW.service_identity_id::text || ':' || NEW.company_id::text)
  );

  IF EXISTS (
    SELECT 1
    FROM security.service_company_access AS x
    WHERE x.service_identity_id = NEW.service_identity_id
      AND x.company_id = NEW.company_id
      AND x.service_company_access_id <> NEW.service_company_access_id
      AND (x.effective_to IS NULL OR x.effective_to > NEW.effective_from)
      AND (NEW.effective_to IS NULL OR NEW.effective_to > x.effective_from)
  ) THEN
    RAISE EXCEPTION 'service_company_access effective period overlaps an existing access row';
  END IF;

  RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION security.fn_guard_service_role_overlap()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_company_id uuid;
BEGIN
  IF NEW.service_company_access_id IS NOT NULL THEN
    SELECT sca.company_id
      INTO v_company_id
    FROM security.service_company_access AS sca
    WHERE sca.service_company_access_id = NEW.service_company_access_id;
  END IF;

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtext('security.service_role_assignment'),
    pg_catalog.hashtext(
      NEW.service_identity_id::text || ':' ||
      COALESCE(v_company_id::text, 'SYSTEM') || ':' ||
      NEW.role_definition_id::text
    )
  );

  IF EXISTS (
    SELECT 1
    FROM security.service_role_assignment AS x
    LEFT JOIN security.service_company_access AS xsca
      ON xsca.service_company_access_id = x.service_company_access_id
    WHERE x.service_identity_id = NEW.service_identity_id
      AND x.role_definition_id = NEW.role_definition_id
      AND x.service_role_assignment_id <> NEW.service_role_assignment_id
      AND xsca.company_id IS NOT DISTINCT FROM v_company_id
      AND (x.effective_to IS NULL OR x.effective_to > NEW.effective_from)
      AND (NEW.effective_to IS NULL OR NEW.effective_to > x.effective_from)
  ) THEN
    RAISE EXCEPTION 'service_role_assignment effective period overlaps an existing service/company/role context';
  END IF;

  RETURN NULL;
END;
$$;

-- ---------------------------------------------------------------------
-- Role/session validation
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION security.fn_validate_authenticated_session_company()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NEW.selected_company_id IS NULL THEN
    RETURN NEW;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM security.company_membership AS cm
    WHERE cm.login_account_id = NEW.login_account_id
      AND cm.company_id = NEW.selected_company_id
      AND cm.status = 'ACTIVE'
      AND cm.effective_from <= pg_catalog.now()
      AND (cm.effective_to IS NULL OR pg_catalog.now() < cm.effective_to)
  ) THEN
    RAISE EXCEPTION 'selected_company_id is not backed by an effective ACTIVE membership';
  END IF;

  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION security.fn_validate_login_account_role_assignment()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_scope text;
  v_category text;
BEGIN
  SELECT rd.scope_type, rd.role_category
    INTO v_scope, v_category
  FROM security.role_definition AS rd
  WHERE rd.role_definition_id = NEW.role_definition_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'role_definition does not exist';
  END IF;

  IF v_scope <> 'system' OR v_category = 'service' THEN
    RAISE EXCEPTION 'login_account_role_assignment requires a non-service system role';
  END IF;

  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION security.fn_validate_membership_role_assignment()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_company_id uuid;
  v_scope text;
  v_category text;
  v_origin text;
  v_owner_company_id uuid;
BEGIN
  SELECT cm.company_id
    INTO v_company_id
  FROM security.company_membership AS cm
  WHERE cm.company_membership_id = NEW.company_membership_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'company_membership does not exist';
  END IF;

  SELECT rd.scope_type, rd.role_category, rd.role_origin, rd.owner_company_id
    INTO v_scope, v_category, v_origin, v_owner_company_id
  FROM security.role_definition AS rd
  WHERE rd.role_definition_id = NEW.role_definition_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'role_definition does not exist';
  END IF;

  IF v_scope <> 'company' OR v_category = 'service' THEN
    RAISE EXCEPTION 'membership_role_assignment requires a non-service company role';
  END IF;

  IF v_origin = 'COMPANY_CUSTOM' AND v_owner_company_id IS DISTINCT FROM v_company_id THEN
    RAISE EXCEPTION 'COMPANY_CUSTOM role owner company does not match membership company';
  END IF;

  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION security.fn_validate_service_role_assignment()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_scope text;
  v_category text;
  v_origin text;
  v_owner_company_id uuid;
  v_access_identity uuid;
  v_access_company uuid;
  v_access_status text;
  v_access_from timestamptz;
  v_access_to timestamptz;
BEGIN
  SELECT rd.scope_type, rd.role_category, rd.role_origin, rd.owner_company_id
    INTO v_scope, v_category, v_origin, v_owner_company_id
  FROM security.role_definition AS rd
  WHERE rd.role_definition_id = NEW.role_definition_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'role_definition does not exist';
  END IF;

  IF v_category <> 'service' THEN
    RAISE EXCEPTION 'service_role_assignment requires a service-category role';
  END IF;

  IF v_scope = 'system' THEN
    IF NEW.service_company_access_id IS NOT NULL THEN
      RAISE EXCEPTION 'system service role requires NULL service_company_access_id';
    END IF;
    RETURN NEW;
  END IF;

  IF v_scope <> 'company' OR NEW.service_company_access_id IS NULL THEN
    RAISE EXCEPTION 'company service role requires service_company_access_id';
  END IF;

  SELECT
    sca.service_identity_id,
    sca.company_id,
    sca.status,
    sca.effective_from,
    sca.effective_to
  INTO
    v_access_identity,
    v_access_company,
    v_access_status,
    v_access_from,
    v_access_to
  FROM security.service_company_access AS sca
  WHERE sca.service_company_access_id = NEW.service_company_access_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'service_company_access does not exist';
  END IF;

  IF v_access_identity <> NEW.service_identity_id THEN
    RAISE EXCEPTION 'service_company_access belongs to a different Service Identity';
  END IF;

  IF NEW.status = 'ACTIVE'
     AND (
       v_access_status <> 'ACTIVE'
       OR v_access_from > pg_catalog.now()
       OR (v_access_to IS NOT NULL AND pg_catalog.now() >= v_access_to)
     ) THEN
    RAISE EXCEPTION 'ACTIVE company service role requires matching effective ACTIVE service company access';
  END IF;

  IF v_origin = 'COMPANY_CUSTOM' AND v_owner_company_id IS DISTINCT FROM v_access_company THEN
    RAISE EXCEPTION 'COMPANY_CUSTOM service role owner company does not match service company access';
  END IF;

  RETURN NEW;
END;
$$;

-- ---------------------------------------------------------------------
-- Last active COMPANY_SYSTEM_ADMIN guard
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION security.fn_guard_last_company_system_admin()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_company_id uuid;
  v_role_code text;
  r record;
BEGIN
  IF TG_TABLE_NAME = 'company_membership' THEN
    v_company_id := OLD.company_id;

    IF OLD.status <> 'ACTIVE'
       OR OLD.effective_from > pg_catalog.now()
       OR (OLD.effective_to IS NOT NULL AND pg_catalog.now() >= OLD.effective_to)
       OR NOT EXISTS (
         SELECT 1
         FROM security.membership_role_assignment AS mra
         JOIN security.role_definition AS rd
           ON rd.role_definition_id = mra.role_definition_id
         WHERE mra.company_membership_id = OLD.company_membership_id
           AND mra.status = 'ACTIVE'
           AND mra.effective_from <= pg_catalog.now()
           AND (mra.effective_to IS NULL OR pg_catalog.now() < mra.effective_to)
           AND rd.role_code = 'COMPANY_SYSTEM_ADMIN'
           AND rd.status = 'ACTIVE'
       ) THEN
      RETURN NULL;
    END IF;

    IF NOT EXISTS (
      SELECT 1
      FROM security.company_membership AS cm
      JOIN security.membership_role_assignment AS mra
        ON mra.company_membership_id = cm.company_membership_id
      JOIN security.role_definition AS rd
        ON rd.role_definition_id = mra.role_definition_id
      WHERE cm.company_id = v_company_id
        AND cm.status = 'ACTIVE'
        AND cm.effective_from <= pg_catalog.now()
        AND (cm.effective_to IS NULL OR pg_catalog.now() < cm.effective_to)
        AND mra.status = 'ACTIVE'
        AND mra.effective_from <= pg_catalog.now()
        AND (mra.effective_to IS NULL OR pg_catalog.now() < mra.effective_to)
        AND rd.role_code = 'COMPANY_SYSTEM_ADMIN'
        AND rd.scope_type = 'company'
        AND rd.status = 'ACTIVE'
    ) THEN
      RAISE EXCEPTION 'cannot remove the final effective COMPANY_SYSTEM_ADMIN for company %', v_company_id;
    END IF;

    RETURN NULL;
  END IF;

  IF TG_TABLE_NAME = 'membership_role_assignment' THEN
    SELECT rd.role_code
      INTO v_role_code
    FROM security.role_definition AS rd
    WHERE rd.role_definition_id = OLD.role_definition_id;

    IF v_role_code IS DISTINCT FROM 'COMPANY_SYSTEM_ADMIN'
       OR OLD.status <> 'ACTIVE'
       OR OLD.effective_from > pg_catalog.now()
       OR (OLD.effective_to IS NOT NULL AND pg_catalog.now() >= OLD.effective_to) THEN
      RETURN NULL;
    END IF;

    SELECT cm.company_id
      INTO v_company_id
    FROM security.company_membership AS cm
    WHERE cm.company_membership_id = OLD.company_membership_id;

    IF v_company_id IS NULL THEN
      RETURN NULL;
    END IF;

    IF NOT EXISTS (
      SELECT 1
      FROM security.company_membership AS cm
      JOIN security.membership_role_assignment AS mra
        ON mra.company_membership_id = cm.company_membership_id
      JOIN security.role_definition AS rd
        ON rd.role_definition_id = mra.role_definition_id
      WHERE cm.company_id = v_company_id
        AND cm.status = 'ACTIVE'
        AND cm.effective_from <= pg_catalog.now()
        AND (cm.effective_to IS NULL OR pg_catalog.now() < cm.effective_to)
        AND mra.status = 'ACTIVE'
        AND mra.effective_from <= pg_catalog.now()
        AND (mra.effective_to IS NULL OR pg_catalog.now() < mra.effective_to)
        AND rd.role_code = 'COMPANY_SYSTEM_ADMIN'
        AND rd.scope_type = 'company'
        AND rd.status = 'ACTIVE'
    ) THEN
      RAISE EXCEPTION 'cannot remove the final effective COMPANY_SYSTEM_ADMIN for company %', v_company_id;
    END IF;

    RETURN NULL;
  END IF;

  IF TG_TABLE_NAME = 'role_definition' THEN
    IF OLD.role_code IS DISTINCT FROM 'COMPANY_SYSTEM_ADMIN'
       OR OLD.status <> 'ACTIVE' THEN
      RETURN NULL;
    END IF;

    FOR r IN
      SELECT DISTINCT cm.company_id
      FROM security.membership_role_assignment AS mra
      JOIN security.company_membership AS cm
        ON cm.company_membership_id = mra.company_membership_id
      WHERE mra.role_definition_id = OLD.role_definition_id
    LOOP
      IF NOT EXISTS (
        SELECT 1
        FROM security.company_membership AS cm
        JOIN security.membership_role_assignment AS mra
          ON mra.company_membership_id = cm.company_membership_id
        JOIN security.role_definition AS rd
          ON rd.role_definition_id = mra.role_definition_id
        WHERE cm.company_id = r.company_id
          AND cm.status = 'ACTIVE'
          AND cm.effective_from <= pg_catalog.now()
          AND (cm.effective_to IS NULL OR pg_catalog.now() < cm.effective_to)
          AND mra.status = 'ACTIVE'
          AND mra.effective_from <= pg_catalog.now()
          AND (mra.effective_to IS NULL OR pg_catalog.now() < mra.effective_to)
          AND rd.role_code = 'COMPANY_SYSTEM_ADMIN'
          AND rd.scope_type = 'company'
          AND rd.status = 'ACTIVE'
      ) THEN
        RAISE EXCEPTION 'cannot invalidate the final effective COMPANY_SYSTEM_ADMIN for company %', r.company_id;
      END IF;
    END LOOP;

    RETURN NULL;
  END IF;

  RAISE EXCEPTION 'unsupported trigger table for fn_guard_last_company_system_admin: %', TG_TABLE_NAME;
END;
$$;

-- ---------------------------------------------------------------------
-- Authorization-version propagation
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION security.fn_bump_human_authz_from_membership()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    UPDATE security.login_account
       SET authorization_version = authorization_version + 1
     WHERE login_account_id = NEW.login_account_id;
  ELSIF TG_OP = 'DELETE' THEN
    UPDATE security.login_account
       SET authorization_version = authorization_version + 1
     WHERE login_account_id = OLD.login_account_id;
  ELSE
    UPDATE security.login_account
       SET authorization_version = authorization_version + 1
     WHERE login_account_id IN (OLD.login_account_id, NEW.login_account_id);
  END IF;

  RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION security.fn_bump_human_authz_from_lara()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    UPDATE security.login_account
       SET authorization_version = authorization_version + 1
     WHERE login_account_id = NEW.login_account_id;
  ELSIF TG_OP = 'DELETE' THEN
    UPDATE security.login_account
       SET authorization_version = authorization_version + 1
     WHERE login_account_id = OLD.login_account_id;
  ELSE
    UPDATE security.login_account
       SET authorization_version = authorization_version + 1
     WHERE login_account_id IN (OLD.login_account_id, NEW.login_account_id);
  END IF;

  RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION security.fn_bump_human_authz_from_mra()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    UPDATE security.login_account AS la
       SET authorization_version = la.authorization_version + 1
     WHERE la.login_account_id IN (
       SELECT cm.login_account_id
       FROM security.company_membership AS cm
       WHERE cm.company_membership_id = NEW.company_membership_id
     );
  ELSIF TG_OP = 'DELETE' THEN
    UPDATE security.login_account AS la
       SET authorization_version = la.authorization_version + 1
     WHERE la.login_account_id IN (
       SELECT cm.login_account_id
       FROM security.company_membership AS cm
       WHERE cm.company_membership_id = OLD.company_membership_id
     );
  ELSE
    UPDATE security.login_account AS la
       SET authorization_version = la.authorization_version + 1
     WHERE la.login_account_id IN (
       SELECT DISTINCT cm.login_account_id
       FROM security.company_membership AS cm
       WHERE cm.company_membership_id IN (
         OLD.company_membership_id,
         NEW.company_membership_id
       )
     );
  END IF;

  RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION security.fn_bump_authz_from_role_definition()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  UPDATE security.login_account AS la
     SET authorization_version = la.authorization_version + 1
   WHERE la.login_account_id IN (
     SELECT DISTINCT lara.login_account_id
     FROM security.login_account_role_assignment AS lara
     WHERE lara.role_definition_id = NEW.role_definition_id
     UNION
     SELECT DISTINCT cm.login_account_id
     FROM security.membership_role_assignment AS mra
     JOIN security.company_membership AS cm
       ON cm.company_membership_id = mra.company_membership_id
     WHERE mra.role_definition_id = NEW.role_definition_id
   );

  UPDATE security.service_identity AS si
     SET authorization_version = si.authorization_version + 1
   WHERE si.service_identity_id IN (
     SELECT DISTINCT sra.service_identity_id
     FROM security.service_role_assignment AS sra
     WHERE sra.role_definition_id = NEW.role_definition_id
   );

  RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION security.fn_bump_authz_from_role_permission()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_roles uuid[];
BEGIN
  IF TG_OP = 'INSERT' THEN
    v_roles := ARRAY[NEW.role_definition_id];
  ELSIF TG_OP = 'DELETE' THEN
    v_roles := ARRAY[OLD.role_definition_id];
  ELSE
    v_roles := ARRAY[OLD.role_definition_id, NEW.role_definition_id];
  END IF;

  UPDATE security.login_account AS la
     SET authorization_version = la.authorization_version + 1
   WHERE la.login_account_id IN (
     SELECT DISTINCT lara.login_account_id
     FROM security.login_account_role_assignment AS lara
     WHERE lara.role_definition_id = ANY(v_roles)
     UNION
     SELECT DISTINCT cm.login_account_id
     FROM security.membership_role_assignment AS mra
     JOIN security.company_membership AS cm
       ON cm.company_membership_id = mra.company_membership_id
     WHERE mra.role_definition_id = ANY(v_roles)
   );

  UPDATE security.service_identity AS si
     SET authorization_version = si.authorization_version + 1
   WHERE si.service_identity_id IN (
     SELECT DISTINCT sra.service_identity_id
     FROM security.service_role_assignment AS sra
     WHERE sra.role_definition_id = ANY(v_roles)
   );

  RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION security.fn_bump_service_authz_from_access()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    UPDATE security.service_identity
       SET authorization_version = authorization_version + 1
     WHERE service_identity_id = NEW.service_identity_id;
  ELSIF TG_OP = 'DELETE' THEN
    UPDATE security.service_identity
       SET authorization_version = authorization_version + 1
     WHERE service_identity_id = OLD.service_identity_id;
  ELSE
    UPDATE security.service_identity
       SET authorization_version = authorization_version + 1
     WHERE service_identity_id IN (OLD.service_identity_id, NEW.service_identity_id);
  END IF;

  RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION security.fn_bump_service_authz_from_sra()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    UPDATE security.service_identity
       SET authorization_version = authorization_version + 1
     WHERE service_identity_id = NEW.service_identity_id;
  ELSIF TG_OP = 'DELETE' THEN
    UPDATE security.service_identity
       SET authorization_version = authorization_version + 1
     WHERE service_identity_id = OLD.service_identity_id;
  ELSE
    UPDATE security.service_identity
       SET authorization_version = authorization_version + 1
     WHERE service_identity_id IN (OLD.service_identity_id, NEW.service_identity_id);
  END IF;

  RETURN NULL;
END;
$$;

-- ---------------------------------------------------------------------
-- Updated-at triggers (16)
-- ---------------------------------------------------------------------

CREATE TRIGGER trg_login_account__set_updated_at
BEFORE UPDATE ON security.login_account
FOR EACH ROW EXECUTE FUNCTION security.fn_set_updated_at();

CREATE TRIGGER trg_login_identity_binding__set_updated_at
BEFORE UPDATE ON security.login_identity_binding
FOR EACH ROW EXECUTE FUNCTION security.fn_set_updated_at();

CREATE TRIGGER trg_user_provisioning_request__set_updated_at
BEFORE UPDATE ON security.user_provisioning_request
FOR EACH ROW EXECUTE FUNCTION security.fn_set_updated_at();

CREATE TRIGGER trg_authenticated_session__set_updated_at
BEFORE UPDATE ON security.authenticated_session
FOR EACH ROW EXECUTE FUNCTION security.fn_set_updated_at();

CREATE TRIGGER trg_company_membership__set_updated_at
BEFORE UPDATE ON security.company_membership
FOR EACH ROW EXECUTE FUNCTION security.fn_set_updated_at();

CREATE TRIGGER trg_login_account_preference__set_updated_at
BEFORE UPDATE ON security.login_account_preference
FOR EACH ROW EXECUTE FUNCTION security.fn_set_updated_at();

CREATE TRIGGER trg_company_auth_policy__set_updated_at
BEFORE UPDATE ON security.company_auth_policy
FOR EACH ROW EXECUTE FUNCTION security.fn_set_updated_at();

CREATE TRIGGER trg_role_definition__set_updated_at
BEFORE UPDATE ON security.role_definition
FOR EACH ROW EXECUTE FUNCTION security.fn_set_updated_at();

CREATE TRIGGER trg_permission_definition__set_updated_at
BEFORE UPDATE ON security.permission_definition
FOR EACH ROW EXECUTE FUNCTION security.fn_set_updated_at();

CREATE TRIGGER trg_role_permission__set_updated_at
BEFORE UPDATE ON security.role_permission
FOR EACH ROW EXECUTE FUNCTION security.fn_set_updated_at();

CREATE TRIGGER trg_login_account_role_assignment__set_updated_at
BEFORE UPDATE ON security.login_account_role_assignment
FOR EACH ROW EXECUTE FUNCTION security.fn_set_updated_at();

CREATE TRIGGER trg_membership_role_assignment__set_updated_at
BEFORE UPDATE ON security.membership_role_assignment
FOR EACH ROW EXECUTE FUNCTION security.fn_set_updated_at();

CREATE TRIGGER trg_service_identity__set_updated_at
BEFORE UPDATE ON security.service_identity
FOR EACH ROW EXECUTE FUNCTION security.fn_set_updated_at();

CREATE TRIGGER trg_service_credential__set_updated_at
BEFORE UPDATE ON security.service_credential
FOR EACH ROW EXECUTE FUNCTION security.fn_set_updated_at();

CREATE TRIGGER trg_service_company_access__set_updated_at
BEFORE UPDATE ON security.service_company_access
FOR EACH ROW EXECUTE FUNCTION security.fn_set_updated_at();

CREATE TRIGGER trg_service_role_assignment__set_updated_at
BEFORE UPDATE ON security.service_role_assignment
FOR EACH ROW EXECUTE FUNCTION security.fn_set_updated_at();

-- ---------------------------------------------------------------------
-- Temporal constraint triggers (6)
-- ---------------------------------------------------------------------

CREATE CONSTRAINT TRIGGER ct_company_membership__no_overlap
AFTER INSERT OR UPDATE ON security.company_membership
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION security.fn_guard_company_membership_overlap();

CREATE CONSTRAINT TRIGGER ct_role_permission__no_overlap
AFTER INSERT OR UPDATE ON security.role_permission
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION security.fn_guard_role_permission_overlap();

CREATE CONSTRAINT TRIGGER ct_lara__no_overlap
AFTER INSERT OR UPDATE ON security.login_account_role_assignment
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION security.fn_guard_login_account_role_overlap();

CREATE CONSTRAINT TRIGGER ct_mra__no_overlap
AFTER INSERT OR UPDATE ON security.membership_role_assignment
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION security.fn_guard_membership_role_overlap();

CREATE CONSTRAINT TRIGGER ct_service_company_access__no_overlap
AFTER INSERT OR UPDATE ON security.service_company_access
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION security.fn_guard_service_company_access_overlap();

CREATE CONSTRAINT TRIGGER ct_service_role_assignment__no_overlap
AFTER INSERT OR UPDATE ON security.service_role_assignment
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION security.fn_guard_service_role_overlap();

-- ---------------------------------------------------------------------
-- Role/session validation triggers (4)
-- ---------------------------------------------------------------------

CREATE TRIGGER trg_authenticated_session__validate_company
BEFORE INSERT OR UPDATE ON security.authenticated_session
FOR EACH ROW
EXECUTE FUNCTION security.fn_validate_authenticated_session_company();

CREATE TRIGGER trg_lara__validate_role
BEFORE INSERT OR UPDATE ON security.login_account_role_assignment
FOR EACH ROW
EXECUTE FUNCTION security.fn_validate_login_account_role_assignment();

CREATE TRIGGER trg_mra__validate_role
BEFORE INSERT OR UPDATE ON security.membership_role_assignment
FOR EACH ROW
EXECUTE FUNCTION security.fn_validate_membership_role_assignment();

CREATE TRIGGER trg_sra__validate_role
BEFORE INSERT OR UPDATE ON security.service_role_assignment
FOR EACH ROW
EXECUTE FUNCTION security.fn_validate_service_role_assignment();

-- ---------------------------------------------------------------------
-- Final-admin constraint triggers (3)
-- ---------------------------------------------------------------------

CREATE CONSTRAINT TRIGGER ct_company_membership__last_admin
AFTER UPDATE OR DELETE ON security.company_membership
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION security.fn_guard_last_company_system_admin();

CREATE CONSTRAINT TRIGGER ct_membership_role_assignment__last_admin
AFTER UPDATE OR DELETE ON security.membership_role_assignment
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION security.fn_guard_last_company_system_admin();

CREATE CONSTRAINT TRIGGER ct_role_definition__last_admin
AFTER UPDATE ON security.role_definition
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION security.fn_guard_last_company_system_admin();

-- ---------------------------------------------------------------------
-- Authorization-version triggers (9)
-- ---------------------------------------------------------------------

CREATE TRIGGER trg_login_account__authz_self
BEFORE UPDATE OF status ON security.login_account
FOR EACH ROW
EXECUTE FUNCTION security.fn_bump_own_authorization_version();

CREATE TRIGGER trg_service_identity__authz_self
BEFORE UPDATE OF status ON security.service_identity
FOR EACH ROW
EXECUTE FUNCTION security.fn_bump_own_authorization_version();

CREATE TRIGGER trg_company_membership__authz
AFTER INSERT OR UPDATE OR DELETE ON security.company_membership
FOR EACH ROW
EXECUTE FUNCTION security.fn_bump_human_authz_from_membership();

CREATE TRIGGER trg_lara__authz
AFTER INSERT OR UPDATE OR DELETE ON security.login_account_role_assignment
FOR EACH ROW
EXECUTE FUNCTION security.fn_bump_human_authz_from_lara();

CREATE TRIGGER trg_mra__authz
AFTER INSERT OR UPDATE OR DELETE ON security.membership_role_assignment
FOR EACH ROW
EXECUTE FUNCTION security.fn_bump_human_authz_from_mra();

CREATE TRIGGER trg_role_definition__authz
AFTER UPDATE ON security.role_definition
FOR EACH ROW
EXECUTE FUNCTION security.fn_bump_authz_from_role_definition();

CREATE TRIGGER trg_role_permission__authz
AFTER INSERT OR UPDATE OR DELETE ON security.role_permission
FOR EACH ROW
EXECUTE FUNCTION security.fn_bump_authz_from_role_permission();

CREATE TRIGGER trg_service_company_access__authz
AFTER INSERT OR UPDATE OR DELETE ON security.service_company_access
FOR EACH ROW
EXECUTE FUNCTION security.fn_bump_service_authz_from_access();

CREATE TRIGGER trg_sra__authz
AFTER INSERT OR UPDATE OR DELETE ON security.service_role_assignment
FOR EACH ROW
EXECUTE FUNCTION security.fn_bump_service_authz_from_sra();

-- Fail closed even if application stops before 004 privilege finalization.
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA security FROM PUBLIC;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA security FROM anon;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA security FROM authenticated;

COMMIT;
