resource "google_project_iam_member" "reader_job_user" {
  count = var.grant_job_user && var.create_reader_service_account ? 1 : 0

  project = var.project_id
  role    = "roles/bigquery.jobUser"
  member  = "serviceAccount:${google_service_account.reader[0].email}"
}

resource "google_project_iam_member" "dataset_reader_job_user" {
  for_each = var.grant_job_user ? local.dataset_reader_job_user_members : toset([])

  project = var.project_id
  role    = "roles/bigquery.jobUser"
  member  = each.value
}
