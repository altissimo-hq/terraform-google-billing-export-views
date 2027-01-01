variable "project_id" {
  description = "Existing GCP project ID hosting the consumer BigQuery dataset, views, and optional reader service account. Must have bigquery.googleapis.com enabled (and iam.googleapis.com when create_reader_service_account = true)."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id))
    error_message = "project_id must be a valid GCP project ID (6-30 characters, lowercase letters, digits, and hyphens, starting with a lowercase letter and ending with a letter or digit)."
  }
}

variable "export_sources" {
  description = <<-EOT
    Non-empty list of source GCP Cloud Billing BigQuery export tables to expose behind the views.
    When standard_table_id or detailed_table_id is omitted (or empty), table names default from billing_account_id:
      - Standard: gcp_billing_export_v1_<BILLING_ACCOUNT_ID_WITH_UNDERSCORES>
      - Detailed: gcp_billing_export_resource_v1_<BILLING_ACCOUNT_ID_WITH_UNDERSCORES>
    Provide multiple entries to UNION ALL across billing accounts (for example, during a billing-account migration) behind stable view names.
  EOT
  type = list(object({
    project_id         = string
    dataset_id         = string
    billing_account_id = string
    standard_table_id  = optional(string)
    detailed_table_id  = optional(string)
  }))

  validation {
    condition     = length(var.export_sources) > 0
    error_message = "export_sources must contain at least one source entry."
  }

  validation {
    condition = alltrue([
      for s in var.export_sources : can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", s.project_id))
    ])
    error_message = "Each export_sources[*].project_id must be a valid GCP project ID."
  }

  validation {
    condition = alltrue([
      for s in var.export_sources : can(regex("^[A-Za-z0-9_]+$", s.dataset_id))
    ])
    error_message = "Each export_sources[*].dataset_id must contain only letters, digits, and underscores."
  }

  validation {
    condition = alltrue([
      for s in var.export_sources : can(regex("^[A-Za-z0-9-]+$", s.billing_account_id))
    ])
    error_message = "Each export_sources[*].billing_account_id must contain only letters, digits, and hyphens (for example, 012345-6789AB-CDEF01)."
  }

  validation {
    condition = alltrue([
      for s in var.export_sources : (
        s.standard_table_id == null || s.standard_table_id == "" || can(regex("^[A-Za-z0-9_-]+$", s.standard_table_id))
      )
    ])
    error_message = "Each export_sources[*].standard_table_id must contain only letters, digits, underscores, and hyphens."
  }

  validation {
    condition = alltrue([
      for s in var.export_sources : (
        s.detailed_table_id == null || s.detailed_table_id == "" || can(regex("^[A-Za-z0-9_-]+$", s.detailed_table_id))
      )
    ])
    error_message = "Each export_sources[*].detailed_table_id must contain only letters, digits, underscores, and hyphens."
  }
}

variable "dataset_id" {
  description = "BigQuery dataset ID to create in project_id for the authorized views."
  type        = string
  default     = "billing_export"

  validation {
    condition     = can(regex("^[A-Za-z0-9_]+$", var.dataset_id))
    error_message = "dataset_id must contain only letters, digits, and underscores."
  }
}

variable "dataset_friendly_name" {
  description = "Friendly display name for the consumer BigQuery dataset."
  type        = string
  default     = "GCP Billing Export"
}

variable "dataset_description" {
  description = "Description for the consumer BigQuery dataset."
  type        = string
  default     = "Authorized views over GCP Cloud Billing export tables."
}

variable "location" {
  description = "BigQuery dataset location (for example, US or EU). Must match the location of every source billing export dataset in export_sources, otherwise BigQuery rejects queries against the views."
  type        = string
  default     = "US"
}

variable "delete_contents_on_destroy" {
  description = "Whether destroying the dataset removes all views and tables inside it."
  type        = bool
  default     = false
}

variable "dataset_labels" {
  description = "Labels to apply to the consumer BigQuery dataset and created views."
  type        = map(string)
  default     = {}
}

variable "dataset_owners" {
  description = "IAM principals granted OWNER access on the consumer dataset (must be prefixed with user:, group:, or serviceAccount:). The projectOwners special group is always kept as OWNER so project owners cannot be locked out."
  type        = list(string)
  default     = []

  validation {
    condition = alltrue([
      for p in var.dataset_owners : can(regex("^(user|group|serviceAccount):[^\\s]+$", p))
    ])
    error_message = "Each entry in dataset_owners must start with user:, group:, or serviceAccount: followed by a non-empty identifier without whitespace."
  }
}

variable "dataset_readers" {
  description = "IAM principals granted READER access on the consumer dataset (must be prefixed with user:, group:, or serviceAccount:). Automatically split into group_by_email vs user_by_email."
  type        = list(string)
  default     = []

  validation {
    condition = alltrue([
      for p in var.dataset_readers : can(regex("^(user|group|serviceAccount):[^\\s]+$", p))
    ])
    error_message = "Each entry in dataset_readers must start with user:, group:, or serviceAccount: followed by a non-empty identifier without whitespace."
  }
}

variable "create_views" {
  description = "Whether to create the BigQuery views. Set to false on Day-0 apply so the consumer dataset exists first for the central or reseller admin to authorize (and for initial billing export rows to materialize the source tables), then flip to true on the second apply."
  type        = bool
  default     = true
}

variable "create_standard_view" {
  description = "Whether to create the standard usage cost view when create_views = true."
  type        = bool
  default     = true
}

variable "standard_view_id" {
  description = "BigQuery table/view ID for the standard usage cost view."
  type        = string
  default     = "standard_usage"

  validation {
    condition     = can(regex("^[A-Za-z0-9_]+$", var.standard_view_id))
    error_message = "standard_view_id must contain only letters, digits, and underscores."
  }
}

variable "create_detailed_view" {
  description = "Whether to create the detailed usage cost view when create_views = true."
  type        = bool
  default     = true
}

variable "detailed_view_id" {
  description = "BigQuery table/view ID for the detailed usage cost view."
  type        = string
  default     = "detailed_usage"

  validation {
    condition     = can(regex("^[A-Za-z0-9_]+$", var.detailed_view_id))
    error_message = "detailed_view_id must contain only letters, digits, and underscores."
  }
}

variable "view_deletion_protection" {
  description = "Whether Terraform is prevented from destroying the created BigQuery views."
  type        = bool
  default     = false
}

variable "filter_projects" {
  description = "Optional list of GCP project IDs to restrict view output to. When non-empty, appends WHERE project.id IN (...) to each source SELECT statement."
  type        = list(string)
  default     = []

  validation {
    condition = alltrue([
      for p in var.filter_projects : can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", p))
    ])
    error_message = "Each entry in filter_projects must be a valid GCP project ID (6-30 characters, lowercase letters, digits, and hyphens, starting with a lowercase letter and ending with a letter or digit)."
  }
}

variable "create_reader_service_account" {
  description = "Whether to create a dedicated reader service account in project_id with READER access on the consumer dataset."
  type        = bool
  default     = true
}

variable "reader_service_account_id" {
  description = "Account ID (prefix before @<project_id>.iam.gserviceaccount.com) for the reader service account when create_reader_service_account = true."
  type        = string
  default     = "billing-reader"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.reader_service_account_id))
    error_message = "reader_service_account_id must be 6-30 characters of lowercase letters, digits, and hyphens, starting with a lowercase letter and ending with a letter or digit."
  }
}

variable "reader_service_account_display_name" {
  description = "Display name for the reader service account when create_reader_service_account = true."
  type        = string
  default     = "Billing Export Reader"
}

variable "reader_service_account_impersonators" {
  description = "IAM principals granted roles/iam.serviceAccountTokenCreator on the reader service account (must be prefixed with user:, group:, or serviceAccount:) for keyless impersonation (for example, Looker Studio or analytics workloads). Only applies when create_reader_service_account = true."
  type        = list(string)
  default     = []

  validation {
    condition = alltrue([
      for p in var.reader_service_account_impersonators : can(regex("^(user|group|serviceAccount):[^\\s]+$", p))
    ])
    error_message = "Each entry in reader_service_account_impersonators must start with user:, group:, or serviceAccount: followed by a non-empty identifier without whitespace."
  }
}

variable "grant_job_user" {
  description = "When true, creates additive google_project_iam_member bindings granting roles/bigquery.jobUser on project_id to dataset_readers and the created reader service account. Set to false if project_id uses an authoritative google_project_iam_policy, and wire the job_user_members output into that policy instead."
  type        = bool
  default     = true
}
