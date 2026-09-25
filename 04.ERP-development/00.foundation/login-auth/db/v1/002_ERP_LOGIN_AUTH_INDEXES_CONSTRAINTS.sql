-- 002_ERP_LOGIN_AUTH_INDEXES_CONSTRAINTS.sql
-- Canonical: afcb1f5e3a02b4363d2d8e13a18ba2d8f8b5d691
-- Compile source pack SHA256: 8bbed17f81532295d02c8753c8a828ff484f33fa426b85be643fc89e670e1555
-- Generated for review/application under explicit DB GO only.
-- Additive compatibility-first; no legacy destructive drop unless explicitly defined.

BEGIN;

ALTER TABLE security.login_account
  ADD CONSTRAINT pk_login_account PRIMARY KEY (login_account_id),
  ADD CONSTRAINT uq_login_account__norm_ident UNIQUE (normalized_login_identifier),
  ADD CONSTRAINT ck_login_account__ident_nonblank CHECK (btrim(login_identifier) <> ''),
  ADD CONSTRAINT ck_login_account__norm_ident_nonblank CHECK (btrim(normalized_login_identifier) <> ''),
  ADD CONSTRAINT ck_login_account__status CHECK (status IN ('INVITED','ACTIVE','SUSPENDED','DISABLED')),
  ADD CONSTRAINT ck_login_account__auth_ver CHECK (authorization_version > 0);

ALTER TABLE security.login_identity_binding
  ADD CONSTRAINT pk_login_identity_binding PRIMARY KEY (login_identity_binding_id),
  ADD CONSTRAINT fk_lib__login_account FOREIGN KEY (login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT uq_lib__provider_subject UNIQUE (authentication_provider_code, authentication_subject_reference),
  ADD CONSTRAINT ck_lib__status CHECK (binding_status IN ('ACTIVE','REVOKED')),
  ADD CONSTRAINT ck_lib__provider_nonblank CHECK (btrim(authentication_provider_code) <> ''),
  ADD CONSTRAINT ck_lib__subject_nonblank CHECK (btrim(authentication_subject_reference) <> '');

ALTER TABLE security.user_provisioning_request
  ADD CONSTRAINT pk_user_provisioning_request PRIMARY KEY (user_provisioning_request_id),
  ADD CONSTRAINT fk_upr__company FOREIGN KEY (company_id)
    REFERENCES core.company(company_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_upr__requested_by FOREIGN KEY (requested_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_upr__approved_by FOREIGN KEY (approved_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_upr__rejected_by FOREIGN KEY (rejected_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_upr__completed_account FOREIGN KEY (completed_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT ck_upr__method CHECK (provisioning_method IN ('APPLICATION','INVITATION','BOOTSTRAP')),
  ADD CONSTRAINT ck_upr__status CHECK (
    status IN ('PENDING','APPROVED','REJECTED','EXPIRED','CANCELLED','COMPLETED')
  ),
  ADD CONSTRAINT ck_upr__requested_ident_nonblank CHECK (btrim(requested_login_identifier) <> ''),
  ADD CONSTRAINT ck_upr__norm_ident_nonblank CHECK (btrim(normalized_requested_login_identifier) <> ''),
  ADD CONSTRAINT ck_upr__provider_ref_nonblank CHECK (
    provider_invitation_reference IS NULL OR btrim(provider_invitation_reference) <> ''
  ),
  ADD CONSTRAINT ck_upr__expiry CHECK (expires_at IS NULL OR expires_at > created_at);

ALTER TABLE security.authenticated_session
  ADD CONSTRAINT pk_authenticated_session PRIMARY KEY (authenticated_session_id),
  ADD CONSTRAINT fk_as__login_account FOREIGN KEY (login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_as__selected_company FOREIGN KEY (selected_company_id)
    REFERENCES core.company(company_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT uq_as__provider_session UNIQUE (authentication_provider_code, provider_session_reference),
  ADD CONSTRAINT ck_as__status CHECK (status IN ('ACTIVE','EXPIRED','REVOKED')),
  ADD CONSTRAINT ck_as__provider_nonblank CHECK (btrim(authentication_provider_code) <> ''),
  ADD CONSTRAINT ck_as__session_ref_nonblank CHECK (btrim(provider_session_reference) <> ''),
  ADD CONSTRAINT ck_as__auth_ver CHECK (authorization_version > 0),
  ADD CONSTRAINT ck_as__expiry CHECK (expires_at > issued_at);

ALTER TABLE security.company_membership
  ADD CONSTRAINT pk_company_membership PRIMARY KEY (company_membership_id),
  ADD CONSTRAINT fk_cm__company FOREIGN KEY (company_id)
    REFERENCES core.company(company_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_cm__login_account FOREIGN KEY (login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_cm__source_request FOREIGN KEY (source_provisioning_request_id)
    REFERENCES security.user_provisioning_request(user_provisioning_request_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT ck_cm__status CHECK (status IN ('INVITED','ACTIVE','SUSPENDED','ENDED')),
  ADD CONSTRAINT ck_cm__period CHECK (effective_to IS NULL OR effective_to > effective_from);

ALTER TABLE security.login_account_preference
  ADD CONSTRAINT pk_login_account_preference PRIMARY KEY (login_account_id),
  ADD CONSTRAINT fk_lap__login_account FOREIGN KEY (login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_lap__last_company FOREIGN KEY (last_selected_company_id)
    REFERENCES core.company(company_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT ck_lap__language_nonblank CHECK (
    preferred_language_code IS NULL OR btrim(preferred_language_code) <> ''
  ),
  ADD CONSTRAINT ck_lap__timezone_nonblank CHECK (
    preferred_time_zone IS NULL OR btrim(preferred_time_zone) <> ''
  );

ALTER TABLE security.company_auth_policy
  ADD CONSTRAINT pk_company_auth_policy PRIMARY KEY (company_id),
  ADD CONSTRAINT fk_cap__company FOREIGN KEY (company_id)
    REFERENCES core.company(company_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT ck_cap__aal CHECK (required_aal IN ('aal1','aal2')),
  ADD CONSTRAINT ck_cap__status CHECK (status IN ('ACTIVE','DISABLED')),
  ADD CONSTRAINT ck_cap__idle_timeout CHECK (
    session_idle_timeout_seconds IS NULL OR session_idle_timeout_seconds > 0
  ),
  ADD CONSTRAINT ck_cap__absolute_timeout CHECK (
    session_absolute_timeout_seconds IS NULL OR session_absolute_timeout_seconds > 0
  ),
  ADD CONSTRAINT ck_cap__invitation_ttl CHECK (
    invitation_ttl_seconds IS NULL OR invitation_ttl_seconds > 0
  );

ALTER TABLE security.role_definition
  ADD CONSTRAINT pk_role_definition PRIMARY KEY (role_definition_id),
  ADD CONSTRAINT fk_rd__owner_company FOREIGN KEY (owner_company_id)
    REFERENCES core.company(company_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT ck_rd__role_code_nonblank CHECK (btrim(role_code) <> ''),
  ADD CONSTRAINT ck_rd__role_name_nonblank CHECK (btrim(role_name) <> ''),
  ADD CONSTRAINT ck_rd__module_nonblank CHECK (module_code IS NULL OR btrim(module_code) <> ''),
  ADD CONSTRAINT ck_rd__scope CHECK (scope_type IN ('system','company')),
  ADD CONSTRAINT ck_rd__category CHECK (
    role_category IN ('administrative','business','approval','audit','system','service')
  ),
  ADD CONSTRAINT ck_rd__origin CHECK (
    role_origin IN ('SYSTEM_BUILTIN','MODULE_BUILTIN','COMPANY_CUSTOM')
  ),
  ADD CONSTRAINT ck_rd__status CHECK (status IN ('ACTIVE','DISABLED','DEPRECATED','RETIRED')),
  ADD CONSTRAINT ck_rd__origin_scope_owner CHECK (
    (
      role_origin = 'COMPANY_CUSTOM'
      AND scope_type = 'company'
      AND owner_company_id IS NOT NULL
    )
    OR
    (
      role_origin <> 'COMPANY_CUSTOM'
      AND owner_company_id IS NULL
    )
  ),
  ADD CONSTRAINT ck_rd__module_origin CHECK (
    role_origin <> 'MODULE_BUILTIN' OR module_code IS NOT NULL
  ),
  ADD CONSTRAINT ck_rd__reserved_custom_code CHECK (
    role_origin <> 'COMPANY_CUSTOM'
    OR upper(btrim(role_code)) NOT IN (
      'COMPANY_SYSTEM_ADMIN','COMPANY_ADMIN','COMPANY_STAFF'
    )
  );

ALTER TABLE security.permission_definition
  ADD CONSTRAINT pk_permission_definition PRIMARY KEY (permission_definition_id),
  ADD CONSTRAINT ck_pd__resource_nonblank CHECK (btrim(resource_code) <> ''),
  ADD CONSTRAINT ck_pd__action_nonblank CHECK (btrim(action_code) <> ''),
  ADD CONSTRAINT ck_pd__module_nonblank CHECK (module_code IS NULL OR btrim(module_code) <> ''),
  ADD CONSTRAINT ck_pd__status CHECK (status IN ('ACTIVE','DISABLED','DEPRECATED','RETIRED'));

ALTER TABLE security.role_permission
  ADD CONSTRAINT pk_role_permission PRIMARY KEY (role_permission_id),
  ADD CONSTRAINT fk_rp__role FOREIGN KEY (role_definition_id)
    REFERENCES security.role_definition(role_definition_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_rp__permission FOREIGN KEY (permission_definition_id)
    REFERENCES security.permission_definition(permission_definition_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_rp__granted_by FOREIGN KEY (granted_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT ck_rp__status CHECK (status IN ('ACTIVE','ENDED')),
  ADD CONSTRAINT ck_rp__period CHECK (effective_to IS NULL OR effective_to > effective_from);

ALTER TABLE security.login_account_role_assignment
  ADD CONSTRAINT pk_login_account_role_assignment PRIMARY KEY (login_account_role_assignment_id),
  ADD CONSTRAINT fk_lara__login_account FOREIGN KEY (login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_lara__role FOREIGN KEY (role_definition_id)
    REFERENCES security.role_definition(role_definition_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_lara__granted_by FOREIGN KEY (granted_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT ck_lara__status CHECK (status IN ('ACTIVE','ENDED')),
  ADD CONSTRAINT ck_lara__period CHECK (effective_to IS NULL OR effective_to > effective_from);

ALTER TABLE security.membership_role_assignment
  ADD CONSTRAINT pk_membership_role_assignment PRIMARY KEY (membership_role_assignment_id),
  ADD CONSTRAINT fk_mra__membership FOREIGN KEY (company_membership_id)
    REFERENCES security.company_membership(company_membership_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_mra__role FOREIGN KEY (role_definition_id)
    REFERENCES security.role_definition(role_definition_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_mra__granted_by FOREIGN KEY (granted_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT ck_mra__status CHECK (status IN ('ACTIVE','ENDED')),
  ADD CONSTRAINT ck_mra__period CHECK (effective_to IS NULL OR effective_to > effective_from);

ALTER TABLE security.service_identity
  ADD CONSTRAINT pk_service_identity PRIMARY KEY (service_identity_id),
  ADD CONSTRAINT uq_si__service_code UNIQUE (service_code),
  ADD CONSTRAINT ck_si__service_code_nonblank CHECK (btrim(service_code) <> ''),
  ADD CONSTRAINT ck_si__display_name_nonblank CHECK (btrim(display_name) <> ''),
  ADD CONSTRAINT ck_si__type CHECK (service_identity_type IN ('AI_WORKER','SERVICE')),
  ADD CONSTRAINT ck_si__status CHECK (
    status IN ('PROVISIONED','ACTIVE','SUSPENDED','DISABLED','RETIRED')
  ),
  ADD CONSTRAINT ck_si__auth_ver CHECK (authorization_version > 0);

ALTER TABLE security.service_credential
  ADD CONSTRAINT pk_service_credential PRIMARY KEY (service_credential_id),
  ADD CONSTRAINT fk_sc__identity FOREIGN KEY (service_identity_id)
    REFERENCES security.service_identity(service_identity_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_sc__rotated_from FOREIGN KEY (rotated_from_service_credential_id)
    REFERENCES security.service_credential(service_credential_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT uq_sc__credential_ref UNIQUE (credential_reference),
  ADD CONSTRAINT ck_sc__type_nonblank CHECK (btrim(credential_type) <> ''),
  ADD CONSTRAINT ck_sc__ref_nonblank CHECK (btrim(credential_reference) <> ''),
  ADD CONSTRAINT ck_sc__status CHECK (status IN ('ACTIVE','REVOKED','EXPIRED')),
  ADD CONSTRAINT ck_sc__period CHECK (expires_at IS NULL OR expires_at > valid_from),
  ADD CONSTRAINT ck_sc__not_self_rotated CHECK (
    rotated_from_service_credential_id IS NULL
    OR rotated_from_service_credential_id <> service_credential_id
  );

ALTER TABLE security.service_company_access
  ADD CONSTRAINT pk_service_company_access PRIMARY KEY (service_company_access_id),
  ADD CONSTRAINT fk_sca__identity FOREIGN KEY (service_identity_id)
    REFERENCES security.service_identity(service_identity_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_sca__company FOREIGN KEY (company_id)
    REFERENCES core.company(company_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT ck_sca__status CHECK (status IN ('ACTIVE','SUSPENDED','ENDED')),
  ADD CONSTRAINT ck_sca__period CHECK (effective_to IS NULL OR effective_to > effective_from);

ALTER TABLE security.service_role_assignment
  ADD CONSTRAINT pk_service_role_assignment PRIMARY KEY (service_role_assignment_id),
  ADD CONSTRAINT fk_sra__identity FOREIGN KEY (service_identity_id)
    REFERENCES security.service_identity(service_identity_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_sra__company_access FOREIGN KEY (service_company_access_id)
    REFERENCES security.service_company_access(service_company_access_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_sra__role FOREIGN KEY (role_definition_id)
    REFERENCES security.role_definition(role_definition_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT fk_sra__granted_by FOREIGN KEY (granted_by_login_account_id)
    REFERENCES security.login_account(login_account_id)
    ON UPDATE NO ACTION ON DELETE NO ACTION NOT DEFERRABLE INITIALLY IMMEDIATE,
  ADD CONSTRAINT ck_sra__status CHECK (status IN ('ACTIVE','ENDED')),
  ADD CONSTRAINT ck_sra__period CHECK (effective_to IS NULL OR effective_to > effective_from);

CREATE INDEX ix_lib__login_account
  ON security.login_identity_binding(login_account_id);

CREATE UNIQUE INDEX ux_lib__active_account_provider
  ON security.login_identity_binding(login_account_id, authentication_provider_code)
  WHERE binding_status = 'ACTIVE';

CREATE UNIQUE INDEX ux_lib__active_primary_account
  ON security.login_identity_binding(login_account_id)
  WHERE binding_status = 'ACTIVE' AND is_primary = true;

CREATE INDEX ix_upr__company_status
  ON security.user_provisioning_request(company_id,status);

CREATE UNIQUE INDEX ux_upr__open_company_identifier
  ON security.user_provisioning_request(company_id,normalized_requested_login_identifier)
  WHERE status IN ('PENDING','APPROVED');

CREATE INDEX ix_as__account_status
  ON security.authenticated_session(login_account_id,status);

CREATE INDEX ix_cm__account_status
  ON security.company_membership(login_account_id,status);

CREATE INDEX ix_cm__company_status
  ON security.company_membership(company_id,status);

CREATE UNIQUE INDEX ux_cm__open_company_account
  ON security.company_membership(company_id,login_account_id)
  WHERE effective_to IS NULL AND status IN ('INVITED','ACTIVE','SUSPENDED');

CREATE UNIQUE INDEX ux_rd__builtin_role_code
  ON security.role_definition(role_code)
  WHERE owner_company_id IS NULL;

CREATE UNIQUE INDEX ux_rd__company_role_code
  ON security.role_definition(owner_company_id,role_code)
  WHERE owner_company_id IS NOT NULL;

CREATE UNIQUE INDEX ux_pd__global_resource_action
  ON security.permission_definition(resource_code,action_code)
  WHERE module_code IS NULL;

CREATE UNIQUE INDEX ux_pd__module_resource_action
  ON security.permission_definition(module_code,resource_code,action_code)
  WHERE module_code IS NOT NULL;

CREATE INDEX ix_rp__role_status
  ON security.role_permission(role_definition_id,status);

CREATE INDEX ix_rp__permission_status
  ON security.role_permission(permission_definition_id,status);

CREATE UNIQUE INDEX ux_rp__open_role_permission
  ON security.role_permission(role_definition_id,permission_definition_id)
  WHERE status = 'ACTIVE' AND effective_to IS NULL;

CREATE INDEX ix_lara__account_status
  ON security.login_account_role_assignment(login_account_id,status);

CREATE INDEX ix_lara__role_status
  ON security.login_account_role_assignment(role_definition_id,status);

CREATE UNIQUE INDEX ux_lara__open_account_role
  ON security.login_account_role_assignment(login_account_id,role_definition_id)
  WHERE status = 'ACTIVE' AND effective_to IS NULL;

CREATE INDEX ix_mra__membership_status
  ON security.membership_role_assignment(company_membership_id,status);

CREATE INDEX ix_mra__role_status
  ON security.membership_role_assignment(role_definition_id,status);

CREATE UNIQUE INDEX ux_mra__open_membership_role
  ON security.membership_role_assignment(company_membership_id,role_definition_id)
  WHERE status = 'ACTIVE' AND effective_to IS NULL;

CREATE INDEX ix_sc__identity_status
  ON security.service_credential(service_identity_id,status);

CREATE INDEX ix_sca__identity_company_status
  ON security.service_company_access(service_identity_id,company_id,status);

CREATE UNIQUE INDEX ux_sca__open_identity_company
  ON security.service_company_access(service_identity_id,company_id)
  WHERE effective_to IS NULL AND status IN ('ACTIVE','SUSPENDED');

CREATE INDEX ix_sra__identity_status
  ON security.service_role_assignment(service_identity_id,status);

CREATE INDEX ix_sra__role_status
  ON security.service_role_assignment(role_definition_id,status);

CREATE UNIQUE INDEX ux_sra__open_system_role
  ON security.service_role_assignment(service_identity_id,role_definition_id)
  WHERE status = 'ACTIVE'
    AND effective_to IS NULL
    AND service_company_access_id IS NULL;

CREATE UNIQUE INDEX ux_sra__open_company_role
  ON security.service_role_assignment(
    service_identity_id,service_company_access_id,role_definition_id
  )
  WHERE status = 'ACTIVE'
    AND effective_to IS NULL
    AND service_company_access_id IS NOT NULL;

COMMIT;
