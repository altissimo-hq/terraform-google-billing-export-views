resource "google_bigquery_dataset" "this" {
  project                    = var.project_id
  dataset_id                 = var.dataset_id
  friendly_name              = var.dataset_friendly_name
  description                = var.dataset_description
  location                   = var.location
  delete_contents_on_destroy = var.delete_contents_on_destroy
  labels                     = var.dataset_labels

  access {
    role          = "OWNER"
    special_group = "projectOwners"
  }

  dynamic "access" {
    for_each = local.dataset_owner_groups
    content {
      role           = "OWNER"
      group_by_email = access.value
    }
  }

  dynamic "access" {
    for_each = local.dataset_owner_users
    content {
      role          = "OWNER"
      user_by_email = access.value
    }
  }

  dynamic "access" {
    for_each = local.dataset_reader_groups
    content {
      role           = "READER"
      group_by_email = access.value
    }
  }

  dynamic "access" {
    for_each = local.dataset_reader_users
    content {
      role          = "READER"
      user_by_email = access.value
    }
  }

  dynamic "access" {
    for_each = var.create_reader_service_account ? [1] : []
    content {
      role          = "READER"
      user_by_email = google_service_account.reader[0].email
    }
  }
}
