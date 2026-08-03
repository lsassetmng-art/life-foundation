import { MASTER_DATA_REPOSITORY_METHODS, assertMasterDataRepositoryShape } from "../infrastructure/repositories/master-data-repository-contract.mjs";
import { createMasterDataFakeRepository } from "../infrastructure/repositories/master-data-fake-repository.mjs";
import { createMasterDataRepository } from "../infrastructure/repositories/master-data-repository-factory.mjs";
import { createMasterDataRepositoryService } from "../application/services/master-data-repository-service.mjs";

const context = {
  tenant_id: "test-tenant",
  user_id: "test-user",
  request_id: "test-request"
};

const repository = createMasterDataFakeRepository();
assertMasterDataRepositoryShape(repository);

const factoryRepository = createMasterDataRepository({ mode: "fake" });
assertMasterDataRepositoryShape(factoryRepository);

const service = createMasterDataRepositoryService(factoryRepository);

for (const method of MASTER_DATA_REPOSITORY_METHODS) {
  if (typeof service[method] !== "function") {
    throw new Error(`service method missing: ${method}`);
  }
}

const listResult = await service.listMasters(context, { master_domain: "item" });
if (listResult.result_code !== "MASTER_LIST_FAKE_OK") {
  throw new Error("listMasters result code mismatch");
}
if (listResult.db_connection !== false || listResult.db_mutation !== false) {
  throw new Error("listMasters must remain no-DB");
}
if (listResult.count !== 1) {
  throw new Error("listMasters item filter mismatch");
}

const detailResult = await service.getMaster(context, "fake-item-001");
if (detailResult.result_code !== "MASTER_DETAIL_FAKE_OK") {
  throw new Error("getMaster result code mismatch");
}

const draftResult = await service.createDraft(context, { master_domain: "item", master_code: "ITEM-002" });
if (draftResult.result_code !== "MASTER_DRAFT_FAKE_ACCEPTED") {
  throw new Error("createDraft result code mismatch");
}
if (draftResult.db_connection !== false || draftResult.db_mutation !== false) {
  throw new Error("createDraft must remain no-DB");
}

const versionResult = await service.createVersion(context, "fake-item-001", { expected_version: 3 });
if (versionResult.result_code !== "MASTER_VERSION_FAKE_ACCEPTED") {
  throw new Error("createVersion result code mismatch");
}

const publicationResult = await service.createPublication(context, { master_id: "fake-item-001" });
if (publicationResult.result_code !== "PUBLICATION_FAKE_ACCEPTED") {
  throw new Error("createPublication result code mismatch");
}

const acknowledgementResult = await service.acknowledgePublication(context, { publication_id: "fake-publication-001" });
if (acknowledgementResult.result_code !== "ACKNOWLEDGEMENT_FAKE_ACCEPTED") {
  throw new Error("acknowledgePublication result code mismatch");
}

const impactResult = await service.createImpactReview(context, { master_id: "fake-item-001" });
if (impactResult.result_code !== "IMPACT_REVIEW_FAKE_ACCEPTED") {
  throw new Error("createImpactReview result code mismatch");
}

const matrixResult = await service.getSourceExtensionMatrix(context, {});
if (matrixResult.result_code !== "SOURCE_EXTENSION_MATRIX_FAKE_OK") {
  throw new Error("source extension matrix result code mismatch");
}

const snapshotResult = await service.getBiSnapshot(context, { master_domain: "item" });
if (snapshotResult.result_code !== "BI_SNAPSHOT_FAKE_OK") {
  throw new Error("BI snapshot result code mismatch");
}

let unsupportedModeFailed = false;
try {
  createMasterDataRepository({ mode: "real" });
} catch {
  unsupportedModeFailed = true;
}
if (!unsupportedModeFailed) {
  throw new Error("unsupported repository mode must fail in no-DB phase");
}

console.log("PASS_MASTER_DATA_FAKE_REPOSITORY_ADAPTER_NO_DB");
console.log("FINAL_RESULT=PASS_MASTER_DATA_FAKE_REPOSITORY_ADAPTER_NO_DB");
