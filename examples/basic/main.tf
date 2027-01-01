module "billing_export_views" {
  source = "../.."

  project_id = "my-billing-views-project"

  export_sources = [
    {
      project_id         = "central-billing-exports"
      dataset_id         = "team_billing_export"
      billing_account_id = "012345-6789AB-CDEF01"
    },
  ]

  dataset_owners = [
    "group:finops-admins@example.com",
  ]

  dataset_readers = [
    "group:engineering@example.com",
    "user:analyst@example.com",
  ]

  reader_service_account_impersonators = [
    "group:bi-editors@example.com",
  ]

  # Set to false on the first apply so the dataset exists for the central or
  # reseller admin to authorize (target_types = ["VIEWS"]), then flip to true.
  create_views = true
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
