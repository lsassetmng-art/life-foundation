export const MASTER_DATA_COMMONOS_ADAPTER = {
  moduleCode: "52.master-data",
  shellVariant: "erp_dense",
  listVariant: "erp_dense",
  detailVariant: "erp_dense",
  formVariant: "erp_dense",
  syncMode: "presentation_only_no_db",
  queuePresentationOwner: "CommonOS",
  queueMeaningOwner: "52.master-data",
  businessCanonOwner: "52.master-data"
};

export function getCommonOSAdapterStatus() {
  return {
    ok: true,
    module: MASTER_DATA_COMMONOS_ADAPTER.moduleCode,
    commonos_usage: true,
    db_connection: "disabled",
    db_mutation: "disabled",
    boundary: {
      commonos_role: "shared UI / presentation foundation",
      commonos_non_role: [
        "master identity truth",
        "publication workflow meaning",
        "source extension ownership",
        "authorization decision core",
        "DB schema",
        "API payload canon"
      ]
    }
  };
}
