export const MASTER_DATA_REPOSITORY_METHODS = Object.freeze([
  "listMasters",
  "getMaster",
  "createDraft",
  "createVersion",
  "activateMaster",
  "deactivateMaster",
  "listIdentifiers",
  "upsertIdentifier",
  "listRoleAssignments",
  "upsertRoleAssignment",
  "listPublications",
  "createPublication",
  "acknowledgePublication",
  "createImpactReview",
  "getSourceExtensionMatrix",
  "getBiSnapshot"
]);

export function createNoDbRepositoryContract() {
  return Object.freeze({
    kind: "master_data_repository_contract",
    dbConnection: false,
    dbMutation: false,
    methods: MASTER_DATA_REPOSITORY_METHODS
  });
}

export function assertMasterDataRepositoryShape(repository) {
  if (!repository || typeof repository !== "object") {
    throw new TypeError("repository must be an object");
  }

  const missing = MASTER_DATA_REPOSITORY_METHODS.filter((method) => {
    return typeof repository[method] !== "function";
  });

  if (missing.length > 0) {
    throw new Error(`missing repository methods: ${missing.join(", ")}`);
  }

  return true;
}
