-- 008_ERP_LOGIN_AUTH_ACTOR_MIGRATION.sql
-- Canonical: afcb1f5e3a02b4363d2d8e13a18ba2d8f8b5d691
-- Compile source pack SHA256: 8bbed17f81532295d02c8753c8a828ff484f33fa426b85be643fc89e670e1555
-- Generated for review/application under explicit DB GO only.
-- Additive compatibility-first; no legacy destructive drop unless explicitly defined.

BEGIN;

-- Apply-time no-data precondition required by canonical actor adoption.
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM audit.exec_audit_event LIMIT 1) THEN
    RAISE EXCEPTION 'actor migration requires explicit preserving plan because audit.exec_audit_event contains data';
  END IF;
  IF EXISTS (SELECT 1 FROM media.asset LIMIT 1) THEN
    RAISE EXCEPTION 'actor migration requires explicit preserving plan because media.asset contains data';
  END IF;
  IF EXISTS (SELECT 1 FROM media.asset_link LIMIT 1) THEN
    RAISE EXCEPTION 'actor migration requires explicit preserving plan because media.asset_link contains data';
  END IF;
  IF EXISTS (SELECT 1 FROM ops.document_file LIMIT 1) THEN
    RAISE EXCEPTION 'actor migration requires explicit preserving plan because ops.document_file contains data';
  END IF;
  IF EXISTS (SELECT 1 FROM ops.document_send_history LIMIT 1) THEN
    RAISE EXCEPTION 'actor migration requires explicit preserving plan because ops.document_send_history contains data';
  END IF;
  IF EXISTS (SELECT 1 FROM system.db_session LIMIT 1) THEN
    RAISE EXCEPTION 'actor migration requires explicit preserving plan because system.db_session contains data';
  END IF;
  IF EXISTS (SELECT 1 FROM system.exec_run_request LIMIT 1) THEN
    RAISE EXCEPTION 'actor migration requires explicit preserving plan because system.exec_run_request contains data';
  END IF;
  IF EXISTS (SELECT 1 FROM system.operation_log LIMIT 1) THEN
    RAISE EXCEPTION 'actor migration requires explicit preserving plan because system.operation_log contains data';
  END IF;
  IF EXISTS (SELECT 1 FROM core.journal_entries LIMIT 1) THEN
    RAISE EXCEPTION 'actor migration requires explicit preserving plan because core.journal_entries contains data';
  END IF;
  IF EXISTS (SELECT 1 FROM core.status_history LIMIT 1) THEN
    RAISE EXCEPTION 'actor migration requires explicit preserving plan because core.status_history contains data';
  END IF;
  IF EXISTS (SELECT 1 FROM purchase.purchase_order_header LIMIT 1) THEN
    RAISE EXCEPTION 'actor migration requires explicit preserving plan because purchase.purchase_order_header contains data';
  END IF;
  IF EXISTS (SELECT 1 FROM sales.billing_header LIMIT 1) THEN
    RAISE EXCEPTION 'actor migration requires explicit preserving plan because sales.billing_header contains data';
  END IF;
  IF EXISTS (SELECT 1 FROM sales.order_header LIMIT 1) THEN
    RAISE EXCEPTION 'actor migration requires explicit preserving plan because sales.order_header contains data';
  END IF;
  IF EXISTS (SELECT 1 FROM sales.return_header LIMIT 1) THEN
    RAISE EXCEPTION 'actor migration requires explicit preserving plan because sales.return_header contains data';
  END IF;
  IF EXISTS (SELECT 1 FROM sales.sales_quotation LIMIT 1) THEN
    RAISE EXCEPTION 'actor migration requires explicit preserving plan because sales.sales_quotation contains data';
  END IF;
  IF EXISTS (SELECT 1 FROM sales.shipping_header LIMIT 1) THEN
    RAISE EXCEPTION 'actor migration requires explicit preserving plan because sales.shipping_header contains data';
  END IF;

  IF pg_catalog.to_regclass('security.execution_actor') IS NOT NULL THEN
    RAISE EXCEPTION 'security.execution_actor authority table is prohibited';
  END IF;
END;
$$;

-- audit.exec_audit_event.created_by -> Execution Actor
ALTER TABLE audit.exec_audit_event
  ADD COLUMN created_by_actor_type text NOT NULL,
  ADD COLUMN created_by_login_account_id uuid NULL,
  ADD COLUMN created_by_service_identity_id uuid NULL,
  ADD COLUMN created_by_requested_by_login_account_id uuid NULL;

ALTER TABLE audit.exec_audit_event
  ADD CONSTRAINT ck_exec_audit_event__created_by_actor_type CHECK (created_by_actor_type IN ('HUMAN','SERVICE')),
  ADD CONSTRAINT ck_exec_audit_event__created_by_actor_shape CHECK (
    (
      created_by_actor_type = 'HUMAN'
      AND created_by_login_account_id IS NOT NULL
      AND created_by_service_identity_id IS NULL
      AND created_by_requested_by_login_account_id IS NULL
    )
    OR
    (
      created_by_actor_type = 'SERVICE'
      AND created_by_login_account_id IS NULL
      AND created_by_service_identity_id IS NOT NULL
    )
  ),
  ADD CONSTRAINT fk_exec_audit_event__created_by_login_account FOREIGN KEY (created_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_exec_audit_event__created_by_service_identity FOREIGN KEY (created_by_service_identity_id)
    REFERENCES security.service_identity(service_identity_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_exec_audit_event__created_by_requested_by_login FOREIGN KEY (created_by_requested_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

-- media.asset.created_by -> Execution Actor
ALTER TABLE media.asset
  ADD COLUMN created_by_actor_type text NOT NULL,
  ADD COLUMN created_by_login_account_id uuid NULL,
  ADD COLUMN created_by_service_identity_id uuid NULL,
  ADD COLUMN created_by_requested_by_login_account_id uuid NULL;

ALTER TABLE media.asset
  ADD CONSTRAINT ck_asset__created_by_actor_type CHECK (created_by_actor_type IN ('HUMAN','SERVICE')),
  ADD CONSTRAINT ck_asset__created_by_actor_shape CHECK (
    (
      created_by_actor_type = 'HUMAN'
      AND created_by_login_account_id IS NOT NULL
      AND created_by_service_identity_id IS NULL
      AND created_by_requested_by_login_account_id IS NULL
    )
    OR
    (
      created_by_actor_type = 'SERVICE'
      AND created_by_login_account_id IS NULL
      AND created_by_service_identity_id IS NOT NULL
    )
  ),
  ADD CONSTRAINT fk_asset__created_by_login_account FOREIGN KEY (created_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_asset__created_by_service_identity FOREIGN KEY (created_by_service_identity_id)
    REFERENCES security.service_identity(service_identity_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_asset__created_by_requested_by_login FOREIGN KEY (created_by_requested_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

-- media.asset_link.created_by -> Execution Actor
ALTER TABLE media.asset_link
  ADD COLUMN created_by_actor_type text NOT NULL,
  ADD COLUMN created_by_login_account_id uuid NULL,
  ADD COLUMN created_by_service_identity_id uuid NULL,
  ADD COLUMN created_by_requested_by_login_account_id uuid NULL;

ALTER TABLE media.asset_link
  ADD CONSTRAINT ck_asset_link__created_by_actor_type CHECK (created_by_actor_type IN ('HUMAN','SERVICE')),
  ADD CONSTRAINT ck_asset_link__created_by_actor_shape CHECK (
    (
      created_by_actor_type = 'HUMAN'
      AND created_by_login_account_id IS NOT NULL
      AND created_by_service_identity_id IS NULL
      AND created_by_requested_by_login_account_id IS NULL
    )
    OR
    (
      created_by_actor_type = 'SERVICE'
      AND created_by_login_account_id IS NULL
      AND created_by_service_identity_id IS NOT NULL
    )
  ),
  ADD CONSTRAINT fk_asset_link__created_by_login_account FOREIGN KEY (created_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_asset_link__created_by_service_identity FOREIGN KEY (created_by_service_identity_id)
    REFERENCES security.service_identity(service_identity_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_asset_link__created_by_requested_by_login FOREIGN KEY (created_by_requested_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

-- ops.document_file.generated_by -> Execution Actor
ALTER TABLE ops.document_file
  ADD COLUMN generated_by_actor_type text NOT NULL,
  ADD COLUMN generated_by_login_account_id uuid NULL,
  ADD COLUMN generated_by_service_identity_id uuid NULL,
  ADD COLUMN generated_by_requested_by_login_account_id uuid NULL;

ALTER TABLE ops.document_file
  ADD CONSTRAINT ck_document_file__generated_by_actor_type CHECK (generated_by_actor_type IN ('HUMAN','SERVICE')),
  ADD CONSTRAINT ck_document_file__generated_by_actor_shape CHECK (
    (
      generated_by_actor_type = 'HUMAN'
      AND generated_by_login_account_id IS NOT NULL
      AND generated_by_service_identity_id IS NULL
      AND generated_by_requested_by_login_account_id IS NULL
    )
    OR
    (
      generated_by_actor_type = 'SERVICE'
      AND generated_by_login_account_id IS NULL
      AND generated_by_service_identity_id IS NOT NULL
    )
  ),
  ADD CONSTRAINT fk_document_file__generated_by_login_account FOREIGN KEY (generated_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_document_file__generated_by_service_identity FOREIGN KEY (generated_by_service_identity_id)
    REFERENCES security.service_identity(service_identity_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_document_file__generated_by_requested_by_login FOREIGN KEY (generated_by_requested_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

-- ops.document_send_history.created_by -> Execution Actor
ALTER TABLE ops.document_send_history
  ADD COLUMN created_by_actor_type text NOT NULL,
  ADD COLUMN created_by_login_account_id uuid NULL,
  ADD COLUMN created_by_service_identity_id uuid NULL,
  ADD COLUMN created_by_requested_by_login_account_id uuid NULL;

ALTER TABLE ops.document_send_history
  ADD CONSTRAINT ck_document_send_history__created_by_actor_type CHECK (created_by_actor_type IN ('HUMAN','SERVICE')),
  ADD CONSTRAINT ck_document_send_history__created_by_actor_shape CHECK (
    (
      created_by_actor_type = 'HUMAN'
      AND created_by_login_account_id IS NOT NULL
      AND created_by_service_identity_id IS NULL
      AND created_by_requested_by_login_account_id IS NULL
    )
    OR
    (
      created_by_actor_type = 'SERVICE'
      AND created_by_login_account_id IS NULL
      AND created_by_service_identity_id IS NOT NULL
    )
  ),
  ADD CONSTRAINT fk_document_send_history__created_by_login_account FOREIGN KEY (created_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_document_send_history__created_by_service_identity FOREIGN KEY (created_by_service_identity_id)
    REFERENCES security.service_identity(service_identity_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_document_send_history__created_by_requested_by_login FOREIGN KEY (created_by_requested_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

-- system.db_session.started_by -> Execution Actor
ALTER TABLE system.db_session
  ADD COLUMN started_by_actor_type text NOT NULL,
  ADD COLUMN started_by_login_account_id uuid NULL,
  ADD COLUMN started_by_service_identity_id uuid NULL,
  ADD COLUMN started_by_requested_by_login_account_id uuid NULL;

ALTER TABLE system.db_session
  ADD CONSTRAINT ck_db_session__started_by_actor_type CHECK (started_by_actor_type IN ('HUMAN','SERVICE')),
  ADD CONSTRAINT ck_db_session__started_by_actor_shape CHECK (
    (
      started_by_actor_type = 'HUMAN'
      AND started_by_login_account_id IS NOT NULL
      AND started_by_service_identity_id IS NULL
      AND started_by_requested_by_login_account_id IS NULL
    )
    OR
    (
      started_by_actor_type = 'SERVICE'
      AND started_by_login_account_id IS NULL
      AND started_by_service_identity_id IS NOT NULL
    )
  ),
  ADD CONSTRAINT fk_db_session__started_by_login_account FOREIGN KEY (started_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_db_session__started_by_service_identity FOREIGN KEY (started_by_service_identity_id)
    REFERENCES security.service_identity(service_identity_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_db_session__started_by_requested_by_login FOREIGN KEY (started_by_requested_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

-- system.db_session.ended_by -> Execution Actor
ALTER TABLE system.db_session
  ADD COLUMN ended_by_actor_type text NULL,
  ADD COLUMN ended_by_login_account_id uuid NULL,
  ADD COLUMN ended_by_service_identity_id uuid NULL,
  ADD COLUMN ended_by_requested_by_login_account_id uuid NULL;

ALTER TABLE system.db_session
  ADD CONSTRAINT ck_db_session__ended_by_actor_type CHECK (ended_by_actor_type IS NULL OR ended_by_actor_type IN ('HUMAN','SERVICE')),
  ADD CONSTRAINT ck_db_session__ended_by_actor_shape CHECK (
    (
      ended_at IS NULL
      AND ended_by_actor_type IS NULL
      AND ended_by_login_account_id IS NULL
      AND ended_by_service_identity_id IS NULL
      AND ended_by_requested_by_login_account_id IS NULL
    )
    OR
    (
      ended_at IS NOT NULL
      AND (
        (
          ended_by_actor_type = 'HUMAN'
          AND ended_by_login_account_id IS NOT NULL
          AND ended_by_service_identity_id IS NULL
          AND ended_by_requested_by_login_account_id IS NULL
        )
        OR
        (
          ended_by_actor_type = 'SERVICE'
          AND ended_by_login_account_id IS NULL
          AND ended_by_service_identity_id IS NOT NULL
        )
      )
    )
  ),
  ADD CONSTRAINT fk_db_session__ended_by_login_account FOREIGN KEY (ended_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_db_session__ended_by_service_identity FOREIGN KEY (ended_by_service_identity_id)
    REFERENCES security.service_identity(service_identity_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_db_session__ended_by_requested_by_login FOREIGN KEY (ended_by_requested_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

-- system.exec_run_request.picked_by -> Execution Actor
ALTER TABLE system.exec_run_request
  ADD COLUMN picked_by_actor_type text NULL,
  ADD COLUMN picked_by_login_account_id uuid NULL,
  ADD COLUMN picked_by_service_identity_id uuid NULL,
  ADD COLUMN picked_by_requested_by_login_account_id uuid NULL;

ALTER TABLE system.exec_run_request
  ADD CONSTRAINT ck_exec_run_request__picked_by_actor_type CHECK (picked_by_actor_type IS NULL OR picked_by_actor_type IN ('HUMAN','SERVICE')),
  ADD CONSTRAINT ck_exec_run_request__picked_by_actor_shape CHECK (
    (
      picked_at IS NULL
      AND picked_by_actor_type IS NULL
      AND picked_by_login_account_id IS NULL
      AND picked_by_service_identity_id IS NULL
      AND picked_by_requested_by_login_account_id IS NULL
    )
    OR
    (
      picked_at IS NOT NULL
      AND (
        (
          picked_by_actor_type = 'HUMAN'
          AND picked_by_login_account_id IS NOT NULL
          AND picked_by_service_identity_id IS NULL
          AND picked_by_requested_by_login_account_id IS NULL
        )
        OR
        (
          picked_by_actor_type = 'SERVICE'
          AND picked_by_login_account_id IS NULL
          AND picked_by_service_identity_id IS NOT NULL
        )
      )
    )
  ),
  ADD CONSTRAINT fk_exec_run_request__picked_by_login_account FOREIGN KEY (picked_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_exec_run_request__picked_by_service_identity FOREIGN KEY (picked_by_service_identity_id)
    REFERENCES security.service_identity(service_identity_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_exec_run_request__picked_by_requested_by_login FOREIGN KEY (picked_by_requested_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

-- system.operation_log.operated_by -> Execution Actor
ALTER TABLE system.operation_log
  ADD COLUMN operated_by_actor_type text NOT NULL,
  ADD COLUMN operated_by_login_account_id uuid NULL,
  ADD COLUMN operated_by_service_identity_id uuid NULL,
  ADD COLUMN operated_by_requested_by_login_account_id uuid NULL;

ALTER TABLE system.operation_log
  ADD CONSTRAINT ck_operation_log__operated_by_actor_type CHECK (operated_by_actor_type IN ('HUMAN','SERVICE')),
  ADD CONSTRAINT ck_operation_log__operated_by_actor_shape CHECK (
    (
      operated_by_actor_type = 'HUMAN'
      AND operated_by_login_account_id IS NOT NULL
      AND operated_by_service_identity_id IS NULL
      AND operated_by_requested_by_login_account_id IS NULL
    )
    OR
    (
      operated_by_actor_type = 'SERVICE'
      AND operated_by_login_account_id IS NULL
      AND operated_by_service_identity_id IS NOT NULL
    )
  ),
  ADD CONSTRAINT fk_operation_log__operated_by_login_account FOREIGN KEY (operated_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_operation_log__operated_by_service_identity FOREIGN KEY (operated_by_service_identity_id)
    REFERENCES security.service_identity(service_identity_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_operation_log__operated_by_requested_by_login FOREIGN KEY (operated_by_requested_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

-- core.journal_entries.created_by -> Execution Actor
ALTER TABLE core.journal_entries
  ADD COLUMN created_by_actor_type text NOT NULL,
  ADD COLUMN created_by_login_account_id uuid NULL,
  ADD COLUMN created_by_service_identity_id uuid NULL,
  ADD COLUMN created_by_requested_by_login_account_id uuid NULL;

ALTER TABLE core.journal_entries
  ADD CONSTRAINT ck_journal_entries__created_by_actor_type CHECK (created_by_actor_type IN ('HUMAN','SERVICE')),
  ADD CONSTRAINT ck_journal_entries__created_by_actor_shape CHECK (
    (
      created_by_actor_type = 'HUMAN'
      AND created_by_login_account_id IS NOT NULL
      AND created_by_service_identity_id IS NULL
      AND created_by_requested_by_login_account_id IS NULL
    )
    OR
    (
      created_by_actor_type = 'SERVICE'
      AND created_by_login_account_id IS NULL
      AND created_by_service_identity_id IS NOT NULL
    )
  ),
  ADD CONSTRAINT fk_journal_entries__created_by_login_account FOREIGN KEY (created_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_journal_entries__created_by_service_identity FOREIGN KEY (created_by_service_identity_id)
    REFERENCES security.service_identity(service_identity_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_journal_entries__created_by_requested_by_login FOREIGN KEY (created_by_requested_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

-- core.status_history.changed_by -> Execution Actor
ALTER TABLE core.status_history
  ADD COLUMN changed_by_actor_type text NOT NULL,
  ADD COLUMN changed_by_login_account_id uuid NULL,
  ADD COLUMN changed_by_service_identity_id uuid NULL,
  ADD COLUMN changed_by_requested_by_login_account_id uuid NULL;

ALTER TABLE core.status_history
  ADD CONSTRAINT ck_status_history__changed_by_actor_type CHECK (changed_by_actor_type IN ('HUMAN','SERVICE')),
  ADD CONSTRAINT ck_status_history__changed_by_actor_shape CHECK (
    (
      changed_by_actor_type = 'HUMAN'
      AND changed_by_login_account_id IS NOT NULL
      AND changed_by_service_identity_id IS NULL
      AND changed_by_requested_by_login_account_id IS NULL
    )
    OR
    (
      changed_by_actor_type = 'SERVICE'
      AND changed_by_login_account_id IS NULL
      AND changed_by_service_identity_id IS NOT NULL
    )
  ),
  ADD CONSTRAINT fk_status_history__changed_by_login_account FOREIGN KEY (changed_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_status_history__changed_by_service_identity FOREIGN KEY (changed_by_service_identity_id)
    REFERENCES security.service_identity(service_identity_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_status_history__changed_by_requested_by_login FOREIGN KEY (changed_by_requested_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

-- purchase.purchase_order_header.created_by -> Execution Actor
ALTER TABLE purchase.purchase_order_header
  ADD COLUMN created_by_actor_type text NOT NULL,
  ADD COLUMN created_by_login_account_id uuid NULL,
  ADD COLUMN created_by_service_identity_id uuid NULL,
  ADD COLUMN created_by_requested_by_login_account_id uuid NULL;

ALTER TABLE purchase.purchase_order_header
  ADD CONSTRAINT ck_purchase_order_header__created_by_actor_type CHECK (created_by_actor_type IN ('HUMAN','SERVICE')),
  ADD CONSTRAINT ck_purchase_order_header__created_by_actor_shape CHECK (
    (
      created_by_actor_type = 'HUMAN'
      AND created_by_login_account_id IS NOT NULL
      AND created_by_service_identity_id IS NULL
      AND created_by_requested_by_login_account_id IS NULL
    )
    OR
    (
      created_by_actor_type = 'SERVICE'
      AND created_by_login_account_id IS NULL
      AND created_by_service_identity_id IS NOT NULL
    )
  ),
  ADD CONSTRAINT fk_purchase_order_header__created_by_login_account FOREIGN KEY (created_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_purchase_order_header__created_by_service_identity FOREIGN KEY (created_by_service_identity_id)
    REFERENCES security.service_identity(service_identity_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_purchase_order_header__created_by_requested_by_login FOREIGN KEY (created_by_requested_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

-- sales.billing_header.created_by -> Execution Actor
ALTER TABLE sales.billing_header
  ADD COLUMN created_by_actor_type text NOT NULL,
  ADD COLUMN created_by_login_account_id uuid NULL,
  ADD COLUMN created_by_service_identity_id uuid NULL,
  ADD COLUMN created_by_requested_by_login_account_id uuid NULL;

ALTER TABLE sales.billing_header
  ADD CONSTRAINT ck_billing_header__created_by_actor_type CHECK (created_by_actor_type IN ('HUMAN','SERVICE')),
  ADD CONSTRAINT ck_billing_header__created_by_actor_shape CHECK (
    (
      created_by_actor_type = 'HUMAN'
      AND created_by_login_account_id IS NOT NULL
      AND created_by_service_identity_id IS NULL
      AND created_by_requested_by_login_account_id IS NULL
    )
    OR
    (
      created_by_actor_type = 'SERVICE'
      AND created_by_login_account_id IS NULL
      AND created_by_service_identity_id IS NOT NULL
    )
  ),
  ADD CONSTRAINT fk_billing_header__created_by_login_account FOREIGN KEY (created_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_billing_header__created_by_service_identity FOREIGN KEY (created_by_service_identity_id)
    REFERENCES security.service_identity(service_identity_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_billing_header__created_by_requested_by_login FOREIGN KEY (created_by_requested_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

-- sales.order_header.created_by -> Execution Actor
ALTER TABLE sales.order_header
  ADD COLUMN created_by_actor_type text NOT NULL,
  ADD COLUMN created_by_login_account_id uuid NULL,
  ADD COLUMN created_by_service_identity_id uuid NULL,
  ADD COLUMN created_by_requested_by_login_account_id uuid NULL;

ALTER TABLE sales.order_header
  ADD CONSTRAINT ck_order_header__created_by_actor_type CHECK (created_by_actor_type IN ('HUMAN','SERVICE')),
  ADD CONSTRAINT ck_order_header__created_by_actor_shape CHECK (
    (
      created_by_actor_type = 'HUMAN'
      AND created_by_login_account_id IS NOT NULL
      AND created_by_service_identity_id IS NULL
      AND created_by_requested_by_login_account_id IS NULL
    )
    OR
    (
      created_by_actor_type = 'SERVICE'
      AND created_by_login_account_id IS NULL
      AND created_by_service_identity_id IS NOT NULL
    )
  ),
  ADD CONSTRAINT fk_order_header__created_by_login_account FOREIGN KEY (created_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_order_header__created_by_service_identity FOREIGN KEY (created_by_service_identity_id)
    REFERENCES security.service_identity(service_identity_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_order_header__created_by_requested_by_login FOREIGN KEY (created_by_requested_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

-- sales.return_header.created_by -> Execution Actor
ALTER TABLE sales.return_header
  ADD COLUMN created_by_actor_type text NOT NULL,
  ADD COLUMN created_by_login_account_id uuid NULL,
  ADD COLUMN created_by_service_identity_id uuid NULL,
  ADD COLUMN created_by_requested_by_login_account_id uuid NULL;

ALTER TABLE sales.return_header
  ADD CONSTRAINT ck_return_header__created_by_actor_type CHECK (created_by_actor_type IN ('HUMAN','SERVICE')),
  ADD CONSTRAINT ck_return_header__created_by_actor_shape CHECK (
    (
      created_by_actor_type = 'HUMAN'
      AND created_by_login_account_id IS NOT NULL
      AND created_by_service_identity_id IS NULL
      AND created_by_requested_by_login_account_id IS NULL
    )
    OR
    (
      created_by_actor_type = 'SERVICE'
      AND created_by_login_account_id IS NULL
      AND created_by_service_identity_id IS NOT NULL
    )
  ),
  ADD CONSTRAINT fk_return_header__created_by_login_account FOREIGN KEY (created_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_return_header__created_by_service_identity FOREIGN KEY (created_by_service_identity_id)
    REFERENCES security.service_identity(service_identity_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_return_header__created_by_requested_by_login FOREIGN KEY (created_by_requested_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

-- sales.sales_quotation.created_by -> Execution Actor
ALTER TABLE sales.sales_quotation
  ADD COLUMN created_by_actor_type text NOT NULL,
  ADD COLUMN created_by_login_account_id uuid NULL,
  ADD COLUMN created_by_service_identity_id uuid NULL,
  ADD COLUMN created_by_requested_by_login_account_id uuid NULL;

ALTER TABLE sales.sales_quotation
  ADD CONSTRAINT ck_sales_quotation__created_by_actor_type CHECK (created_by_actor_type IN ('HUMAN','SERVICE')),
  ADD CONSTRAINT ck_sales_quotation__created_by_actor_shape CHECK (
    (
      created_by_actor_type = 'HUMAN'
      AND created_by_login_account_id IS NOT NULL
      AND created_by_service_identity_id IS NULL
      AND created_by_requested_by_login_account_id IS NULL
    )
    OR
    (
      created_by_actor_type = 'SERVICE'
      AND created_by_login_account_id IS NULL
      AND created_by_service_identity_id IS NOT NULL
    )
  ),
  ADD CONSTRAINT fk_sales_quotation__created_by_login_account FOREIGN KEY (created_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_sales_quotation__created_by_service_identity FOREIGN KEY (created_by_service_identity_id)
    REFERENCES security.service_identity(service_identity_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_sales_quotation__created_by_requested_by_login FOREIGN KEY (created_by_requested_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;

-- sales.shipping_header.created_by -> Execution Actor
ALTER TABLE sales.shipping_header
  ADD COLUMN created_by_actor_type text NOT NULL,
  ADD COLUMN created_by_login_account_id uuid NULL,
  ADD COLUMN created_by_service_identity_id uuid NULL,
  ADD COLUMN created_by_requested_by_login_account_id uuid NULL;

ALTER TABLE sales.shipping_header
  ADD CONSTRAINT ck_shipping_header__created_by_actor_type CHECK (created_by_actor_type IN ('HUMAN','SERVICE')),
  ADD CONSTRAINT ck_shipping_header__created_by_actor_shape CHECK (
    (
      created_by_actor_type = 'HUMAN'
      AND created_by_login_account_id IS NOT NULL
      AND created_by_service_identity_id IS NULL
      AND created_by_requested_by_login_account_id IS NULL
    )
    OR
    (
      created_by_actor_type = 'SERVICE'
      AND created_by_login_account_id IS NULL
      AND created_by_service_identity_id IS NOT NULL
    )
  ),
  ADD CONSTRAINT fk_shipping_header__created_by_login_account FOREIGN KEY (created_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_shipping_header__created_by_service_identity FOREIGN KEY (created_by_service_identity_id)
    REFERENCES security.service_identity(service_identity_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_shipping_header__created_by_requested_by_login FOREIGN KEY (created_by_requested_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE;


-- ---------------------------------------------------------------------
-- Execution Actor policy remediation.
-- Human interactive policy branches compare only the persisted HUMAN actor
-- reference with the trusted ERP Login Account. Service execution remains a
-- separately authenticated trusted-service path; service_role is never actor ID.
-- ---------------------------------------------------------------------

DROP POLICY p_audit_exec_audit_event_owner ON audit.exec_audit_event;
CREATE POLICY p_audit_exec_audit_event_owner
ON audit.exec_audit_event
AS PERMISSIVE
FOR ALL
TO public
USING (
  created_by_actor_type = 'HUMAN'
  AND created_by_login_account_id = security.current_login_account_id()
)
WITH CHECK (
  created_by_actor_type = 'HUMAN'
  AND created_by_login_account_id = security.current_login_account_id()
);

DROP POLICY p_media_asset_owner ON media.asset;
CREATE POLICY p_media_asset_owner
ON media.asset
AS PERMISSIVE
FOR ALL
TO public
USING (
  created_by_actor_type = 'HUMAN'
  AND created_by_login_account_id = security.current_login_account_id()
)
WITH CHECK (
  created_by_actor_type = 'HUMAN'
  AND created_by_login_account_id = security.current_login_account_id()
);

DROP POLICY p_media_asset_link_owner ON media.asset_link;
CREATE POLICY p_media_asset_link_owner
ON media.asset_link
AS PERMISSIVE
FOR ALL
TO public
USING (
  created_by_actor_type = 'HUMAN'
  AND created_by_login_account_id = security.current_login_account_id()
)
WITH CHECK (
  created_by_actor_type = 'HUMAN'
  AND created_by_login_account_id = security.current_login_account_id()
);

DROP POLICY p_ops_document_file_user ON ops.document_file;
CREATE POLICY p_ops_document_file_user
ON ops.document_file
AS PERMISSIVE
FOR ALL
TO public
USING (
  generated_by_actor_type = 'HUMAN'
  AND generated_by_login_account_id = security.current_login_account_id()
);

DROP POLICY p_ops_send_history_user ON ops.document_send_history;
CREATE POLICY p_ops_send_history_user
ON ops.document_send_history
AS PERMISSIVE
FOR ALL
TO public
USING (
  created_by_actor_type = 'HUMAN'
  AND created_by_login_account_id = security.current_login_account_id()
);

DROP POLICY p_db_session_owner ON system.db_session;
CREATE POLICY p_db_session_owner
ON system.db_session
AS PERMISSIVE
FOR ALL
TO public
USING (
  (
    started_by_actor_type = 'HUMAN'
    AND started_by_login_account_id = security.current_login_account_id()
  )
  OR
  (
    ended_by_actor_type = 'HUMAN'
    AND ended_by_login_account_id = security.current_login_account_id()
  )
);

DROP POLICY p_operation_log_owner ON system.operation_log;
CREATE POLICY p_operation_log_owner
ON system.operation_log
AS PERMISSIVE
FOR ALL
TO public
USING (
  operated_by_actor_type = 'HUMAN'
  AND operated_by_login_account_id = security.current_login_account_id()
);

-- Mixed policy is rewritten here exactly once:
-- requested_by = Requested By Human
-- picked_by = Execution Actor
DROP POLICY p_exec_run_request_owner ON system.exec_run_request;
CREATE POLICY p_exec_run_request_owner
ON system.exec_run_request
AS PERMISSIVE
FOR ALL
TO public
USING (
  requested_by = security.current_login_account_id()
  OR (
    picked_by_actor_type = 'HUMAN'
    AND picked_by_login_account_id = security.current_login_account_id()
  )
)
WITH CHECK (
  requested_by = security.current_login_account_id()
);

DO $$
DECLARE
  v_count integer;
BEGIN
  SELECT count(*)
    INTO v_count
  FROM pg_catalog.pg_policies AS p
  WHERE COALESCE(p.qual, '') || ' ' || COALESCE(p.with_check, '') ILIKE '%auth.uid()%';

  IF v_count <> 0 THEN
    RAISE EXCEPTION 'direct auth.uid remediation incomplete: % policies remain', v_count;
  END IF;
END;
$$;

COMMIT;
