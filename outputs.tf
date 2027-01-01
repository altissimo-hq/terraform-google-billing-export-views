output "dataset_id" {
  description = "BigQuery dataset ID of the consumer dataset."
  value       = google_bigquery_dataset.this.dataset_id
}

output "dataset_location" {
  description = "BigQuery location of the consumer dataset."
  value       = google_bigquery_dataset.this.location
}

output "authorized_dataset" {
  description = "Dataset coordinates ({ project_id, dataset_id }) to hand to the payer or reseller admin to register as an Authorized Dataset (target_types = [\"VIEWS\"])."
  value = {
    project_id = google_bigquery_dataset.this.project
    dataset_id = google_bigquery_dataset.this.dataset_id
  }
}

output "views" {
  description = "Map of created BigQuery views (keyed by \"standard\" and \"detailed\") with each view's resource id and table_id. Empty map when create_views = false."
  value = {
    for k, v in google_bigquery_table.views : k => {
      id       = v.id
      table_id = v.table_id
    }
  }
}

output "reader_service_account_email" {
  description = "Email address of the created reader service account, or null when create_reader_service_account = false."
  value       = var.create_reader_service_account ? google_service_account.reader[0].email : null
}

output "job_user_members" {
  description = "All IAM principals that require roles/bigquery.jobUser on project_id to query the views (dataset_readers plus the reader service account when created). Wire this list into an authoritative project IAM policy when grant_job_user = false."
  value = distinct(concat(
    var.dataset_readers,
    var.create_reader_service_account ? ["serviceAccount:${google_service_account.reader[0].email}"] : [],
  ))
}
