import { createMasterDataRouteServiceAdapter } from "../application/services/master-data-route-service-adapter.mjs";

const adapter = createMasterDataRouteServiceAdapter();

const context = {
  tenant_id: "tenant-route-test",
  user_id: "user-route-test",
  request_id: "request-route-test",
  correlation_id: "correlation-route-test",
  locale_code: "ja-jp"
};

function assertNoDb(response, label) {
  if (response.meta.db_connection !== false) {
    throw new Error(`${label}: db connection must remain false`);
  }
  if (response.meta.db_mutation !== false) {
    throw new Error(`${label}: db mutation must remain false`);
  }
  if (response.meta.adapter_mode !== "route_to_service_no_db") {
    throw new Error(`${label}: adapter mode mismatch`);
  }
}

function assertStatus(response, expected, label) {
  if (response.status_code !== expected) {
    throw new Error(`${label}: expected status ${expected}, got ${response.status_code}`);
  }
}

const list = await adapter.handleListMasters({
  context,
  params: { master_domain: "item" },
  query: { search: "item" }
});
assertStatus(list, 200, "list");
assertNoDb(list, "list");
if (list.result_code !== "MASTER_LIST_FAKE_OK") {
  throw new Error("list result code mismatch");
}

const detail = await adapter.handleGetMaster({
  context,
  params: { master_id: "fake-item-001" }
});
assertStatus(detail, 200, "detail");
assertNoDb(detail, "detail");
if (detail.result_code !== "MASTER_DETAIL_FAKE_OK") {
  throw new Error("detail result code mismatch");
}

const missing = await adapter.handleGetMaster({
  context,
  params: { master_id: "missing-master" }
});
assertStatus(missing, 404, "missing");
assertNoDb(missing, "missing");

const draft = await adapter.handleCreateDraft({
  context,
  params: { master_domain: "item" },
  body: { master_code: "ITEM-NEW", display_name: "New Item" }
});
assertStatus(draft, 202, "draft");
assertNoDb(draft, "draft");
if (draft.result_code !== "MASTER_DRAFT_FAKE_ACCEPTED") {
  throw new Error("draft result code mismatch");
}

const version = await adapter.handleCreateVersion({
  context,
  params: { master_id: "fake-item-001" },
  body: { expected_version: 3 }
});
assertStatus(version, 202, "version");
assertNoDb(version, "version");

const activation = await adapter.handleActivateMaster({
  context,
  params: { master_id: "fake-item-001" },
  body: { reason: "route test" }
});
assertStatus(activation, 202, "activation");
assertNoDb(activation, "activation");

const deactivation = await adapter.handleDeactivateMaster({
  context,
  params: { master_id: "fake-item-001" },
  body: { reason: "route test" }
});
assertStatus(deactivation, 202, "deactivation");
assertNoDb(deactivation, "deactivation");

const publication = await adapter.handleCreatePublication({
  context,
  body: { master_id: "fake-item-001", target_domain: "sales" }
});
assertStatus(publication, 202, "publication");
assertNoDb(publication, "publication");

const acknowledgement = await adapter.handleAcknowledgePublication({
  context,
  body: { publication_id: "fake-publication-001" }
});
assertStatus(acknowledgement, 202, "acknowledgement");
assertNoDb(acknowledgement, "acknowledgement");

const impactReview = await adapter.handleCreateImpactReview({
  context,
  body: { master_id: "fake-item-001", affected_domain: "production" }
});
assertStatus(impactReview, 202, "impactReview");
assertNoDb(impactReview, "impactReview");

const matrix = await adapter.handleGetSourceExtensionMatrix({
  context,
  query: {}
});
assertStatus(matrix, 200, "matrix");
assertNoDb(matrix, "matrix");
if (matrix.result_code !== "SOURCE_EXTENSION_MATRIX_FAKE_OK") {
  throw new Error("matrix result code mismatch");
}

const snapshot = await adapter.handleGetBiSnapshot({
  context,
  params: { master_domain: "item" },
  query: {}
});
assertStatus(snapshot, 200, "snapshot");
assertNoDb(snapshot, "snapshot");
if (snapshot.result_code !== "BI_SNAPSHOT_FAKE_OK") {
  throw new Error("snapshot result code mismatch");
}

console.log("PASS_MASTER_DATA_ROUTE_TO_SERVICE_NO_DB_INTEGRATION");
console.log("FINAL_RESULT=PASS_MASTER_DATA_ROUTE_TO_SERVICE_NO_DB_INTEGRATION");
