import { handleMasterDataFakeModeRoute } from "../api/routes/master-data-routes-fake-mode.mjs";

const context = {
  tenant_id: "adoption-tenant",
  user_id: "adoption-user",
  request_id: "adoption-request",
  correlation_id: "adoption-correlation",
  locale_code: "ja-jp"
};

async function call(method, pathname, extra = {}) {
  return handleMasterDataFakeModeRoute({
    method,
    pathname,
    context,
    query: extra.query ?? {},
    body: extra.body ?? {}
  });
}

function assertNoDb(response, label) {
  if (response.meta.db_connection !== false) {
    throw new Error(`${label}: db_connection must be false`);
  }
  if (response.meta.db_mutation !== false) {
    throw new Error(`${label}: db_mutation must be false`);
  }
  if (response.meta.adapter_mode !== "existing_route_skeleton_fake_mode") {
    throw new Error(`${label}: adapter mode mismatch`);
  }
}

function assertResponse(response, expectedStatus, expectedCode, label) {
  if (response.status_code !== expectedStatus) {
    throw new Error(`${label}: expected status ${expectedStatus}, got ${response.status_code}`);
  }
  if (response.result_code !== expectedCode) {
    throw new Error(`${label}: expected ${expectedCode}, got ${response.result_code}`);
  }
  assertNoDb(response, label);
}

assertResponse(await call("GET", "/health"), 200, "MASTER_DATA_FAKE_MODE_HEALTH_OK", "health");

assertResponse(
  await call("GET", "/erp/52-master-data/v1/masters/item", { query: { search: "item" } }),
  200,
  "MASTER_LIST_FAKE_OK",
  "master list"
);

assertResponse(
  await call("GET", "/erp/52-master-data/v1/masters/item/fake-item-001"),
  200,
  "MASTER_DETAIL_FAKE_OK",
  "master detail"
);

assertResponse(
  await call("GET", "/erp/52-master-data/v1/masters/item/missing-master"),
  404,
  "MASTER_DETAIL_FAKE_NOT_FOUND",
  "master missing"
);

assertResponse(
  await call("POST", "/erp/52-master-data/v1/masters/item/draft", {
    body: { master_code: "ITEM-ADOPT", display_name: "Adoption Item" }
  }),
  202,
  "MASTER_DRAFT_FAKE_ACCEPTED",
  "draft"
);

assertResponse(
  await call("POST", "/erp/52-master-data/v1/masters/item/fake-item-001/versions", {
    body: { expected_version: 3 }
  }),
  202,
  "MASTER_VERSION_FAKE_ACCEPTED",
  "version"
);

assertResponse(
  await call("PATCH", "/erp/52-master-data/v1/masters/item/fake-item-001/activate", {
    body: { reason: "adoption test" }
  }),
  202,
  "MASTER_ACTIVATE_FAKE_ACCEPTED",
  "activate"
);

assertResponse(
  await call("PATCH", "/erp/52-master-data/v1/masters/item/fake-item-001/deactivate", {
    body: { reason: "adoption test" }
  }),
  202,
  "MASTER_DEACTIVATE_FAKE_ACCEPTED",
  "deactivate"
);

assertResponse(
  await call("GET", "/erp/52-master-data/v1/identifiers"),
  200,
  "IDENTIFIER_LIST_FAKE_OK",
  "identifier list"
);

assertResponse(
  await call("POST", "/erp/52-master-data/v1/identifiers", {
    body: { master_id: "fake-item-001", identifier_code: "ALT-001" }
  }),
  202,
  "IDENTIFIER_UPSERT_FAKE_ACCEPTED",
  "identifier upsert"
);

assertResponse(
  await call("GET", "/erp/52-master-data/v1/role-assignments"),
  200,
  "ROLE_ASSIGNMENT_LIST_FAKE_OK",
  "role assignment list"
);

assertResponse(
  await call("POST", "/erp/52-master-data/v1/role-assignments", {
    body: { master_id: "fake-item-001", role_code: "buyer" }
  }),
  202,
  "ROLE_ASSIGNMENT_UPSERT_FAKE_ACCEPTED",
  "role assignment upsert"
);

assertResponse(
  await call("GET", "/erp/52-master-data/v1/publications"),
  200,
  "PUBLICATION_LIST_FAKE_OK",
  "publication list"
);

assertResponse(
  await call("POST", "/erp/52-master-data/v1/publications", {
    body: { master_id: "fake-item-001", target_domain: "sales" }
  }),
  202,
  "PUBLICATION_FAKE_ACCEPTED",
  "publication create"
);

assertResponse(
  await call("POST", "/erp/52-master-data/v1/acknowledgements", {
    body: { publication_id: "fake-publication-001" }
  }),
  202,
  "ACKNOWLEDGEMENT_FAKE_ACCEPTED",
  "acknowledgement"
);

assertResponse(
  await call("POST", "/erp/52-master-data/v1/impact-reviews", {
    body: { master_id: "fake-item-001", affected_domain: "production" }
  }),
  202,
  "IMPACT_REVIEW_FAKE_ACCEPTED",
  "impact review"
);

assertResponse(
  await call("GET", "/erp/52-master-data/v1/source-extension-matrix"),
  200,
  "SOURCE_EXTENSION_MATRIX_FAKE_OK",
  "source extension matrix"
);

assertResponse(
  await call("GET", "/erp/52-master-data/v1/bi-snapshots/item"),
  200,
  "BI_SNAPSHOT_FAKE_OK",
  "bi snapshot"
);

assertResponse(
  await call("GET", "/erp/52-master-data/v1/unknown"),
  404,
  "ROUTE_FAKE_MODE_NOT_FOUND",
  "not found"
);

console.log("PASS_MASTER_DATA_EXISTING_ROUTE_SKELETON_FAKE_MODE_ADOPTION");
console.log("FINAL_RESULT=PASS_MASTER_DATA_EXISTING_ROUTE_SKELETON_FAKE_MODE_ADOPTION");
