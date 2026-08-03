import { assertMasterDataRepositoryShape } from "../../infrastructure/repositories/master-data-repository-contract.mjs";

export function createMasterDataRepositoryService(repository) {
  assertMasterDataRepositoryShape(repository);

  return Object.freeze({
    async listMasters(context, query) {
      return repository.listMasters(context, query);
    },

    async getMaster(context, id) {
      return repository.getMaster(context, id);
    },

    async createDraft(context, payload) {
      return repository.createDraft(context, payload);
    },

    async createVersion(context, masterId, payload) {
      return repository.createVersion(context, masterId, payload);
    },

    async activateMaster(context, masterId, command) {
      return repository.activateMaster(context, masterId, command);
    },

    async deactivateMaster(context, masterId, command) {
      return repository.deactivateMaster(context, masterId, command);
    },

    async listIdentifiers(context, query) {
      return repository.listIdentifiers(context, query);
    },

    async upsertIdentifier(context, payload) {
      return repository.upsertIdentifier(context, payload);
    },

    async listRoleAssignments(context, query) {
      return repository.listRoleAssignments(context, query);
    },

    async upsertRoleAssignment(context, payload) {
      return repository.upsertRoleAssignment(context, payload);
    },

    async listPublications(context, query) {
      return repository.listPublications(context, query);
    },

    async createPublication(context, payload) {
      return repository.createPublication(context, payload);
    },

    async acknowledgePublication(context, payload) {
      return repository.acknowledgePublication(context, payload);
    },

    async createImpactReview(context, payload) {
      return repository.createImpactReview(context, payload);
    },

    async getSourceExtensionMatrix(context, query) {
      return repository.getSourceExtensionMatrix(context, query);
    },

    async getBiSnapshot(context, query) {
      return repository.getBiSnapshot(context, query);
    }
  });
}
