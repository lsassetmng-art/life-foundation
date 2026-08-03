import { createMasterDataRouteServiceAdapter } from "../../application/services/master-data-route-service-adapter.mjs";

const API_PREFIX = "/erp/52-master-data/v1";

function toQueryObject(searchParamsLike = {}) {
  if (searchParamsLike instanceof URLSearchParams) {
    return Object.fromEntries(searchParamsLike.entries());
  }
  return { ...searchParamsLike };
}

function baseMeta() {
  return Object.freeze({
    adapter_mode: "existing_route_skeleton_fake_mode",
    db_connection: false,
    db_mutation: false
  });
}

function notFound(pathname) {
  return Object.freeze({
    status_code: 404,
    ok: false,
    result_code: "ROUTE_FAKE_MODE_NOT_FOUND",
    data: Object.freeze({ pathname }),
    meta: baseMeta()
  });
}

function methodNotAllowed(method, pathname) {
  return Object.freeze({
    status_code: 405,
    ok: false,
    result_code: "ROUTE_FAKE_MODE_METHOD_NOT_ALLOWED",
    data: Object.freeze({ method, pathname }),
    meta: baseMeta()
  });
}

function withRouteMeta(response, route_code) {
  return Object.freeze({
    ...response,
    meta: Object.freeze({
      ...(response.meta ?? {}),
      adapter_mode: "existing_route_skeleton_fake_mode",
      route_code,
      db_connection: false,
      db_mutation: false
    })
  });
}

function splitApiPath(pathname) {
  if (pathname === "/health" || pathname === `${API_PREFIX}/health`) {
    return ["health"];
  }

  if (!pathname.startsWith(API_PREFIX)) {
    return [];
  }

  return pathname
    .slice(API_PREFIX.length)
    .split("/")
    .filter(Boolean);
}

function buildContext(input = {}) {
  return Object.freeze({
    tenant_id: input.context?.tenant_id ?? input.headers?.["x-tenant-id"] ?? "fake-mode-tenant",
    user_id: input.context?.user_id ?? input.headers?.["x-user-id"] ?? "fake-mode-user",
    request_id: input.context?.request_id ?? input.headers?.["x-request-id"] ?? "fake-mode-request",
    correlation_id: input.context?.correlation_id ?? input.headers?.["x-correlation-id"] ?? "fake-mode-correlation",
    locale_code: input.context?.locale_code ?? input.headers?.["x-locale-code"] ?? "ja-jp"
  });
}

export function createMasterDataFakeModeRouteHandlers(options = {}) {
  const adapter = options.adapter ?? createMasterDataRouteServiceAdapter(options);

  return Object.freeze({
    async handle(input = {}) {
      const method = String(input.method ?? "GET").toUpperCase();
      const pathname = input.pathname ?? "/";
      const query = toQueryObject(input.query ?? {});
      const body = input.body ?? {};
      const context = buildContext(input);
      const segments = splitApiPath(pathname);

      if (segments[0] === "health") {
        if (method !== "GET") {
          return methodNotAllowed(method, pathname);
        }
        return Object.freeze({
          status_code: 200,
          ok: true,
          result_code: "MASTER_DATA_FAKE_MODE_HEALTH_OK",
          data: Object.freeze({
            service: "52.master-data fake-mode API",
            status: "ok"
          }),
          meta: baseMeta()
        });
      }

      if (segments[0] === "masters") {
        const master_domain = segments[1];
        const master_id = segments[2];
        const action = segments[3];

        if (method === "GET" && master_domain && !master_id) {
          return withRouteMeta(
            await adapter.handleListMasters({ context, params: { master_domain }, query }),
            "masters.list"
          );
        }

        if (method === "GET" && master_domain && master_id && !action) {
          return withRouteMeta(
            await adapter.handleGetMaster({ context, params: { master_domain, master_id }, query }),
            "masters.detail"
          );
        }

        if (method === "POST" && master_domain && master_id === "draft") {
          return withRouteMeta(
            await adapter.handleCreateDraft({ context, params: { master_domain }, body }),
            "masters.draft"
          );
        }

        if (method === "POST" && master_domain && master_id && action === "versions") {
          return withRouteMeta(
            await adapter.handleCreateVersion({ context, params: { master_domain, master_id }, body }),
            "masters.version"
          );
        }

        if (method === "PATCH" && master_domain && master_id && action === "activate") {
          return withRouteMeta(
            await adapter.handleActivateMaster({ context, params: { master_domain, master_id }, body }),
            "masters.activate"
          );
        }

        if (method === "PATCH" && master_domain && master_id && action === "deactivate") {
          return withRouteMeta(
            await adapter.handleDeactivateMaster({ context, params: { master_domain, master_id }, body }),
            "masters.deactivate"
          );
        }
      }

      if (segments[0] === "identifiers") {
        if (method === "GET") {
          return withRouteMeta(await adapter.handleListIdentifiers({ context, query }), "identifiers.list");
        }
        if (method === "POST") {
          return withRouteMeta(await adapter.handleUpsertIdentifier({ context, body }), "identifiers.upsert");
        }
      }

      if (segments[0] === "role-assignments") {
        if (method === "GET") {
          return withRouteMeta(await adapter.handleListRoleAssignments({ context, query }), "role_assignments.list");
        }
        if (method === "POST") {
          return withRouteMeta(await adapter.handleUpsertRoleAssignment({ context, body }), "role_assignments.upsert");
        }
      }

      if (segments[0] === "publications") {
        if (method === "GET") {
          return withRouteMeta(await adapter.handleListPublications({ context, query }), "publications.list");
        }
        if (method === "POST") {
          return withRouteMeta(await adapter.handleCreatePublication({ context, body }), "publications.create");
        }
      }

      if (segments[0] === "acknowledgements" && method === "POST") {
        return withRouteMeta(await adapter.handleAcknowledgePublication({ context, body }), "acknowledgements.create");
      }

      if (segments[0] === "impact-reviews" && method === "POST") {
        return withRouteMeta(await adapter.handleCreateImpactReview({ context, body }), "impact_reviews.create");
      }

      if (segments[0] === "source-extension-matrix" && method === "GET") {
        return withRouteMeta(await adapter.handleGetSourceExtensionMatrix({ context, query }), "source_extension_matrix.read");
      }

      if (segments[0] === "bi-snapshots" && method === "GET" && segments[1]) {
        return withRouteMeta(
          await adapter.handleGetBiSnapshot({ context, params: { master_domain: segments[1] }, query }),
          "bi_snapshots.read"
        );
      }

      return notFound(pathname);
    }
  });
}

export async function handleMasterDataFakeModeRoute(input = {}) {
  return createMasterDataFakeModeRouteHandlers().handle(input);
}
