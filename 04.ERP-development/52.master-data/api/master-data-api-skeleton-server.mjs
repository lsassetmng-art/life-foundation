import http from "node:http";
import { handleMasterDataRoute } from "./routes/master-data-routes.mjs";

const port = Number.parseInt(process.env.ERP_52_MASTER_DATA_API_PORT ?? "8892", 10);
const host = process.env.ERP_52_MASTER_DATA_API_HOST ?? "127.0.0.1";

const server = http.createServer(async (req, res) => {
  try {
    await handleMasterDataRoute(req, res);
  } catch (error) {
    const body = JSON.stringify({
      request_id: "req_unhandled_error",
      result_status: "system_error",
      result_code: "SYSTEM_ERROR",
      validation_errors: [
        {
          error_code: "SYSTEM_ERROR",
          error_level: "error",
          field_path: "server",
          message: error instanceof Error ? error.message : String(error),
          details: {}
        }
      ],
      warnings: [],
      responded_at: new Date().toISOString()
    }, null, 2);

    res.writeHead(500, {
      "content-type": "application/json; charset=utf-8",
      "cache-control": "no-store",
      "content-length": Buffer.byteLength(body)
    });
    res.end(body);
  }
});

server.listen(port, host, () => {
  console.log(`52.master-data API skeleton no-db server listening on http://${host}:${port}`);
  console.log("DB_CONNECTION=DISABLED");
  console.log("DB_MUTATION=DISABLED");
});
