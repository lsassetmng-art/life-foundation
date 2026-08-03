export async function readJsonBody(req) {
  const chunks = [];
  for await (const chunk of req) {
    chunks.push(chunk);
  }

  const raw = Buffer.concat(chunks).toString("utf8");
  if (!raw.trim()) return {};

  try {
    return JSON.parse(raw);
  } catch (error) {
    return {
      __invalid_json: true,
      error: error.message,
      raw
    };
  }
}

export function sendJson(res, statusCode, payload) {
  const body = JSON.stringify(payload, null, 2);
  res.writeHead(statusCode, {
    "content-type": "application/json; charset=utf-8",
    "cache-control": "no-store",
    "content-length": Buffer.byteLength(body)
  });
  res.end(body);
}

export function notFound(res, requestId = "req_not_found") {
  sendJson(res, 404, {
    request_id: requestId,
    result_status: "not_found",
    result_code: "NOT_FOUND",
    validation_errors: [
      {
        error_code: "NOT_FOUND",
        error_level: "error",
        field_path: "path",
        message: "route not found",
        details: {}
      }
    ],
    warnings: [],
    responded_at: new Date().toISOString()
  });
}

export function methodNotAllowed(res, allowed) {
  sendJson(res, 405, {
    request_id: "req_method_not_allowed",
    result_status: "rejected",
    result_code: "METHOD_NOT_ALLOWED",
    allowed,
    validation_errors: [
      {
        error_code: "METHOD_NOT_ALLOWED",
        error_level: "error",
        field_path: "method",
        message: "method not allowed",
        details: { allowed }
      }
    ],
    warnings: [],
    responded_at: new Date().toISOString()
  });
}
