import { getCommonOSAdapterStatus } from "../adapter/master-data-commonos-adapter.mjs";
import { mapMasterRecordToListRow } from "../mapper/master-data-commonos-mapper.mjs";
import { statusLabel, statusTone } from "../presenter/master-data-commonos-presenter.mjs";

const adapter = getCommonOSAdapterStatus();
if (!adapter.ok) throw new Error("adapter not ok");
if (adapter.db_connection !== "disabled") throw new Error("db connection must be disabled");
if (adapter.db_mutation !== "disabled") throw new Error("db mutation must be disabled");

const row = mapMasterRecordToListRow({
  master_record_id: "r1",
  code: "CUST-1",
  name: "Customer",
  master_domain: "customer",
  master_status: "active",
  effective_from: "2026-04-29",
  effective_to: null,
  current_master_version_id: "v1"
});

if (row.owner !== "52.master-data") throw new Error("owner mismatch");
if (statusLabel("active") !== "有効") throw new Error("status label mismatch");
if (statusTone("active") !== "good") throw new Error("status tone mismatch");

console.log("PASS_COMMONOS_UI_CONTRACT");
