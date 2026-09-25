-- 004_ERP_LOGIN_AUTH_RLS_GRANTS.sql
-- Canonical: afcb1f5e3a02b4363d2d8e13a18ba2d8f8b5d691
-- Compile source pack SHA256: 8bbed17f81532295d02c8753c8a828ff484f33fa426b85be643fc89e670e1555
-- Generated for review/application under explicit DB GO only.
-- Additive compatibility-first; no legacy destructive drop unless explicitly defined.

BEGIN;

ALTER TABLE security.login_account ENABLE ROW LEVEL SECURITY;
ALTER TABLE security.login_identity_binding ENABLE ROW LEVEL SECURITY;
ALTER TABLE security.user_provisioning_request ENABLE ROW LEVEL SECURITY;
ALTER TABLE security.authenticated_session ENABLE ROW LEVEL SECURITY;
ALTER TABLE security.company_membership ENABLE ROW LEVEL SECURITY;
ALTER TABLE security.login_account_preference ENABLE ROW LEVEL SECURITY;
ALTER TABLE security.company_auth_policy ENABLE ROW LEVEL SECURITY;
ALTER TABLE security.role_definition ENABLE ROW LEVEL SECURITY;
ALTER TABLE security.permission_definition ENABLE ROW LEVEL SECURITY;
ALTER TABLE security.role_permission ENABLE ROW LEVEL SECURITY;
ALTER TABLE security.login_account_role_assignment ENABLE ROW LEVEL SECURITY;
ALTER TABLE security.membership_role_assignment ENABLE ROW LEVEL SECURITY;
ALTER TABLE security.service_identity ENABLE ROW LEVEL SECURITY;
ALTER TABLE security.service_credential ENABLE ROW LEVEL SECURITY;
ALTER TABLE security.service_company_access ENABLE ROW LEVEL SECURITY;
ALTER TABLE security.service_role_assignment ENABLE ROW LEVEL SECURITY;


REVOKE ALL ON SCHEMA security FROM PUBLIC;
REVOKE ALL ON SCHEMA security FROM anon;

REVOKE ALL ON ALL TABLES IN SCHEMA security FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA security FROM anon;
REVOKE ALL ON ALL TABLES IN SCHEMA security FROM authenticated;

REVOKE ALL ON ALL SEQUENCES IN SCHEMA security FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA security FROM anon;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA security FROM authenticated;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA security FROM PUBLIC;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA security FROM anon;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA security FROM authenticated;

GRANT USAGE ON SCHEMA security TO authenticated;
GRANT USAGE ON SCHEMA security TO service_role;

GRANT EXECUTE ON FUNCTION security.current_provider_session_reference() TO authenticated;
GRANT EXECUTE ON FUNCTION security.current_aal() TO authenticated;
GRANT EXECUTE ON FUNCTION security.current_login_account_id() TO authenticated;
GRANT EXECUTE ON FUNCTION security.current_authenticated_session_id() TO authenticated;
GRANT EXECUTE ON FUNCTION security.current_company_id() TO authenticated;
GRANT EXECUTE ON FUNCTION security.has_permission(text,text,text) TO authenticated;

GRANT EXECUTE ON FUNCTION security.current_provider_session_reference() TO service_role;
GRANT EXECUTE ON FUNCTION security.current_aal() TO service_role;
GRANT EXECUTE ON FUNCTION security.current_login_account_id() TO service_role;
GRANT EXECUTE ON FUNCTION security.current_authenticated_session_id() TO service_role;
GRANT EXECUTE ON FUNCTION security.current_company_id() TO service_role;
GRANT EXECUTE ON FUNCTION security.has_permission(text,text,text) TO service_role;

COMMIT;
