locals {
  normalized_sources = [
    for s in var.export_sources : {
      project_id = s.project_id
      dataset_id = s.dataset_id
      standard_table_id = (
        s.standard_table_id != null && s.standard_table_id != ""
        ? s.standard_table_id
        : "gcp_billing_export_v1_${replace(s.billing_account_id, "-", "_")}"
      )
      detailed_table_id = (
        s.detailed_table_id != null && s.detailed_table_id != ""
        ? s.detailed_table_id
        : "gcp_billing_export_resource_v1_${replace(s.billing_account_id, "-", "_")}"
      )
    }
  ]

  where_clause = (
    length(var.filter_projects) > 0
    ? " WHERE project.id IN (${join(", ", [for p in var.filter_projects : "'${p}'"])})"
    : ""
  )

  standard_view_query = join(
    "\nUNION ALL\n",
    [
      for s in local.normalized_sources :
      "SELECT * FROM `${s.project_id}.${s.dataset_id}.${s.standard_table_id}`${local.where_clause}"
    ],
  )

  detailed_view_query = join(
    "\nUNION ALL\n",
    [
      for s in local.normalized_sources :
      "SELECT * FROM `${s.project_id}.${s.dataset_id}.${s.detailed_table_id}`${local.where_clause}"
    ],
  )

  views = var.create_views ? merge(
    var.create_standard_view ? {
      standard = {
        table_id      = var.standard_view_id
        friendly_name = "Standard Billing Usage"
        description   = "Authorized view over GCP Cloud Billing standard usage cost export."
        query         = local.standard_view_query
      }
    } : {},
    var.create_detailed_view ? {
      detailed = {
        table_id      = var.detailed_view_id
        friendly_name = "Detailed Billing Usage"
        description   = "Authorized view over GCP Cloud Billing detailed usage cost export."
        query         = local.detailed_view_query
      }
    } : {},
  ) : {}

  dataset_owner_groups = toset([
    for p in var.dataset_owners : trimprefix(p, "group:")
    if startswith(p, "group:")
  ])

  dataset_owner_users = toset([
    for p in var.dataset_owners : (
      startswith(p, "user:")
      ? trimprefix(p, "user:")
      : trimprefix(p, "serviceAccount:")
    )
    if startswith(p, "user:") || startswith(p, "serviceAccount:")
  ])

  dataset_reader_groups = toset([
    for p in var.dataset_readers : trimprefix(p, "group:")
    if startswith(p, "group:")
  ])

  dataset_reader_users = toset([
    for p in var.dataset_readers : (
      startswith(p, "user:")
      ? trimprefix(p, "user:")
      : trimprefix(p, "serviceAccount:")
    )
    if startswith(p, "user:") || startswith(p, "serviceAccount:")
  ])

  expected_reader_sa_member = "serviceAccount:${var.reader_service_account_id}@${var.project_id}.iam.gserviceaccount.com"

  dataset_reader_job_user_members = toset([
    for m in var.dataset_readers : m
    if !(var.create_reader_service_account && m == local.expected_reader_sa_member)
  ])
}
