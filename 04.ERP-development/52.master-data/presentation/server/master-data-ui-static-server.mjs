import http from "node:http";
import { createReadStream, statSync } from "node:fs";
import { extname, join, normalize } from "node:path";

const port = Number.parseInt(process.env.ERP_52_MASTER_DATA_UI_PORT ?? "8894", 10);
const host = process.env.ERP_52_MASTER_DATA_UI_HOST ?? "127.0.0.1";
const implRoot = process.env.ERP_52_MASTER_DATA_IMPL_ROOT ?? `${process.env.HOME}/04.ERP-development/52.master-data`;

const staticRoot = join(implRoot, "presentation", "static");
const commonosRoot = join(implRoot, "_commonos");

const contentTypes = {
  ".html": "text/html; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".mjs": "text/javascript; charset=utf-8",
  ".json": "application/json; charset=utf-8"
};

function sendJson(res, statusCode, payload) {
  const body = JSON.stringify(payload, null, 2);
  res.writeHead(statusCode, {
    "content-type": "application/json; charset=utf-8",
    "cache-control": "no-store",
    "content-length": Buffer.byteLength(body)
  });
  res.end(body);
}

function safeResolve(root, requestPath) {
  const cleaned = normalize(requestPath).replace(/^(\.\.(\/|\\|$))+/, "");
  const full = join(root, cleaned);
  if (!full.startsWith(root)) return null;
  return full;
}

function sendFile(res, filePath) {
  try {
    const st = statSync(filePath);
    if (!st.isFile()) {
      sendJson(res, 404, { ok: false, reason: "NOT_FILE" });
      return;
    }

    const type = contentTypes[extname(filePath)] ?? "application/octet-stream";
    res.writeHead(200, {
      "content-type": type,
      "cache-control": "no-store",
      "content-length": st.size
    });
    createReadStream(filePath).pipe(res);
  } catch {
    sendJson(res, 404, { ok: false, reason: "NOT_FOUND" });
  }
}

const server = http.createServer((req, res) => {
  const url = new URL(req.url ?? "/", "http://127.0.0.1");

  if (url.pathname === "/health") {
    sendJson(res, 200, {
      ok: true,
      module: "52.master-data",
      surface: "CommonOS UI skeleton",
      db_connection: "disabled",
      db_mutation: "disabled",
      ddl_apply: "no",
      rls_apply: "no",
      responded_at: new Date().toISOString()
    });
    return;
  }

  if (url.pathname === "/" || url.pathname === "/index.html") {
    sendFile(res, join(staticRoot, "index.html"));
    return;
  }

  if (url.pathname.startsWith("/static/")) {
    const file = safeResolve(staticRoot, url.pathname.replace("/static/", ""));
    if (!file) return sendJson(res, 403, { ok: false, reason: "FORBIDDEN" });
    sendFile(res, file);
    return;
  }

  if (url.pathname.startsWith("/_commonos/")) {
    const file = safeResolve(commonosRoot, url.pathname.replace("/_commonos/", ""));
    if (!file) return sendJson(res, 403, { ok: false, reason: "FORBIDDEN" });
    sendFile(res, file);
    return;
  }

  sendJson(res, 404, { ok: false, reason: "NOT_FOUND" });
});

server.listen(port, host, () => {
  console.log(`52.master-data CommonOS UI skeleton listening on http://${host}:${port}`);
  console.log("DB_CONNECTION=DISABLED");
  console.log("DB_MUTATION=DISABLED");
  console.log("DDL_APPLY=NO");
  console.log("RLS_APPLY=NO");
});
