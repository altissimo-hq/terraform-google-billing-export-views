mock_provider "google" {}

override_resource {
  target          = google_service_account.reader
  override_during = plan
  values = {
    email = "billing-reader@team-billing-views.iam.gserviceaccount.com"
    name  = "projects/team-billing-views/serviceAccounts/billing-reader@team-billing-views.iam.gserviceaccount.com"
  }
}

run "minimal_single_source_defaults" {
  command = plan

  variables {
    project_id = "team-billing-views"
    export_sources = [
      {
        project_id         = "central-billing-exports"
        dataset_id         = "team_billing_export"
        billing_account_id = "012345-6789AB-CDEF01"
      },
    ]
  }

  assert {
    condition     = google_bigquery_dataset.this.dataset_id == "billing_export"
    error_message = "Expected default dataset_id to be billing_export."
  }

  assert {
    condition     = google_bigquery_dataset.this.location == "US"
    error_message = "Expected default location to be US."
  }

  assert {
    condition     = length(google_bigquery_dataset.this.access) == 2
    error_message = "Expected 2 dataset access entries (projectOwners + reader SA)."
  }

  assert {
    condition = anytrue([
      for a in google_bigquery_dataset.this.access :
      a.role == "OWNER" && a.special_group == "projectOwners"
    ])
    error_message = "Expected projectOwners special_group to always have OWNER access."
  }

  assert {
    condition = anytrue([
      for a in google_bigquery_dataset.this.access :
      a.role == "READER" && a.user_by_email == "billing-reader@team-billing-views.iam.gserviceaccount.com"
    ])
    error_message = "Expected created reader service account to have READER access on the dataset."
  }

  assert {
    condition     = length(google_bigquery_table.views) == 2
    error_message = "Expected both standard and detailed views to be planned."
  }

  assert {
    condition     = google_bigquery_table.views["standard"].table_id == "standard_usage"
    error_message = "Expected default standard view table_id to be standard_usage."
  }

  assert {
    condition     = google_bigquery_table.views["standard"].view[0].use_legacy_sql == false
    error_message = "Expected standard view to use Standard SQL (use_legacy_sql = false)."
  }

  assert {
    condition     = google_bigquery_table.views["standard"].view[0].query == "SELECT * FROM `central-billing-exports.team_billing_export.gcp_billing_export_v1_012345_6789AB_CDEF01`"
    error_message = "Unexpected standard view SQL query: ${google_bigquery_table.views["standard"].view[0].query}"
  }

  assert {
    condition     = google_bigquery_table.views["detailed"].table_id == "detailed_usage"
    error_message = "Expected default detailed view table_id to be detailed_usage."
  }

  assert {
    condition     = google_bigquery_table.views["detailed"].view[0].query == "SELECT * FROM `central-billing-exports.team_billing_export.gcp_billing_export_resource_v1_012345_6789AB_CDEF01`"
    error_message = "Unexpected detailed view SQL query: ${google_bigquery_table.views["detailed"].view[0].query}"
  }

  assert {
    condition     = length(google_service_account.reader) == 1
    error_message = "Expected reader service account to be created by default."
  }

  assert {
    condition     = google_service_account.reader[0].account_id == "billing-reader"
    error_message = "Expected default reader_service_account_id to be billing-reader."
  }

  assert {
    condition     = length(google_project_iam_member.reader_job_user) == 1
    error_message = "Expected roles/bigquery.jobUser grant for reader service account."
  }

  assert {
    condition     = google_project_iam_member.reader_job_user[0].role == "roles/bigquery.jobUser"
    error_message = "Expected reader_job_user role to be roles/bigquery.jobUser."
  }

  assert {
    condition     = google_project_iam_member.reader_job_user[0].member == "serviceAccount:billing-reader@team-billing-views.iam.gserviceaccount.com"
    error_message = "Expected reader_job_user member to match reader service account."
  }

  assert {
    condition     = output.reader_service_account_email == "billing-reader@team-billing-views.iam.gserviceaccount.com"
    error_message = "Expected reader_service_account_email output to match reader service account email."
  }

  assert {
    condition     = output.job_user_members == tolist(["serviceAccount:billing-reader@team-billing-views.iam.gserviceaccount.com"])
    error_message = "Expected job_user_members output to include reader service account."
  }

  assert {
    condition     = length(google_project_iam_member.dataset_reader_job_user) == 0
    error_message = "Expected no dataset_reader_job_user bindings when dataset_readers is empty."
  }

  assert {
    condition     = output.authorized_dataset.project_id == "team-billing-views" && output.authorized_dataset.dataset_id == "billing_export"
    error_message = "Expected authorized_dataset output to expose { project_id, dataset_id }."
  }

  assert {
    condition     = length(output.views) == 2
    error_message = "Expected views output to contain 2 entries."
  }
}

run "two_phase_bootstrap_no_views" {
  command = plan

  variables {
    project_id   = "team-billing-views"
    create_views = false
    export_sources = [
      {
        project_id         = "central-billing-exports"
        dataset_id         = "team_billing_export"
        billing_account_id = "012345-6789AB-CDEF01"
      },
    ]
  }

  assert {
    condition     = length(google_bigquery_table.views) == 0
    error_message = "Expected no views when create_views = false."
  }

  assert {
    condition     = length(output.views) == 0
    error_message = "Expected empty views output map when create_views = false."
  }

  assert {
    condition     = output.authorized_dataset.project_id == "team-billing-views" && output.authorized_dataset.dataset_id == "billing_export"
    error_message = "Expected authorized_dataset output during Day-0 bootstrap."
  }

  assert {
    condition     = length(google_service_account.reader) == 1
    error_message = "Expected reader service account to still be created during Day-0 bootstrap."
  }
}

run "multi_source_union_all_migration" {
  command = plan

  variables {
    project_id = "team-billing-views"
    export_sources = [
      {
        project_id         = "central-billing-exports"
        dataset_id         = "team_billing_export"
        billing_account_id = "012345-6789AB-CDEF01"
      },
      {
        project_id         = "central-billing-exports"
        dataset_id         = "team_billing_export"
        billing_account_id = "ABCDEF-012345-6789AB"
        standard_table_id  = "custom_standard_export_table"
        detailed_table_id  = ""
      },
    ]
  }

  assert {
    condition     = google_bigquery_table.views["standard"].view[0].query == "SELECT * FROM `central-billing-exports.team_billing_export.gcp_billing_export_v1_012345_6789AB_CDEF01`\nUNION ALL\nSELECT * FROM `central-billing-exports.team_billing_export.custom_standard_export_table`"
    error_message = "Unexpected multi-source standard view SQL: ${google_bigquery_table.views["standard"].view[0].query}"
  }

  assert {
    condition     = google_bigquery_table.views["detailed"].view[0].query == "SELECT * FROM `central-billing-exports.team_billing_export.gcp_billing_export_resource_v1_012345_6789AB_CDEF01`\nUNION ALL\nSELECT * FROM `central-billing-exports.team_billing_export.gcp_billing_export_resource_v1_ABCDEF_012345_6789AB`"
    error_message = "Unexpected multi-source detailed view SQL: ${google_bigquery_table.views["detailed"].view[0].query}"
  }
}

run "filter_projects_sql_generation" {
  command = plan

  variables {
    project_id      = "team-billing-views"
    filter_projects = ["team-app-prod", "team-app-staging"]
    export_sources = [
      {
        project_id         = "central-billing-exports"
        dataset_id         = "team_billing_export"
        billing_account_id = "012345-6789AB-CDEF01"
      },
      {
        project_id         = "central-billing-exports"
        dataset_id         = "team_billing_export"
        billing_account_id = "ABCDEF-012345-6789AB"
      },
    ]
  }

  assert {
    condition     = google_bigquery_table.views["standard"].view[0].query == "SELECT * FROM `central-billing-exports.team_billing_export.gcp_billing_export_v1_012345_6789AB_CDEF01` WHERE project.id IN ('team-app-prod', 'team-app-staging')\nUNION ALL\nSELECT * FROM `central-billing-exports.team_billing_export.gcp_billing_export_v1_ABCDEF_012345_6789AB` WHERE project.id IN ('team-app-prod', 'team-app-staging')"
    error_message = "Unexpected filtered standard SQL: ${google_bigquery_table.views["standard"].view[0].query}"
  }

  assert {
    condition     = google_bigquery_table.views["detailed"].view[0].query == "SELECT * FROM `central-billing-exports.team_billing_export.gcp_billing_export_resource_v1_012345_6789AB_CDEF01` WHERE project.id IN ('team-app-prod', 'team-app-staging')\nUNION ALL\nSELECT * FROM `central-billing-exports.team_billing_export.gcp_billing_export_resource_v1_ABCDEF_012345_6789AB` WHERE project.id IN ('team-app-prod', 'team-app-staging')"
    error_message = "Unexpected filtered detailed SQL: ${google_bigquery_table.views["detailed"].view[0].query}"
  }
}

run "disable_job_user_and_reader_sa" {
  command = plan

  variables {
    project_id                           = "team-billing-views"
    grant_job_user                       = false
    create_reader_service_account        = false
    dataset_readers                      = ["group:engineering@example.com"]
    reader_service_account_impersonators = ["user:analyst@example.com"]
    export_sources = [
      {
        project_id         = "central-billing-exports"
        dataset_id         = "team_billing_export"
        billing_account_id = "012345-6789AB-CDEF01"
      },
    ]
  }

  assert {
    condition     = length(google_service_account.reader) == 0
    error_message = "Expected no reader service account when create_reader_service_account = false."
  }

  assert {
    condition     = length(google_service_account_iam_member.reader_impersonators) == 0
    error_message = "Expected no impersonator IAM members when create_reader_service_account = false."
  }

  assert {
    condition     = length(google_project_iam_member.reader_job_user) == 0
    error_message = "Expected no reader_job_user when grant_job_user = false."
  }

  assert {
    condition     = length(google_project_iam_member.dataset_reader_job_user) == 0
    error_message = "Expected no dataset_reader_job_user when grant_job_user = false."
  }

  assert {
    condition     = output.reader_service_account_email == null
    error_message = "Expected reader_service_account_email output to be null."
  }

  assert {
    condition     = output.job_user_members == tolist(["group:engineering@example.com"])
    error_message = "Expected job_user_members to contain dataset_readers even when grant_job_user = false."
  }

  assert {
    condition     = length(google_bigquery_dataset.this.access) == 2
    error_message = "Expected 2 access entries (projectOwners + group:engineering@example.com)."
  }
}

run "mixed_principals_and_impersonators" {
  command = plan

  variables {
    project_id = "team-billing-views"
    dataset_owners = [
      "user:owner@example.com",
      "group:finops-admins@example.com",
      "serviceAccount:ops@team-billing-views.iam.gserviceaccount.com",
    ]
    dataset_readers = [
      "user:analyst@example.com",
      "group:engineering@example.com",
      "serviceAccount:looker@team-billing-views.iam.gserviceaccount.com",
    ]
    reader_service_account_impersonators = [
      "group:bi-editors@example.com",
      "user:analyst@example.com",
    ]
    export_sources = [
      {
        project_id         = "central-billing-exports"
        dataset_id         = "team_billing_export"
        billing_account_id = "012345-6789AB-CDEF01"
      },
    ]
  }

  assert {
    condition     = length(google_bigquery_dataset.this.access) == 8
    error_message = "Expected 8 dataset access entries (projectOwners + 3 owners + 3 readers + reader SA)."
  }

  assert {
    condition = anytrue([
      for a in google_bigquery_dataset.this.access :
      a.role == "OWNER" && a.group_by_email == "finops-admins@example.com"
    ])
    error_message = "Expected OWNER group_by_email for finops-admins@example.com."
  }

  assert {
    condition = anytrue([
      for a in google_bigquery_dataset.this.access :
      a.role == "OWNER" && a.user_by_email == "owner@example.com"
    ])
    error_message = "Expected OWNER user_by_email for owner@example.com."
  }

  assert {
    condition = anytrue([
      for a in google_bigquery_dataset.this.access :
      a.role == "OWNER" && a.user_by_email == "ops@team-billing-views.iam.gserviceaccount.com"
    ])
    error_message = "Expected OWNER user_by_email for serviceAccount principal."
  }

  assert {
    condition = anytrue([
      for a in google_bigquery_dataset.this.access :
      a.role == "READER" && a.group_by_email == "engineering@example.com"
    ])
    error_message = "Expected READER group_by_email for engineering@example.com."
  }

  assert {
    condition = anytrue([
      for a in google_bigquery_dataset.this.access :
      a.role == "READER" && a.user_by_email == "analyst@example.com"
    ])
    error_message = "Expected READER user_by_email for analyst@example.com."
  }

  assert {
    condition = anytrue([
      for a in google_bigquery_dataset.this.access :
      a.role == "READER" && a.user_by_email == "looker@team-billing-views.iam.gserviceaccount.com"
    ])
    error_message = "Expected READER user_by_email for serviceAccount principal."
  }

  assert {
    condition     = length(google_service_account_iam_member.reader_impersonators) == 2
    error_message = "Expected 2 impersonator IAM bindings."
  }

  assert {
    condition = alltrue([
      for m in values(google_service_account_iam_member.reader_impersonators) :
      m.role == "roles/iam.serviceAccountTokenCreator"
    ])
    error_message = "Expected impersonators to receive roles/iam.serviceAccountTokenCreator."
  }

  assert {
    condition     = length(google_project_iam_member.dataset_reader_job_user) == 3
    error_message = "Expected 3 dataset_reader_job_user bindings."
  }

  assert {
    condition     = length(google_project_iam_member.reader_job_user) == 1
    error_message = "Expected 1 reader_job_user binding."
  }

  assert {
    condition     = length(output.job_user_members) == 4
    error_message = "Expected 4 job_user_members (3 dataset_readers + reader SA)."
  }
}

run "single_view_only_and_custom_id" {
  command = plan

  variables {
    project_id           = "team-billing-views"
    create_standard_view = true
    create_detailed_view = false
    standard_view_id     = "custom_standard"
    export_sources = [
      {
        project_id         = "central-billing-exports"
        dataset_id         = "team_billing_export"
        billing_account_id = "012345-6789AB-CDEF01"
      },
    ]
  }

  assert {
    condition     = length(google_bigquery_table.views) == 1
    error_message = "Expected only 1 view when create_detailed_view = false."
  }

  assert {
    condition     = google_bigquery_table.views["standard"].table_id == "custom_standard"
    error_message = "Expected standard view to use custom_standard table_id."
  }
}

run "rejects_empty_export_sources" {
  command = plan

  variables {
    project_id     = "team-billing-views"
    export_sources = []
  }

  expect_failures = [
    var.export_sources,
  ]
}

run "rejects_invalid_dataset_owners_prefix" {
  command = plan

  variables {
    project_id     = "team-billing-views"
    dataset_owners = ["owner@example.com"]
    export_sources = [
      {
        project_id         = "central-billing-exports"
        dataset_id         = "team_billing_export"
        billing_account_id = "012345-6789AB-CDEF01"
      },
    ]
  }

  expect_failures = [
    var.dataset_owners,
  ]
}

run "rejects_invalid_dataset_readers_prefix" {
  command = plan

  variables {
    project_id      = "team-billing-views"
    dataset_readers = ["domain:example.com"]
    export_sources = [
      {
        project_id         = "central-billing-exports"
        dataset_id         = "team_billing_export"
        billing_account_id = "012345-6789AB-CDEF01"
      },
    ]
  }

  expect_failures = [
    var.dataset_readers,
  ]
}

run "rejects_invalid_impersonator_prefix" {
  command = plan

  variables {
    project_id                           = "team-billing-views"
    reader_service_account_impersonators = ["analyst@example.com"]
    export_sources = [
      {
        project_id         = "central-billing-exports"
        dataset_id         = "team_billing_export"
        billing_account_id = "012345-6789AB-CDEF01"
      },
    ]
  }

  expect_failures = [
    var.reader_service_account_impersonators,
  ]
}

run "rejects_invalid_filter_projects" {
  command = plan

  variables {
    project_id      = "team-billing-views"
    filter_projects = ["team-app-prod' OR '1'='1"]
    export_sources = [
      {
        project_id         = "central-billing-exports"
        dataset_id         = "team_billing_export"
        billing_account_id = "012345-6789AB-CDEF01"
      },
    ]
  }

  expect_failures = [
    var.filter_projects,
  ]
}

run "rejects_duplicate_view_ids" {
  command = plan

  variables {
    project_id       = "team-billing-views"
    standard_view_id = "same_name"
    detailed_view_id = "same_name"
    export_sources = [
      {
        project_id         = "central-billing-exports"
        dataset_id         = "team_billing_export"
        billing_account_id = "012345-6789AB-CDEF01"
      },
    ]
  }

  expect_failures = [
    google_bigquery_table.views,
  ]
}
