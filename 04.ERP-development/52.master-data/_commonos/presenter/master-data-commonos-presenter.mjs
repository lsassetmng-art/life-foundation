export function statusLabel(status) {
  const labels = {
    draft: "下書き",
    review_pending: "レビュー待ち",
    active: "有効",
    inactive: "無効",
    blocked: "停止",
    deprecated: "非推奨",
    superseded: "置換済み",
    acknowledged: "確認済み",
    pending: "確認待ち",
    rejected: "拒否"
  };
  return labels[status] ?? status;
}

export function statusTone(status) {
  if (status === "active" || status === "acknowledged") return "good";
  if (status === "draft" || status === "pending" || status === "review_pending") return "warn";
  if (status === "inactive" || status === "blocked" || status === "rejected") return "bad";
  return "neutral";
}

export function describeBoundary() {
  return [
    "52.master-data owns shared identity/reference truth.",
    "Source modules own source extensions and transaction truth.",
    "CommonOS owns shared UI presentation only.",
    "BI is read-only analytical projection."
  ];
}
