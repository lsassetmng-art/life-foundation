import { mapMasterRecordToListRow, mapPublicationToAcknowledgementRow } from "/_commonos/mapper/master-data-commonos-mapper.mjs";
import { statusLabel, statusTone, describeBoundary } from "/_commonos/presenter/master-data-commonos-presenter.mjs";
import { getCommonOSAdapterStatus } from "/_commonos/adapter/master-data-commonos-adapter.mjs";

const state = {
  activeView: "dashboard",
  domainFilter: "all",
  search: "",
  selectedId: null,
  records: [
    {
      master_record_id: "00000000-0000-4000-8000-100000000001",
      current_master_version_id: "00000000-0000-4000-8000-200000000001",
      master_domain: "customer",
      code: "CUST-000001",
      name: "Sample Customer",
      master_status: "active",
      effective_from: "2026-04-29",
      effective_to: null,
      lineage_reference: "lin_create_customer_000001"
    },
    {
      master_record_id: "00000000-0000-4000-8000-100000000010",
      current_master_version_id: "00000000-0000-4000-8000-200000000010",
      master_domain: "supplier",
      code: "SUP-000010",
      name: "Sample Supplier",
      master_status: "inactive",
      effective_from: "2026-04-29",
      effective_to: "2026-05-01",
      lineage_reference: "lin_deactivate_supplier_000001"
    },
    {
      master_record_id: "00000000-0000-4000-8000-100000000020",
      current_master_version_id: "00000000-0000-4000-8000-200000000020",
      master_domain: "item",
      code: "ITEM-000020",
      name: "Sample Item",
      master_status: "draft",
      effective_from: "2026-04-29",
      effective_to: null,
      lineage_reference: "lin_item_draft_000001"
    },
    {
      master_record_id: "00000000-0000-4000-8000-100000000030",
      current_master_version_id: "00000000-0000-4000-8000-200000000030",
      master_domain: "location",
      code: "LOC-000030",
      name: "Sample Location",
      master_status: "active",
      effective_from: "2026-04-29",
      effective_to: null,
      lineage_reference: "lin_location_000001"
    },
    {
      master_record_id: "00000000-0000-4000-8000-100000000040",
      current_master_version_id: "00000000-0000-4000-8000-200000000040",
      master_domain: "legal_entity",
      code: "LE-000040",
      name: "Sample Legal Entity",
      master_status: "active",
      effective_from: "2026-04-29",
      effective_to: null,
      lineage_reference: "lin_legal_entity_000001"
    }
  ],
  acknowledgements: [
    { target_module: "03.crm", acknowledgement_status: "acknowledged", acknowledged_at: "2026-04-29T00:55:01+09:00", rejection_reason_code: null },
    { target_module: "01.sales", acknowledgement_status: "pending", acknowledged_at: null, rejection_reason_code: null },
    { target_module: "10.purchase", acknowledgement_status: "rejected", acknowledged_at: null, rejection_reason_code: "OPEN_TRANSACTION_BLOCK" }
  ]
};

function byId(id) {
  return document.getElementById(id);
}

function filteredRecords() {
  const q = state.search.trim().toLowerCase();
  return state.records.filter((record) => {
    const domainOk = state.domainFilter === "all" || record.master_domain === state.domainFilter;
    const searchOk = !q || record.code.toLowerCase().includes(q) || record.name.toLowerCase().includes(q);
    return domainOk && searchOk;
  });
}

function renderMetrics() {
  byId("metric-domains").textContent = String(new Set(state.records.map((r) => r.master_domain)).size);
  byId("metric-targets").textContent = String(new Set(state.acknowledgements.map((a) => a.target_module)).size);
}

function renderTable() {
  const tbody = byId("master-table-body");
  tbody.innerHTML = "";

  for (const record of filteredRecords()) {
    const row = mapMasterRecordToListRow(record);
    const tr = document.createElement("tr");
    tr.dataset.recordId = row.id;
    tr.innerHTML = `
      <td>${row.domain}</td>
      <td><strong>${row.code}</strong></td>
      <td>${row.name}</td>
      <td><span class="erp-dense-badge ${statusTone(row.status)}">${statusLabel(row.status)}</span></td>
      <td>${row.effectiveFrom} - ${row.effectiveTo}</td>
    `;
    tr.addEventListener("click", () => {
      state.selectedId = row.id;
      renderDetail();
    });
    tbody.appendChild(tr);
  }
}

function renderDetail() {
  const detail = byId("detail-body");
  const status = byId("detail-status");
  const selected = state.records.find((record) => record.master_record_id === state.selectedId) ?? filteredRecords()[0];

  if (!selected) {
    detail.textContent = "No record.";
    status.textContent = "未選択";
    status.className = "erp-dense-badge neutral";
    return;
  }

  state.selectedId = selected.master_record_id;
  status.textContent = statusLabel(selected.master_status);
  status.className = `erp-dense-badge ${statusTone(selected.master_status)}`;

  detail.innerHTML = `
    <div class="detail-row"><span>Record ID</span><code>${selected.master_record_id}</code></div>
    <div class="detail-row"><span>Version ID</span><code>${selected.current_master_version_id}</code></div>
    <div class="detail-row"><span>Domain</span><strong>${selected.master_domain}</strong></div>
    <div class="detail-row"><span>Code</span><strong>${selected.code}</strong></div>
    <div class="detail-row"><span>Name</span><strong>${selected.name}</strong></div>
    <div class="detail-row"><span>Effective</span><span>${selected.effective_from} - ${selected.effective_to ?? "無期限"}</span></div>
    <div class="detail-row"><span>Lineage</span><code>${selected.lineage_reference}</code></div>
  `;
}

function renderPublication() {
  const grid = byId("publication-grid");
  grid.innerHTML = "";

  for (const ack of state.acknowledgements.map(mapPublicationToAcknowledgementRow)) {
    const card = document.createElement("div");
    card.className = "ack-card";
    card.innerHTML = `
      <div><strong>${ack.targetModule}</strong></div>
      <div><span class="erp-dense-badge ${statusTone(ack.status)}">${statusLabel(ack.status)}</span></div>
      <div class="small">ack: ${ack.acknowledgedAt}</div>
      <div class="small">reason: ${ack.rejectionReason}</div>
    `;
    grid.appendChild(card);
  }
}

function renderBoundary() {
  const list = byId("boundary-list");
  list.innerHTML = "";

  for (const item of describeBoundary()) {
    const li = document.createElement("li");
    li.textContent = item;
    list.appendChild(li);
  }

  const adapter = getCommonOSAdapterStatus();
  const li = document.createElement("li");
  li.textContent = `CommonOS boundary confirmed: ${adapter.boundary.commonos_role}.`;
  list.appendChild(li);
}

function validateDraftPayload() {
  const first = filteredRecords()[0] ?? state.records[0];
  const result = {
    request_id: "ui_validation_preview",
    result_status: "accepted",
    result_code: "UI_DRAFT_PAYLOAD_PREVIEW_VALID",
    db_connection: "disabled",
    db_mutation: "disabled",
    payload_preview: {
      master_domain: first.master_domain,
      code: first.code,
      name: first.name,
      status: "draft",
      effective_from: first.effective_from,
      lineage: {
        lineage_reference: first.lineage_reference
      }
    },
    boundary: [
      "UI validates presentation payload only.",
      "source extension only; shared identity remains 52.master-data.",
      "Database connection disabled.",
      "Database mutation disabled.",
      "No DDL/RLS apply."
    ]
  };
  byId("validation-output").textContent = JSON.stringify(result, null, 2);
}

function bindEvents() {
  document.querySelectorAll(".nav-button").forEach((button) => {
    button.addEventListener("click", () => {
      document.querySelectorAll(".nav-button").forEach((b) => b.classList.remove("active"));
      button.classList.add("active");
      state.activeView = button.dataset.view;
    });
  });

  byId("domain-filter").addEventListener("change", (event) => {
    state.domainFilter = event.target.value;
    renderTable();
    renderDetail();
  });

  byId("search-input").addEventListener("input", (event) => {
    state.search = event.target.value;
    renderTable();
    renderDetail();
  });

  byId("validate-button").addEventListener("click", validateDraftPayload);
}

function render() {
  renderMetrics();
  renderTable();
  renderDetail();
  renderPublication();
  renderBoundary();
}

bindEvents();
render();
