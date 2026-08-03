import http from "node:http";
import { handleMasterDataFakeModeRoute } from "./routes/master-data-routes-fake-mode.mjs";

const port = Number(process.env.ERP_52_MASTER_DATA_FAKE_MODE_PORT ?? 8921);

function readBody(request) {
  return new Promise((resolve, reject) => {
    const chunks = [];

    request.on("data", (chunk) => {
      chunks.push(chunk);
    });

    request.on("end", () => {
      const raw = Buffer.concat(chunks).toString("utf8").trim();

      if (!raw) {
        resolve({});
        return;
      }

      try {
        resolve(JSON.parse(raw));
      } catch (error) {
        reject(error);
      }
    });

    request.on("error", reject);
  });
}

function normalizeHeaders(headers) {
  return Object.fromEntries(
    Object.entries(headers).map(([key, value]) => [key.toLowerCase(), Array.isArray(value) ? value.join(",") : String(value ?? "")])
  );
}

const server = http.createServer(async (request, response) => {
  try {
    const url = new URL(request.url ?? "/", `http://${request.headers.host ?? "127.0.0.1"}`);
    const body = await readBody(request);
    const result = await handleMasterDataFakeModeRoute({
      method: request.method,
      pathname: url.pathname,
      query: url.searchParams,
      body,
      headers: normalizeHeaders(request.headers)
    });

    response.writeHead(result.status_code ?? 500, {
      "content-type": "application/json; charset=utf-8"
    });
    response.end(JSON.stringify(result, null, 2));
  } catch (error) {
    response.writeHead(500, {
      "content-type": "application/json; charset=utf-8"
    });
    response.end(JSON.stringify({
      status_code: 500,
      ok: false,
      result_code: "MASTER_DATA_FAKE_MODE_SERVER_ERROR",
      data: { message: error instanceof Error ? error.message : String(error) },
      meta: {
        adapter_mode: "existing_route_skeleton_fake_mode",
        db_connection: false,
        db_mutation: false
      }
    }, null, 2));
  }
});

server.listen(port, "127.0.0.1", () => {
  console.log(`52.master-data fake-mode API server listening on http://127.0.0.1:${port}`);
});
