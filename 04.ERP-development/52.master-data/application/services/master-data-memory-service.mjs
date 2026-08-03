import {
  RESULT_CODES,
  makeWarning
} from "../../domain/validation/master-data-api-contract.mjs";

const FIXED_IDS = {
  defaultRecord: "00000000-0000-4000-8000-100000000001",
  defaultVersion: "00000000-0000-4000-8000-200000000001",
  newVersion: "00000000-0000-4000-8000-200000000002",
  publication: "00000000-0000-4000-8000-300000000001",
  identifier: "00000000-0000-4000-8000-400000000001",
  roleAssignment: "00000000-0000-4000-8000-600000000001",
  impactReview: "00000000-0000-4000-8000-700000000001"
};

export function commonResponse(body, overrides = {}) {
  return {
    request_id: body?.request_id ?? "req_generated",
    company_id: body?.company_id ?? "00000000-0000-4000-8000-000000000001",
    result_status: "accepted",
    result_code: overrides.result_code ?? "ACCEPTED",
    master_domain: overrides.master_domain ?? body?.payload?.master_domain ?? null,
    master_record_id: overrides.master_record_id ?? body?.payload?.master_record_id ?? FIXED_IDS.defaultRecord,
    master_version_id: overrides.master_version_id ?? body?.payload?.target_master_version_id ?? body?.payload?.expected_master_version_id ?? FIXED_IDS.defaultVersion,
    publication_package_id: overrides.publication_package_id ?? null,
    validation_errors: [],
    warnings: overrides.warnings ?? [],
    lineage: body?.payload?.lineage ?? {
      lineage_reference: "lin_generated",
      source_change_request_id: null,
      approval_reference: null
    },
    responded_at: new Date().toISOString()
  };
}

export function validationErrorResponse(requestId, companyId, errors) {
  return {
    request_id: requestId ?? "req_validation_error",
    company_id: companyId ?? null,
    result_status: "validation_error",
    result_code: RESULT_CODES.VALIDATION_FAILED,
    master_domain: null,
    master_record_id: null,
    master_version_id: null,
    publication_package_id: null,
    validation_errors: errors,
    warnings: [],
    lineage: null,
    responded_at: new Date().toISOString()
  };
}

export function createDraft(body, pathDomain) {
  return {
    ...commonResponse(body, {
      result_code: RESULT_CODES.MASTER_DRAFT_CREATED,
      master_domain: pathDomain,
      master_record_id: FIXED_IDS.defaultRecord,
      master_version_id: FIXED_IDS.defaultVersion
    }),
    master_status: "draft"
  };
}

export function updateDraft(body, pathDomain, masterRecordId) {
  return {
    ...commonResponse(body, {
      result_code: RESULT_CODES.MASTER_DRAFT_UPDATED,
      master_domain: pathDomain,
      master_record_id: masterRecordId,
      master_version_id: body.payload.expected_master_version_id
    }),
    master_status: "draft"
  };
}

export function createVersion(body, pathDomain, masterRecordId) {
  return {
    ...commonResponse(body, {
      result_code: RESULT_CODES.MASTER_VERSION_CREATED,
      master_domain: pathDomain,
      master_record_id: masterRecordId,
      master_version_id: FIXED_IDS.newVersion,
      warnings: [
        makeWarning(
          "CONSUMER_ACKNOWLEDGEMENT_PENDING",
          "payload.changed_fields",
          "active source module consumers may need publication acknowledgement",
          { target_module_candidates: ["03.crm", "01.sales", "05.billing"] }
        )
      ]
    }),
    previous_master_version_id: body.payload.base_master_version_id,
    master_status: "review_pending",
    publication_required: true
  };
}

export function activate(body, pathDomain, masterRecordId) {
  return {
    ...commonResponse(body, {
      result_code: RESULT_CODES.MASTER_RECORD_ACTIVATED,
      master_domain: pathDomain,
      master_record_id: masterRecordId,
      master_version_id: body.payload.target_master_version_id,
      publication_package_id: body.payload.create_publication_package ? FIXED_IDS.publication : null
    }),
    master_status: "active"
  };
}

export function deactivate(body, pathDomain, masterRecordId) {
  return {
    ...commonResponse(body, {
      result_code: RESULT_CODES.MASTER_RECORD_DEACTIVATION_SCHEDULED,
      master_domain: pathDomain,
      master_record_id: masterRecordId,
      master_version_id: body.payload.expected_master_version_id,
      publication_package_id: body.payload.create_publication_package ? FIXED_IDS.publication : null,
      warnings: body.payload.impact_review_required
        ? [makeWarning("IMPACT_REVIEW_RECOMMENDED", "payload.master_record_id", "open source module references may exist", { target_module_candidates: body.payload.target_module_set ?? [] })]
        : []
    }),
    master_status: "inactive",
    impact_review_required: Boolean(body.payload.impact_review_required)
  };
}

export function createPublication(body) {
  return {
    ...commonResponse(body, {
      result_code: RESULT_CODES.PUBLICATION_PACKAGE_CREATED,
      master_domain: body.payload.master_domain,
      publication_package_id: FIXED_IDS.publication
    }),
    publication_status: "building",
    publication_line_count: body.payload.publication_line_set?.length ?? 0,
    target_module_set: body.payload.target_module_set
  };
}

export function publishPublication(body, publicationPackageId) {
  return {
    ...commonResponse(body, {
      result_code: RESULT_CODES.PUBLICATION_PACKAGE_PUBLISHED,
      publication_package_id: publicationPackageId
    }),
    publication_status: "published",
    target_acknowledgement_status_set: [
      { target_module: "03.crm", acknowledgement_status: "pending" },
      { target_module: "01.sales", acknowledgement_status: "pending" }
    ]
  };
}

export function acknowledgePublication(body, publicationPackageId) {
  return {
    ...commonResponse(body, {
      result_code: RESULT_CODES.PUBLICATION_ACKNOWLEDGED,
      publication_package_id: publicationPackageId
    }),
    target_module: body.payload.target_module,
    acknowledgement_status: body.payload.acknowledgement_status
  };
}

export function registerImpactReview(body, publicationPackageId) {
  return {
    ...commonResponse(body, {
      result_code: RESULT_CODES.IMPACT_REVIEW_REGISTERED,
      publication_package_id: publicationPackageId
    }),
    impact_review_id: FIXED_IDS.impactReview,
    target_module: body.payload.target_module,
    impact_status: body.payload.impact_status ?? "open"
  };
}

export function listMasters(masterDomain, query) {
  return {
    request_id: "req_read_generated",
    company_id: query.get("company_id") ?? "00000000-0000-4000-8000-000000000001",
    result_status: "accepted",
    result_code: RESULT_CODES.MASTER_RECORD_LISTED,
    master_domain: masterDomain,
    items: [
      {
        master_record_id: FIXED_IDS.defaultRecord,
        current_master_version_id: FIXED_IDS.defaultVersion,
        code: `${masterDomain.toUpperCase()}-000001`,
        name: `Sample ${masterDomain}`,
        display_name: `Sample ${masterDomain}`,
        master_status: "active",
        effective_from: "2026-04-29",
        effective_to: null,
        primary_identifier: {
          identifier_type: `internal_${masterDomain}_code`,
          identifier_value: `${masterDomain.toUpperCase()}-000001`
        }
      }
    ],
    next_cursor: null,
    validation_errors: [],
    warnings: [],
    responded_at: new Date().toISOString()
  };
}

export function getSourceExtensionMatrix() {
  return {
    request_id: "req_source_extension_matrix_generated",
    company_id: "00000000-0000-4000-8000-000000000001",
    result_status: "accepted",
    items: [
      {
        source_module: "03.crm",
        extension_owner: "03.crm",
        master_domain_set: ["business_partner", "customer", "contact_person"],
        extension_object_set: ["crm_account_profile", "crm_contact_profile", "crm_account_contact_relationship", "crm_interaction"],
        ownership_rule: "source extension only; shared identity remains 52.master-data"
      },
      {
        source_module: "10.purchase",
        extension_owner: "10.purchase",
        master_domain_set: ["supplier", "item", "unit_of_measure"],
        extension_object_set: ["purchase_order", "supplier_invoice_matching", "purchase_supplier_claim"],
        ownership_rule: "commercial purchase truth remains 10.purchase"
      }
    ],
    validation_errors: [],
    warnings: [],
    responded_at: new Date().toISOString()
  };
}

export function getBiSnapshot(masterDomain, query) {
  return {
    request_id: "req_bi_snapshot_generated",
    company_id: query.get("company_id") ?? "00000000-0000-4000-8000-000000000001",
    result_status: "accepted",
    result_code: RESULT_CODES.BI_SNAPSHOT_READ,
    master_domain: masterDomain,
    snapshot_at: query.get("snapshot_at") ?? new Date().toISOString(),
    items: [
      {
        master_record_id: FIXED_IDS.defaultRecord,
        master_version_id: FIXED_IDS.defaultVersion,
        code: `${masterDomain.toUpperCase()}-000001`,
        name: `Sample ${masterDomain}`,
        status: "active",
        effective_from: "2026-04-29",
        effective_to: null,
        dimension_attributes: {
          source: "mock_no_db"
        }
      }
    ],
    next_cursor: null,
    validation_errors: [],
    warnings: [],
    responded_at: new Date().toISOString()
  };
}
