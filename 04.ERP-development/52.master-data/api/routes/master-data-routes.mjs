import {
  validateAcknowledgementPayload,
  validateActivationPayload,
  validateCreateDraftPayload,
  validateCreateVersionPayload,
  validateDeactivationPayload,
  validateImpactPayload,
  validatePublicationPayload,
  validateUpdateDraftPayload,
  validateMasterDomain,
  makeError
} from "../../domain/validation/master-data-api-contract.mjs";

import {
  acknowledgePublication,
  activate,
  createDraft,
  createPublication,
  createVersion,
  deactivate,
  getBiSnapshot,
  getSourceExtensionMatrix,
  listMasters,
  publishPublication,
  registerImpactReview,
  updateDraft,
  validationErrorResponse
} from "../../application/services/master-data-memory-service.mjs";

import { methodNotAllowed, notFound, readJsonBody, sendJson } from "../http/http-utils.mjs";

function splitPath(pathname) {
  return pathname.split("/").filter(Boolean);
}

function writeOrValidation(res, body, errors, producer) {
  if (errors.length > 0) {
    return sendJson(res, 422, validationErrorResponse(body?.request_id, body?.company_id, errors));
  }
  return sendJson(res, 200, producer());
}

export async function handleMasterDataRoute(req, res) {
  const url = new URL(req.url, "http://127.0.0.1");
  const parts = splitPath(url.pathname);

  if (url.pathname === "/health") {
    return sendJson(res, 200, {
      ok: true,
      module: "52.master-data",
      db_connection: "disabled",
      db_mutation: "disabled",
      mode: "api_route_skeleton_no_db",
      responded_at: new Date().toISOString()
    });
  }

  if (parts[0] !== "erp" || parts[1] !== "52-master-data" || parts[2] !== "v1") {
    return notFound(res);
  }

  if (parts[3] === "source-extension-matrix" && req.method === "GET") {
    return sendJson(res, 200, getSourceExtensionMatrix());
  }

  if (parts[3] === "bi-snapshots" && parts[4] && req.method === "GET") {
    const domainErrors = validateMasterDomain(parts[4], "path.master_domain");
    if (domainErrors.length > 0) return sendJson(res, 422, validationErrorResponse("req_bi_snapshot", url.searchParams.get("company_id"), domainErrors));
    return sendJson(res, 200, getBiSnapshot(parts[4], url.searchParams));
  }

  if (parts[3] === "masters") {
    const masterDomain = parts[4];

    if (!masterDomain) {
      return sendJson(res, 422, validationErrorResponse("req_missing_domain", url.searchParams.get("company_id"), [
        makeError("MASTER_DOMAIN_UNSUPPORTED", "path.master_domain", "master_domain is required")
      ]));
    }

    if (parts.length === 5 && req.method === "GET") {
      const domainErrors = validateMasterDomain(masterDomain, "path.master_domain");
      if (domainErrors.length > 0) return sendJson(res, 422, validationErrorResponse("req_list", url.searchParams.get("company_id"), domainErrors));
      return sendJson(res, 200, listMasters(masterDomain, url.searchParams));
    }

    if (parts.length === 6 && parts[5] === "draft" && req.method === "POST") {
      const body = await readJsonBody(req);
      if (body.__invalid_json) return sendJson(res, 400, validationErrorResponse("req_invalid_json", null, [makeError("INVALID_SCHEMA", "$", "invalid JSON", { error: body.error })]));
      const errors = validateCreateDraftPayload(body, masterDomain);
      return writeOrValidation(res, body, errors, () => createDraft(body, masterDomain));
    }

    const masterRecordId = parts[5];

    if (parts.length === 7 && parts[6] === "draft" && req.method === "PATCH") {
      const body = await readJsonBody(req);
      if (body.__invalid_json) return sendJson(res, 400, validationErrorResponse("req_invalid_json", null, [makeError("INVALID_SCHEMA", "$", "invalid JSON", { error: body.error })]));
      const errors = validateUpdateDraftPayload(body, masterDomain, masterRecordId);
      return writeOrValidation(res, body, errors, () => updateDraft(body, masterDomain, masterRecordId));
    }

    if (parts.length === 7 && parts[6] === "versions" && req.method === "POST") {
      const body = await readJsonBody(req);
      if (body.__invalid_json) return sendJson(res, 400, validationErrorResponse("req_invalid_json", null, [makeError("INVALID_SCHEMA", "$", "invalid JSON", { error: body.error })]));
      const errors = validateCreateVersionPayload(body, masterDomain, masterRecordId);
      return writeOrValidation(res, body, errors, () => createVersion(body, masterDomain, masterRecordId));
    }

    if (parts.length === 7 && parts[6] === "activate" && req.method === "POST") {
      const body = await readJsonBody(req);
      if (body.__invalid_json) return sendJson(res, 400, validationErrorResponse("req_invalid_json", null, [makeError("INVALID_SCHEMA", "$", "invalid JSON", { error: body.error })]));
      const errors = validateActivationPayload(body, masterDomain, masterRecordId);
      return writeOrValidation(res, body, errors, () => activate(body, masterDomain, masterRecordId));
    }

    if (parts.length === 7 && parts[6] === "deactivate" && req.method === "POST") {
      const body = await readJsonBody(req);
      if (body.__invalid_json) return sendJson(res, 400, validationErrorResponse("req_invalid_json", null, [makeError("INVALID_SCHEMA", "$", "invalid JSON", { error: body.error })]));
      const errors = validateDeactivationPayload(body, masterDomain, masterRecordId);
      return writeOrValidation(res, body, errors, () => deactivate(body, masterDomain, masterRecordId));
    }

    if (req.method !== "GET" && req.method !== "POST" && req.method !== "PATCH") {
      return methodNotAllowed(res, ["GET", "POST", "PATCH"]);
    }
  }

  if (parts[3] === "publications") {
    if (parts.length === 4 && req.method === "POST") {
      const body = await readJsonBody(req);
      if (body.__invalid_json) return sendJson(res, 400, validationErrorResponse("req_invalid_json", null, [makeError("INVALID_SCHEMA", "$", "invalid JSON", { error: body.error })]));
      const errors = validatePublicationPayload(body);
      return writeOrValidation(res, body, errors, () => createPublication(body));
    }

    const publicationPackageId = parts[4];

    if (parts.length === 6 && parts[5] === "publish" && req.method === "POST") {
      const body = await readJsonBody(req);
      if (body.__invalid_json) return sendJson(res, 400, validationErrorResponse("req_invalid_json", null, [makeError("INVALID_SCHEMA", "$", "invalid JSON", { error: body.error })]));
      return sendJson(res, 200, publishPublication(body, publicationPackageId));
    }

    if (parts.length === 6 && parts[5] === "acknowledgements" && req.method === "POST") {
      const body = await readJsonBody(req);
      if (body.__invalid_json) return sendJson(res, 400, validationErrorResponse("req_invalid_json", null, [makeError("INVALID_SCHEMA", "$", "invalid JSON", { error: body.error })]));
      const errors = validateAcknowledgementPayload(body, publicationPackageId);
      return writeOrValidation(res, body, errors, () => acknowledgePublication(body, publicationPackageId));
    }

    if (parts.length === 6 && parts[5] === "impact-reviews" && req.method === "POST") {
      const body = await readJsonBody(req);
      if (body.__invalid_json) return sendJson(res, 400, validationErrorResponse("req_invalid_json", null, [makeError("INVALID_SCHEMA", "$", "invalid JSON", { error: body.error })]));
      const errors = validateImpactPayload(body, publicationPackageId);
      return writeOrValidation(res, body, errors, () => registerImpactReview(body, publicationPackageId));
    }
  }

  return notFound(res);
}
