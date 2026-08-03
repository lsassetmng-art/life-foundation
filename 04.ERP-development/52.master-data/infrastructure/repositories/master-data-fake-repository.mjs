import { assertMasterDataRepositoryShape } from "./master-data-repository-contract.mjs";

const FAKE_MASTER_RECORDS = Object.freeze([
  Object.freeze({
    master_id: "fake-customer-001",
    master_domain: "customer",
    master_code: "CUST-001",
    display_name: "Fake Customer One",
    status_code: "draft",
    version_no: 1,
    source_boundary: "52.master-data",
    source_extension_mode: "source extension only"
  }),
  Object.freeze({
    master_id: "fake-item-001",
    master_domain: "item",
    master_code: "ITEM-001",
    display_name: "Fake Item One",
    status_code: "active",
    version_no: 3,
    source_boundary: "52.master-data",
    source_extension_mode: "source extension only"
  }),
  Object.freeze({
    master_id: "fake-supplier-001",
    master_domain: "supplier",
    master_code: "SUP-001",
    display_name: "Fake Supplier One",
    status_code: "inactive",
    version_no: 2,
    source_boundary: "52.master-data",
    source_extension_mode: "source extension only"
  })
]);

function freezeResult(result) {
  return Object.freeze(result);
}

function getContextEcho(context) {
  return Object.freeze({
    tenant_id: context?.tenant_id ?? "fake-tenant",
    user_id: context?.user_id ?? "fake-user",
    request_id: context?.request_id ?? "fake-request",
    mode: "fake_repository_no_db"
  });
}

function makeAcceptedResult(result_code, context, payload = {}) {
  return freezeResult({
    ok: true,
    result_code,
    db_connection: false,
    db_mutation: false,
    context: getContextEcho(context),
    payload_preview: payload
  });
}

export function createMasterDataFakeRepository(options = {}) {
  const records = Object.freeze([...(options.records ?? FAKE_MASTER_RECORDS)]);

  const repository = {
    async listMasters(context, query = {}) {
      const domain = query.master_domain ?? query.domain ?? null;
      const search = String(query.search ?? "").toLowerCase();

      const filtered = records.filter((record) => {
        const domainOk = domain ? record.master_domain === domain : true;
        const searchOk = search
          ? `${record.master_code} ${record.display_name}`.toLowerCase().includes(search)
          : true;
        return domainOk && searchOk;
      });

      return freezeResult({
        ok: true,
        result_code: "MASTER_LIST_FAKE_OK",
        db_connection: false,
        db_mutation: false,
        context: getContextEcho(context),
        records: filtered,
        count: filtered.length
      });
    },

    async getMaster(context, id) {
      const record = records.find((item) => item.master_id === id) ?? null;
      return freezeResult({
        ok: Boolean(record),
        result_code: record ? "MASTER_DETAIL_FAKE_OK" : "MASTER_DETAIL_FAKE_NOT_FOUND",
        db_connection: false,
        db_mutation: false,
        context: getContextEcho(context),
        record
      });
    },

    async createDraft(context, payload = {}) {
      return makeAcceptedResult("MASTER_DRAFT_FAKE_ACCEPTED", context, payload);
    },

    async createVersion(context, masterId, payload = {}) {
      return makeAcceptedResult("MASTER_VERSION_FAKE_ACCEPTED", context, { master_id: masterId, ...payload });
    },

    async activateMaster(context, masterId, command = {}) {
      return makeAcceptedResult("MASTER_ACTIVATE_FAKE_ACCEPTED", context, { master_id: masterId, ...command });
    },

    async deactivateMaster(context, masterId, command = {}) {
      return makeAcceptedResult("MASTER_DEACTIVATE_FAKE_ACCEPTED", context, { master_id: masterId, ...command });
    },

    async listIdentifiers(context, query = {}) {
      return freezeResult({
        ok: true,
        result_code: "IDENTIFIER_LIST_FAKE_OK",
        db_connection: false,
        db_mutation: false,
        context: getContextEcho(context),
        identifiers: [],
        query
      });
    },

    async upsertIdentifier(context, payload = {}) {
      return makeAcceptedResult("IDENTIFIER_UPSERT_FAKE_ACCEPTED", context, payload);
    },

    async listRoleAssignments(context, query = {}) {
      return freezeResult({
        ok: true,
        result_code: "ROLE_ASSIGNMENT_LIST_FAKE_OK",
        db_connection: false,
        db_mutation: false,
        context: getContextEcho(context),
        role_assignments: [],
        query
      });
    },

    async upsertRoleAssignment(context, payload = {}) {
      return makeAcceptedResult("ROLE_ASSIGNMENT_UPSERT_FAKE_ACCEPTED", context, payload);
    },

    async listPublications(context, query = {}) {
      return freezeResult({
        ok: true,
        result_code: "PUBLICATION_LIST_FAKE_OK",
        db_connection: false,
        db_mutation: false,
        context: getContextEcho(context),
        publications: [],
        query
      });
    },

    async createPublication(context, payload = {}) {
      return makeAcceptedResult("PUBLICATION_FAKE_ACCEPTED", context, payload);
    },

    async acknowledgePublication(context, payload = {}) {
      return makeAcceptedResult("ACKNOWLEDGEMENT_FAKE_ACCEPTED", context, payload);
    },

    async createImpactReview(context, payload = {}) {
      return makeAcceptedResult("IMPACT_REVIEW_FAKE_ACCEPTED", context, payload);
    },

    async getSourceExtensionMatrix(context, query = {}) {
      return freezeResult({
        ok: true,
        result_code: "SOURCE_EXTENSION_MATRIX_FAKE_OK",
        db_connection: false,
        db_mutation: false,
        context: getContextEcho(context),
        matrix: [
          {
            source_domain: "52.master-data",
            extension_mode: "source extension only",
            owner_boundary: "52.master-data"
          }
        ],
        query
      });
    },

    async getBiSnapshot(context, query = {}) {
      return freezeResult({
        ok: true,
        result_code: "BI_SNAPSHOT_FAKE_OK",
        db_connection: false,
        db_mutation: false,
        context: getContextEcho(context),
        snapshot: {
          master_domain: query.master_domain ?? query.domain ?? "all",
          total_records: records.length,
          active_records: records.filter((record) => record.status_code === "active").length
        }
      });
    }
  };

  assertMasterDataRepositoryShape(repository);

  return Object.freeze(repository);
}
