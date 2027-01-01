resource "google_bigquery_table" "views" {
  for_each = local.views

  project             = var.project_id
  dataset_id          = google_bigquery_dataset.this.dataset_id
  table_id            = each.value.table_id
  friendly_name       = each.value.friendly_name
  description         = each.value.description
  deletion_protection = var.view_deletion_protection
  labels              = var.dataset_labels

  view {
    query          = each.value.query
    use_legacy_sql = false
  }

  lifecycle {
    precondition {
      condition     = !(var.create_standard_view && var.create_detailed_view && var.standard_view_id == var.detailed_view_id)
      error_message = "standard_view_id and detailed_view_id must be distinct when both views are enabled."
    }
  }
}
