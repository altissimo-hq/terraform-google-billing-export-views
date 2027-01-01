module "billing_project" {
  source  = "altissimo-hq/project/google"
  version = "~> 2.0"

  project_id      = "team-billing-views"
  project_name    = "Team Billing Views"
  folder_id       = "123456789012"
  billing_account = "012345-6789AB-CDEF01"

  services = [
    "bigquery.googleapis.com",
    "iam.googleapis.com",
  ]
}

module "billing_export_views" {
  source = "../.."

  project_id = module.billing_project.project_id

  export_sources = [
    {
      project_id         = "central-billing-exports"
      dataset_id         = "team_billing_export"
      billing_account_id = "012345-6789AB-CDEF01"
    },
  ]

  filter_projects = [
    "team-app-prod",
    "team-app-staging",
  ]

  dataset_owners = [
    "group:team-leads@example.com",
  ]

  dataset_readers = [
    "group:team-engineers@example.com",
  ]

  # Wait until bigquery.googleapis.com and iam.googleapis.com are enabled.
  depends_on = [module.billing_project]
}

output "authorized_dataset" {
  value = module.billing_export_views.authorized_dataset
}

output "views" {
  value = module.billing_export_views.views
}

output "reader_service_account_email" {
  value = module.billing_export_views.reader_service_account_email
}
