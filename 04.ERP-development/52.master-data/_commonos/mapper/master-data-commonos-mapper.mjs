export function mapMasterRecordToListRow(record) {
  return {
    id: record.master_record_id,
    code: record.code,
    name: record.name,
    domain: record.master_domain,
    status: record.master_status,
    effectiveFrom: record.effective_from,
    effectiveTo: record.effective_to ?? "無期限",
    version: record.current_master_version_id,
    owner: "52.master-data"
  };
}

export function mapPublicationToAcknowledgementRow(row) {
  return {
    targetModule: row.target_module,
    status: row.acknowledgement_status,
    acknowledgedAt: row.acknowledged_at ?? "-",
    rejectionReason: row.rejection_reason_code ?? "-"
  };
}

export function mapValidationError(error) {
  return {
    code: error.error_code,
    field: error.field_path,
    message: error.message
  };
}
