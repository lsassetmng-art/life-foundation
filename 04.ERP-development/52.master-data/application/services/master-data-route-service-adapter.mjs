import { createMasterDataRepository } from "../../infrastructure/repositories/master-data-repository-factory.mjs";
import { createMasterDataRepositoryService } from "./master-data-repository-service.mjs";

function normalizeContext(context = {}) {
  return Object.freeze({
    tenant_id: context.tenant_id ?? "route-test-tenant",
    user_id: context.user_id ?? "route-test-user",
    request_id: context.request_id ?? "route-test-request",
    correlation_id: context.correlation_id ?? "route-test-correlation",
    locale_code: context.locale_code ?? "ja-jp"
  });
}

function getStatusCode(result) {
  if (!result || result.ok === false) {
    if (String(result?.result_code ?? "").includes("NOT_FOUND")) {
      return 404;
    }
    return 400;
  }

  const code = String(result.result_code ?? "");
  if (code.includes("ACCEPTED")) {
    return 202;
  }

  return 200;
}

function toEnvelope(result, dataKey = "result") {
  const safeResult = result ?? {
    ok: false,
    result_code: "ROUTE_SERVICE_EMPTY_RESULT",
    db_connection: false,
    db_mutation: false
  };

  return Object.freeze({
    status_code: getStatusCode(safeResult),
    ok: Boolean(safeResult.ok),
    result_code: safeResult.result_code,
    data: Object.freeze({
      [dataKey]: safeResult
    }),
    meta: Object.freeze({
      adapter_mode: "route_to_service_no_db",
      db_connection: safeResult.db_connection === true ? true : false,
      db_mutation: safeResult.db_mutation === true ? true : false
    })
  });
}

export function createMasterDataRouteServiceAdapter(options = {}) {
  const repository = options.repository ?? createMasterDataRepository({ mode: "fake" });
  const service = options.service ?? createMasterDataRepositoryService(repository);

  return Object.freeze({
    async handleListMasters(request = {}) {
      const context = normalizeContext(request.context);
      const query = {
        ...(request.query ?? {}),
        master_domain: request.params?.master_domain ?? request.query?.master_domain
      };
      return toEnvelope(await service.listMasters(context, query), "masters");
    },

    async handleGetMaster(request = {}) {
      const context = normalizeContext(request.context);
      const masterId = request.params?.master_id ?? request.params?.id ?? request.query?.master_id;
      return toEnvelope(await service.getMaster(context, masterId), "master");
    },

    async handleCreateDraft(request = {}) {
      const context = normalizeContext(request.context);
      const payload = {
        ...(request.body ?? {}),
        master_domain: request.params?.master_domain ?? request.body?.master_domain
      };
      return toEnvelope(await service.createDraft(context, payload), "draft");
    },

    async handleCreateVersion(request = {}) {
      const context = normalizeContext(request.context);
      const masterId = request.params?.master_id ?? request.params?.id ?? request.body?.master_id;
      return toEnvelope(await service.createVersion(context, masterId, request.body ?? {}), "version");
    },

    async handleActivateMaster(request = {}) {
      const context = normalizeContext(request.context);
      const masterId = request.params?.master_id ?? request.params?.id ?? request.body?.master_id;
      return toEnvelope(await service.activateMaster(context, masterId, request.body ?? {}), "activation");
    },

    async handleDeactivateMaster(request = {}) {
      const context = normalizeContext(request.context);
      const masterId = request.params?.master_id ?? request.params?.id ?? request.body?.master_id;
      return toEnvelope(await service.deactivateMaster(context, masterId, request.body ?? {}), "deactivation");
    },

    async handleListIdentifiers(request = {}) {
      const context = normalizeContext(request.context);
      return toEnvelope(await service.listIdentifiers(context, request.query ?? {}), "identifiers");
    },

    async handleUpsertIdentifier(request = {}) {
      const context = normalizeContext(request.context);
      return toEnvelope(await service.upsertIdentifier(context, request.body ?? {}), "identifier");
    },

    async handleListRoleAssignments(request = {}) {
      const context = normalizeContext(request.context);
      return toEnvelope(await service.listRoleAssignments(context, request.query ?? {}), "role_assignments");
    },

    async handleUpsertRoleAssignment(request = {}) {
      const context = normalizeContext(request.context);
      return toEnvelope(await service.upsertRoleAssignment(context, request.body ?? {}), "role_assignment");
    },

    async handleListPublications(request = {}) {
      const context = normalizeContext(request.context);
      return toEnvelope(await service.listPublications(context, request.query ?? {}), "publications");
    },

    async handleCreatePublication(request = {}) {
      const context = normalizeContext(request.context);
      return toEnvelope(await service.createPublication(context, request.body ?? {}), "publication");
    },

    async handleAcknowledgePublication(request = {}) {
      const context = normalizeContext(request.context);
      return toEnvelope(await service.acknowledgePublication(context, request.body ?? {}), "acknowledgement");
    },

    async handleCreateImpactReview(request = {}) {
      const context = normalizeContext(request.context);
      return toEnvelope(await service.createImpactReview(context, request.body ?? {}), "impact_review");
    },

    async handleGetSourceExtensionMatrix(request = {}) {
      const context = normalizeContext(request.context);
      return toEnvelope(await service.getSourceExtensionMatrix(context, request.query ?? {}), "source_extension_matrix");
    },

    async handleGetBiSnapshot(request = {}) {
      const context = normalizeContext(request.context);
      const query = {
        ...(request.query ?? {}),
        master_domain: request.params?.master_domain ?? request.query?.master_domain
      };
      return toEnvelope(await service.getBiSnapshot(context, query), "bi_snapshot");
    }
  });
}
