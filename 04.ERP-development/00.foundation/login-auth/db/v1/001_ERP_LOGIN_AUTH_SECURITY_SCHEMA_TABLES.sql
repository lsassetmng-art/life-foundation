-- 001_ERP_LOGIN_AUTH_SECURITY_SCHEMA_TABLES.sql
-- Canonical: afcb1f5e3a02b4363d2d8e13a18ba2d8f8b5d691
-- Compile source pack SHA256: 8bbed17f81532295d02c8753c8a828ff484f33fa426b85be643fc89e670e1555
-- Generated for review/application under explicit DB GO only.
-- Additive compatibility-first; no legacy destructive drop unless explicitly defined.

BEGIN;

CREATE SCHEMA IF NOT EXISTS security;

CREATE TABLE security.login_account (
  login_account_id uuid NOT NULL DEFAULT gen_random_uuid(),
  login_identifier text NOT NULL,
  normalized_login_identifier text NOT NULL,
  display_name text NULL,
  status text NOT NULL,
  authorization_version bigint NOT NULL DEFAULT 1,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  suspended_at timestamptz NULL,
  disabled_at timestamptz NULL
);

CREATE TABLE security.login_identity_binding (
  login_identity_binding_id uuid NOT NULL DEFAULT gen_random_uuid(),
  login_account_id uuid NOT NULL,
  authentication_provider_code text NOT NULL,
  authentication_subject_reference text NOT NULL,
  binding_status text NOT NULL,
  is_primary boolean NOT NULL DEFAULT true,
  bound_at timestamptz NOT NULL DEFAULT now(),
  revoked_at timestamptz NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE security.user_provisioning_request (
  user_provisioning_request_id uuid NOT NULL DEFAULT gen_random_uuid(),
  company_id uuid NOT NULL,
  provisioning_method text NOT NULL,
  requested_login_identifier text NOT NULL,
  normalized_requested_login_identifier text NOT NULL,
  applicant_provider_subject_reference text NULL,
  status text NOT NULL,
  requested_by_login_account_id uuid NULL,
  approved_by_login_account_id uuid NULL,
  rejected_by_login_account_id uuid NULL,
  provider_invitation_reference text NULL,
  completed_login_account_id uuid NULL,
  expires_at timestamptz NULL,
  completed_at timestamptz NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE security.authenticated_session (
  authenticated_session_id uuid NOT NULL DEFAULT gen_random_uuid(),
  login_account_id uuid NOT NULL,
  authentication_provider_code text NOT NULL,
  provider_session_reference text NOT NULL,
  status text NOT NULL,
  selected_company_id uuid NULL,
  authorization_version bigint NOT NULL,
  issued_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL,
  last_seen_at timestamptz NULL,
  revoked_at timestamptz NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE security.company_membership (
  company_membership_id uuid NOT NULL DEFAULT gen_random_uuid(),
  company_id uuid NOT NULL,
  login_account_id uuid NOT NULL,
  source_provisioning_request_id uuid NULL,
  status text NOT NULL,
  effective_from timestamptz NOT NULL DEFAULT now(),
  effective_to timestamptz NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE security.login_account_preference (
  login_account_id uuid NOT NULL,
  preferred_language_code text NULL,
  preferred_time_zone text NULL,
  last_selected_company_id uuid NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE security.company_auth_policy (
  company_id uuid NOT NULL,
  required_aal text NOT NULL DEFAULT 'aal1',
  session_idle_timeout_seconds integer NULL,
  session_absolute_timeout_seconds integer NULL,
  invitation_ttl_seconds integer NULL,
  status text NOT NULL DEFAULT 'ACTIVE',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE security.role_definition (
  role_definition_id uuid NOT NULL DEFAULT gen_random_uuid(),
  role_code text NOT NULL,
  role_name text NOT NULL,
  scope_type text NOT NULL,
  role_category text NOT NULL,
  module_code text NULL,
  role_origin text NOT NULL,
  owner_company_id uuid NULL,
  status text NOT NULL,
  is_reserved boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE security.permission_definition (
  permission_definition_id uuid NOT NULL DEFAULT gen_random_uuid(),
  module_code text NULL,
  resource_code text NOT NULL,
  action_code text NOT NULL,
  description text NULL,
  status text NOT NULL DEFAULT 'ACTIVE',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE security.role_permission (
  role_permission_id uuid NOT NULL DEFAULT gen_random_uuid(),
  role_definition_id uuid NOT NULL,
  permission_definition_id uuid NOT NULL,
  status text NOT NULL DEFAULT 'ACTIVE',
  effective_from timestamptz NOT NULL DEFAULT now(),
  effective_to timestamptz NULL,
  granted_by_login_account_id uuid NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE security.login_account_role_assignment (
  login_account_role_assignment_id uuid NOT NULL DEFAULT gen_random_uuid(),
  login_account_id uuid NOT NULL,
  role_definition_id uuid NOT NULL,
  status text NOT NULL DEFAULT 'ACTIVE',
  effective_from timestamptz NOT NULL DEFAULT now(),
  effective_to timestamptz NULL,
  granted_by_login_account_id uuid NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE security.membership_role_assignment (
  membership_role_assignment_id uuid NOT NULL DEFAULT gen_random_uuid(),
  company_membership_id uuid NOT NULL,
  role_definition_id uuid NOT NULL,
  status text NOT NULL DEFAULT 'ACTIVE',
  effective_from timestamptz NOT NULL DEFAULT now(),
  effective_to timestamptz NULL,
  granted_by_login_account_id uuid NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE security.service_identity (
  service_identity_id uuid NOT NULL DEFAULT gen_random_uuid(),
  service_code text NOT NULL,
  display_name text NOT NULL,
  service_identity_type text NOT NULL,
  status text NOT NULL,
  authorization_version bigint NOT NULL DEFAULT 1,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  suspended_at timestamptz NULL,
  disabled_at timestamptz NULL,
  retired_at timestamptz NULL
);

CREATE TABLE security.service_credential (
  service_credential_id uuid NOT NULL DEFAULT gen_random_uuid(),
  service_identity_id uuid NOT NULL,
  credential_type text NOT NULL,
  credential_reference text NOT NULL,
  status text NOT NULL,
  valid_from timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NULL,
  rotated_from_service_credential_id uuid NULL,
  revoked_at timestamptz NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE security.service_company_access (
  service_company_access_id uuid NOT NULL DEFAULT gen_random_uuid(),
  service_identity_id uuid NOT NULL,
  company_id uuid NOT NULL,
  status text NOT NULL,
  effective_from timestamptz NOT NULL DEFAULT now(),
  effective_to timestamptz NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE security.service_role_assignment (
  service_role_assignment_id uuid NOT NULL DEFAULT gen_random_uuid(),
  service_identity_id uuid NOT NULL,
  service_company_access_id uuid NULL,
  role_definition_id uuid NOT NULL,
  status text NOT NULL DEFAULT 'ACTIVE',
  effective_from timestamptz NOT NULL DEFAULT now(),
  effective_to timestamptz NULL,
  granted_by_login_account_id uuid NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

COMMIT;
