export const MASTER_DOMAINS = new Set([
  "business_partner",
  "customer",
  "supplier",
  "contact_person",
  "item",
  "product",
  "item_category",
  "product_family",
  "unit_of_measure",
  "unit_of_measure_conversion",
  "address",
  "location",
  "site",
  "plant_reference",
  "warehouse_reference",
  "company",
  "legal_entity",
  "organization_unit",
  "department",
  "position",
  "cost_center",
  "profit_center"
]);

export const MASTER_STATUSES = new Set([
  "draft",
  "review_pending",
  "active",
  "inactive",
  "blocked",
  "pending_review",
  "duplicate_candidate",
  "merged",
  "split",
  "deprecated",
  "cancelled",
  "superseded"
]);

export const ACKNOWLEDGEMENT_STATUSES = new Set([
  "pending",
  "acknowledged",
  "acknowledged_with_warning",
  "rejected",
  "held_for_review",
  "failed",
  "superseded"
]);

export const IMPACT_TYPES = new Set([
  "open_transaction_impact",
  "extension_conflict",
  "deactivation_impact",
  "merge_split_impact",
  "hierarchy_change_impact",
  "reporting_dimension_impact",
  "policy_mapping_impact"
]);

export const RESULT_CODES = {
  MASTER_DRAFT_CREATED: "MASTER_DRAFT_CREATED",
  MASTER_DRAFT_UPDATED: "MASTER_DRAFT_UPDATED",
  MASTER_VERSION_CREATED: "MASTER_VERSION_CREATED",
  MASTER_RECORD_ACTIVATED: "MASTER_RECORD_ACTIVATED",
  MASTER_RECORD_DEACTIVATION_SCHEDULED: "MASTER_RECORD_DEACTIVATION_SCHEDULED",
  MASTER_IDENTIFIER_ADDED: "MASTER_IDENTIFIER_ADDED",
  MASTER_IDENTIFIER_UPDATED: "MASTER_IDENTIFIER_UPDATED",
  BUSINESS_PARTNER_ROLE_ASSIGNED: "BUSINESS_PARTNER_ROLE_ASSIGNED",
  BUSINESS_PARTNER_ROLE_ENDED: "BUSINESS_PARTNER_ROLE_ENDED",
  PUBLICATION_PACKAGE_CREATED: "PUBLICATION_PACKAGE_CREATED",
  PUBLICATION_PACKAGE_PUBLISHED: "PUBLICATION_PACKAGE_PUBLISHED",
  PUBLICATION_ACKNOWLEDGED: "PUBLICATION_ACKNOWLEDGED",
  IMPACT_REVIEW_REGISTERED: "IMPACT_REVIEW_REGISTERED",
  MASTER_RECORD_LISTED: "MASTER_RECORD_LISTED",
  MASTER_RECORD_READ: "MASTER_RECORD_READ",
  BI_SNAPSHOT_READ: "BI_SNAPSHOT_READ",
  VALIDATION_FAILED: "VALIDATION_FAILED",
  POLICY_BLOCKED: "POLICY_BLOCKED",
  NOT_FOUND: "NOT_FOUND"
};

export function makeError(errorCode, fieldPath, message, details = {}) {
  return {
    error_code: errorCode,
    error_level: "error",
    field_path: fieldPath,
    message,
    details
  };
}

export function makeWarning(warningCode, fieldPath, message, details = {}) {
  return {
    warning_code: warningCode,
    warning_level: "warning",
    field_path: fieldPath,
    message,
    details
  };
}

export function isObject(value) {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

export function validateCommonWriteEnvelope(body) {
  const errors = [];

  if (!isObject(body)) {
    return [makeError("INVALID_SCHEMA", "$", "request body must be an object")];
  }

  if (!body.request_id) errors.push(makeError("INVALID_SCHEMA", "request_id", "request_id is required"));
  if (!body.company_id) errors.push(makeError("INVALID_SCHEMA", "company_id", "company_id is required"));
  if (!isObject(body.actor)) errors.push(makeError("INVALID_SCHEMA", "actor", "actor is required"));
  if (isObject(body.actor)) {
    if (!body.actor.actor_id) errors.push(makeError("INVALID_SCHEMA", "actor.actor_id", "actor_id is required"));
    if (!body.actor.actor_type) errors.push(makeError("INVALID_SCHEMA", "actor.actor_type", "actor_type is required"));
    if (!body.actor.source_module) errors.push(makeError("INVALID_SCHEMA", "actor.source_module", "source_module is required"));
  }
  if (!body.idempotency_key) errors.push(makeError("IDEMPOTENCY_KEY_REQUIRED", "idempotency_key", "idempotency_key is required"));
  if (!body.request_reason) errors.push(makeError("INVALID_SCHEMA", "request_reason", "request_reason is required"));
  if (!isObject(body.payload)) errors.push(makeError("INVALID_SCHEMA", "payload", "payload is required"));

  return errors;
}

export function validateMasterDomain(domain, fieldPath = "master_domain") {
  if (!MASTER_DOMAINS.has(domain)) {
    return [makeError("MASTER_DOMAIN_UNSUPPORTED", fieldPath, "unsupported master_domain", { value: domain })];
  }
  return [];
}

export function validateLineage(payload) {
  if (!isObject(payload?.lineage) || !payload.lineage.lineage_reference) {
    return [makeError("INVALID_SCHEMA", "payload.lineage.lineage_reference", "lineage_reference is required")];
  }
  return [];
}

export function validateCreateDraftPayload(body, pathDomain) {
  const errors = validateCommonWriteEnvelope(body);
  if (errors.length > 0) return errors;

  const payload = body.payload;
  errors.push(...validateMasterDomain(pathDomain, "path.master_domain"));
  errors.push(...validateMasterDomain(payload.master_domain, "payload.master_domain"));

  if (payload.master_domain !== pathDomain) {
    errors.push(makeError("MASTER_DOMAIN_UNSUPPORTED", "payload.master_domain", "path master_domain and payload master_domain must match"));
  }
  if (!payload.code) errors.push(makeError("INVALID_SCHEMA", "payload.code", "code is required"));
  if (!payload.name) errors.push(makeError("INVALID_SCHEMA", "payload.name", "name is required"));
  if (payload.status && payload.status !== "draft") {
    errors.push(makeError("MASTER_STATUS_INVALID", "payload.status", "create draft status must be draft"));
  }
  if (!payload.effective_from) errors.push(makeError("EFFECTIVE_DATE_INVALID", "payload.effective_from", "effective_from is required"));
  errors.push(...validateLineage(payload));

  return errors;
}

export function validateUpdateDraftPayload(body, pathDomain, masterRecordId) {
  const errors = validateCommonWriteEnvelope(body);
  if (errors.length > 0) return errors;

  const payload = body.payload;
  errors.push(...validateMasterDomain(pathDomain, "path.master_domain"));
  if (payload.master_domain !== pathDomain) {
    errors.push(makeError("MASTER_DOMAIN_UNSUPPORTED", "payload.master_domain", "path master_domain and payload master_domain must match"));
  }
  if (payload.master_record_id !== masterRecordId) {
    errors.push(makeError("MASTER_RECORD_NOT_FOUND", "payload.master_record_id", "path and payload master_record_id must match"));
  }
  if (!payload.expected_master_version_id) {
    errors.push(makeError("MASTER_VERSION_NOT_FOUND", "payload.expected_master_version_id", "expected_master_version_id is required"));
  }
  if (!isObject(payload.patch_data)) {
    errors.push(makeError("INVALID_SCHEMA", "payload.patch_data", "patch_data is required"));
  }
  errors.push(...validateLineage(payload));

  return errors;
}

export function validateCreateVersionPayload(body, pathDomain, masterRecordId) {
  const errors = validateCommonWriteEnvelope(body);
  if (errors.length > 0) return errors;

  const payload = body.payload;
  errors.push(...validateMasterDomain(pathDomain, "path.master_domain"));
  if (payload.master_domain !== pathDomain) errors.push(makeError("MASTER_DOMAIN_UNSUPPORTED", "payload.master_domain", "path and payload domain must match"));
  if (payload.master_record_id !== masterRecordId) errors.push(makeError("MASTER_RECORD_NOT_FOUND", "payload.master_record_id", "path and payload record id must match"));
  if (!payload.base_master_version_id) errors.push(makeError("MASTER_VERSION_NOT_FOUND", "payload.base_master_version_id", "base_master_version_id is required"));
  if (!payload.new_effective_from) errors.push(makeError("EFFECTIVE_DATE_INVALID", "payload.new_effective_from", "new_effective_from is required"));
  if (!isObject(payload.changed_fields)) errors.push(makeError("INVALID_SCHEMA", "payload.changed_fields", "changed_fields is required"));
  errors.push(...validateLineage(payload));

  return errors;
}

export function validateActivationPayload(body, pathDomain, masterRecordId) {
  const errors = validateCommonWriteEnvelope(body);
  if (errors.length > 0) return errors;

  const payload = body.payload;
  errors.push(...validateMasterDomain(pathDomain, "path.master_domain"));
  if (payload.master_domain !== pathDomain) errors.push(makeError("MASTER_DOMAIN_UNSUPPORTED", "payload.master_domain", "path and payload domain must match"));
  if (payload.master_record_id !== masterRecordId) errors.push(makeError("MASTER_RECORD_NOT_FOUND", "payload.master_record_id", "path and payload record id must match"));
  if (!payload.target_master_version_id) errors.push(makeError("MASTER_VERSION_NOT_FOUND", "payload.target_master_version_id", "target_master_version_id is required"));
  if (!payload.effective_from) errors.push(makeError("EFFECTIVE_DATE_INVALID", "payload.effective_from", "effective_from is required"));
  errors.push(...validateLineage(payload));

  return errors;
}

export function validateDeactivationPayload(body, pathDomain, masterRecordId) {
  const errors = validateCommonWriteEnvelope(body);
  if (errors.length > 0) return errors;

  const payload = body.payload;
  errors.push(...validateMasterDomain(pathDomain, "path.master_domain"));
  if (payload.master_domain !== pathDomain) errors.push(makeError("MASTER_DOMAIN_UNSUPPORTED", "payload.master_domain", "path and payload domain must match"));
  if (payload.master_record_id !== masterRecordId) errors.push(makeError("MASTER_RECORD_NOT_FOUND", "payload.master_record_id", "path and payload record id must match"));
  if (!payload.expected_master_version_id) errors.push(makeError("MASTER_VERSION_NOT_FOUND", "payload.expected_master_version_id", "expected_master_version_id is required"));
  if (!payload.deactivate_effective_from) errors.push(makeError("EFFECTIVE_DATE_INVALID", "payload.deactivate_effective_from", "deactivate_effective_from is required"));
  errors.push(...validateLineage(payload));

  return errors;
}

export function validatePublicationPayload(body) {
  const errors = validateCommonWriteEnvelope(body);
  if (errors.length > 0) return errors;

  const payload = body.payload;
  errors.push(...validateMasterDomain(payload.master_domain, "payload.master_domain"));
  if (!payload.publication_type) errors.push(makeError("INVALID_SCHEMA", "payload.publication_type", "publication_type is required"));
  if (!Array.isArray(payload.master_record_reference_set)) errors.push(makeError("INVALID_SCHEMA", "payload.master_record_reference_set", "master_record_reference_set is required"));
  if (!Array.isArray(payload.target_module_set)) errors.push(makeError("PUBLICATION_TARGET_INVALID", "payload.target_module_set", "target_module_set is required"));
  errors.push(...validateLineage(payload));

  return errors;
}

export function validateAcknowledgementPayload(body, publicationPackageId) {
  const errors = validateCommonWriteEnvelope(body);
  if (errors.length > 0) return errors;

  const payload = body.payload;
  if (payload.publication_package_id !== publicationPackageId) {
    errors.push(makeError("PUBLICATION_TARGET_INVALID", "payload.publication_package_id", "path and payload publication_package_id must match"));
  }
  if (!payload.target_module) errors.push(makeError("ACKNOWLEDGEMENT_TARGET_INVALID", "payload.target_module", "target_module is required"));
  if (!ACKNOWLEDGEMENT_STATUSES.has(payload.acknowledgement_status)) {
    errors.push(makeError("VALIDATION_FAILED", "payload.acknowledgement_status", "unsupported acknowledgement_status"));
  }
  if (payload.acknowledgement_status === "rejected" && !payload.rejection_reason_code) {
    errors.push(makeError("VALIDATION_FAILED", "payload.rejection_reason_code", "rejection_reason_code is required when rejected"));
  }
  errors.push(...validateLineage(payload));

  return errors;
}

export function validateImpactPayload(body, publicationPackageId) {
  const errors = validateCommonWriteEnvelope(body);
  if (errors.length > 0) return errors;

  const payload = body.payload;
  if (payload.publication_package_id !== publicationPackageId) {
    errors.push(makeError("PUBLICATION_TARGET_INVALID", "payload.publication_package_id", "path and payload publication_package_id must match"));
  }
  if (!payload.target_module) errors.push(makeError("PUBLICATION_TARGET_INVALID", "payload.target_module", "target_module is required"));
  if (!IMPACT_TYPES.has(payload.impact_type)) errors.push(makeError("VALIDATION_FAILED", "payload.impact_type", "unsupported impact_type"));
  if (!payload.recommended_action) errors.push(makeError("VALIDATION_FAILED", "payload.recommended_action", "recommended_action is required"));
  errors.push(...validateLineage(payload));

  return errors;
}
