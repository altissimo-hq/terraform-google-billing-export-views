resource "google_service_account" "reader" {
  count = var.create_reader_service_account ? 1 : 0

  project      = var.project_id
  account_id   = var.reader_service_account_id
  display_name = var.reader_service_account_display_name
  description  = "Read-only service account for querying GCP Cloud Billing export views."
}

resource "google_service_account_iam_member" "reader_impersonators" {
  for_each = var.create_reader_service_account ? toset(var.reader_service_account_impersonators) : toset([])

  service_account_id = google_service_account.reader[0].name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = each.value
}
