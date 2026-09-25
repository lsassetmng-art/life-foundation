-- 007_ERP_LOGIN_AUTH_DIRECT_AUTH_UID_REMEDIATION.sql
-- Canonical: afcb1f5e3a02b4363d2d8e13a18ba2d8f8b5d691
-- Compile source pack SHA256: 8bbed17f81532295d02c8753c8a828ff484f33fa426b85be643fc89e670e1555
-- Generated for review/application under explicit DB GO only.
-- Additive compatibility-first; no legacy destructive drop unless explicitly defined.

BEGIN;

-- ---------------------------------------------------------------------
-- Drift and data-preservation preflight
-- ---------------------------------------------------------------------

DO $$
DECLARE
  v_count integer;
BEGIN
  SELECT count(*)
    INTO v_count
  FROM pg_catalog.pg_policies AS p
  WHERE COALESCE(p.qual, '') || ' ' || COALESCE(p.with_check, '') ILIKE '%auth.uid()%';

  IF v_count <> 12 THEN
    RAISE EXCEPTION 'direct auth.uid policy baseline drift: expected 12, got %', v_count;
  END IF;

  SELECT count(*)
    INTO v_count
  FROM pg_catalog.pg_policies AS p
  WHERE (p.schemaname, p.tablename, p.policyname) IN (
    ('audit','approval_log','p_al_insert_approver'),
    ('audit','approval_request','p_ar_update_approver'),
    ('system','ai_task','p_ai_task_owner'),
    ('system','exec_command','p_exec_command_owner')
  )
  AND (COALESCE(p.qual, '') || ' ' || COALESCE(p.with_check, '')) ILIKE '%auth.uid()%';

  IF v_count <> 4 THEN
    RAISE EXCEPTION 'Human/Requested-By direct auth.uid target drift: expected 4, got %', v_count;
  END IF;
END;
$$;

DO $$
DECLARE
  v_bad bigint;
BEGIN
  SELECT count(*) INTO v_bad
  FROM approval.approver AS x
  WHERE x.user_id IS NOT NULL
    AND NOT EXISTS (
      SELECT 1 FROM security.login_account AS la
      WHERE la.login_account_id = x.user_id
    );
  IF v_bad <> 0 THEN
    RAISE EXCEPTION 'approval.approver.user_id contains % values not mapped to security.login_account', v_bad;
  END IF;

  SELECT count(*) INTO v_bad
  FROM system.ai_task AS x
  WHERE x.requested_by IS NOT NULL
    AND NOT EXISTS (
      SELECT 1 FROM security.login_account AS la
      WHERE la.login_account_id = x.requested_by
    );
  IF v_bad <> 0 THEN
    RAISE EXCEPTION 'system.ai_task.requested_by contains % values not mapped to security.login_account', v_bad;
  END IF;

  SELECT count(*) INTO v_bad
  FROM system.exec_run_request AS x
  WHERE x.requested_by IS NOT NULL
    AND NOT EXISTS (
      SELECT 1 FROM security.login_account AS la
      WHERE la.login_account_id = x.requested_by
    );
  IF v_bad <> 0 THEN
    RAISE EXCEPTION 'system.exec_run_request.requested_by contains % values not mapped to security.login_account', v_bad;
  END IF;

  SELECT count(*) INTO v_bad
  FROM system.exec_command AS x
  WHERE x.created_by IS NOT NULL
    AND NOT EXISTS (
      SELECT 1 FROM security.login_account AS la
      WHERE la.login_account_id = x.created_by
    );
  IF v_bad <> 0 THEN
    RAISE EXCEPTION 'system.exec_command.created_by contains % values not mapped to security.login_account', v_bad;
  END IF;

  SELECT count(*) INTO v_bad
  FROM core.company_users AS x
  WHERE x.user_id IS NOT NULL
    AND NOT EXISTS (
      SELECT 1 FROM security.login_account AS la
      WHERE la.login_account_id = x.user_id
    );
  IF v_bad <> 0 THEN
    RAISE EXCEPTION 'core.company_users.user_id contains % values not mapped to security.login_account', v_bad;
  END IF;

  SELECT count(*) INTO v_bad
  FROM core.login_history AS x
  WHERE x.user_id IS NOT NULL
    AND NOT EXISTS (
      SELECT 1 FROM security.login_account AS la
      WHERE la.login_account_id = x.user_id
    );
  IF v_bad <> 0 THEN
    RAISE EXCEPTION 'core.login_history.user_id contains % values not mapped to security.login_account', v_bad;
  END IF;

  SELECT count(*) INTO v_bad
  FROM core.user_permissions AS x
  WHERE x.user_id IS NOT NULL
    AND NOT EXISTS (
      SELECT 1 FROM security.login_account AS la
      WHERE la.login_account_id = x.user_id
    );
  IF v_bad <> 0 THEN
    RAISE EXCEPTION 'core.user_permissions.user_id contains % values not mapped to security.login_account', v_bad;
  END IF;

  SELECT count(*) INTO v_bad
  FROM hr.leave_request AS x
  WHERE x.approved_by IS NOT NULL
    AND NOT EXISTS (
      SELECT 1 FROM security.login_account AS la
      WHERE la.login_account_id = x.approved_by
    );
  IF v_bad <> 0 THEN
    RAISE EXCEPTION 'hr.leave_request.approved_by contains % values not mapped to security.login_account', v_bad;
  END IF;
END;
$$;

-- ---------------------------------------------------------------------
-- Human Identity / Requested By Human FK cutover
-- ---------------------------------------------------------------------

ALTER TABLE core.company_users
  DROP CONSTRAINT company_users_user_id_fkey,
  ADD CONSTRAINT fk_company_users__login_account
    FOREIGN KEY (user_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE core.login_history
  DROP CONSTRAINT login_history_user_id_fkey,
  ADD CONSTRAINT fk_login_history__login_account
    FOREIGN KEY (user_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE core.user_permissions
  DROP CONSTRAINT user_permissions_user_id_fkey,
  ADD CONSTRAINT fk_user_permissions__login_account
    FOREIGN KEY (user_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE hr.leave_request
  DROP CONSTRAINT leave_request_approved_by_fkey,
  ADD CONSTRAINT fk_leave_request__approved_by_login
    FOREIGN KEY (approved_by)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE approval.approver
  ADD CONSTRAINT fk_approver__login_account
    FOREIGN KEY (user_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE system.ai_task
  ADD CONSTRAINT fk_ai_task__requested_by_login
    FOREIGN KEY (requested_by)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE system.exec_run_request
  ADD CONSTRAINT fk_exec_run_request__requested_by_login
    FOREIGN KEY (requested_by)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE system.exec_command
  ADD CONSTRAINT fk_exec_command__created_by_login
    FOREIGN KEY (created_by)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

-- ---------------------------------------------------------------------
-- Human Identity / Requested By Human policy remediation.
-- Execution Actor policies are intentionally deferred to 008.
-- The mixed exec_run_request policy is rewritten exactly once in 008.
-- ---------------------------------------------------------------------

DROP POLICY p_al_insert_approver ON audit.approval_log;
CREATE POLICY p_al_insert_approver
ON audit.approval_log
AS PERMISSIVE
FOR INSERT
TO public
WITH CHECK (
  EXISTS (
    SELECT 1
    FROM audit.approval_request AS ar
    JOIN approval.approver AS ap
      ON ap.company_id = ar.company_id
     AND ap.user_id = security.current_login_account_id()
    WHERE ar.request_id = approval_log.approval_request_id
      AND ar.company_id = integration.my_company_id()
  )
);

DROP POLICY p_ar_update_approver ON audit.approval_request;
CREATE POLICY p_ar_update_approver
ON audit.approval_request
AS PERMISSIVE
FOR UPDATE
TO public
USING (
  company_id = integration.my_company_id()
  AND EXISTS (
    SELECT 1
    FROM approval.approver AS ap
    WHERE ap.company_id = approval_request.company_id
      AND ap.user_id = security.current_login_account_id()
  )
)
WITH CHECK (
  status = ANY (ARRAY['approved'::text, 'rejected'::text])
);

DROP POLICY p_ai_task_owner ON system.ai_task;
CREATE POLICY p_ai_task_owner
ON system.ai_task
AS PERMISSIVE
FOR ALL
TO public
USING (
  requested_by = security.current_login_account_id()
)
WITH CHECK (
  requested_by = security.current_login_account_id()
);

DROP POLICY p_exec_command_owner ON system.exec_command;
CREATE POLICY p_exec_command_owner
ON system.exec_command
AS PERMISSIVE
FOR ALL
TO public
USING (
  created_by = security.current_login_account_id()
)
WITH CHECK (
  created_by = security.current_login_account_id()
);

-- Exactly eight direct auth.uid policies must remain here:
-- seven Execution Actor policies plus the one mixed exec_run_request policy.
DO $$
DECLARE
  v_count integer;
BEGIN
  SELECT count(*)
    INTO v_count
  FROM pg_catalog.pg_policies AS p
  WHERE COALESCE(p.qual, '') || ' ' || COALESCE(p.with_check, '') ILIKE '%auth.uid()%';

  IF v_count <> 8 THEN
    RAISE EXCEPTION 'post-007 direct auth.uid count must be 8, got %', v_count;
  END IF;
END;
$$;

COMMIT;
