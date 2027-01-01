# Altissimo - Google Billing Export Views (Terraform Module)

[![Validate](https://github.com/altissimo-hq/terraform-google-billing-export-views/actions/workflows/validate.yaml/badge.svg)](https://github.com/altissimo-hq/terraform-google-billing-export-views/actions/workflows/validate.yaml)
[![Terraform Registry](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fregistry.terraform.io%2Fv1%2Fmodules%2Faltissimo-hq%2Fbilling-export-views%2Fgoogle&query=%24.version&label=Terraform%20Registry&prefix=v&logo=terraform&logoColor=white&color=7B42BC)](https://registry.terraform.io/modules/altissimo-hq/billing-export-views/google/latest)
[![Downloads](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fregistry.terraform.io%2Fv1%2Fmodules%2Faltissimo-hq%2Fbilling-export-views%2Fgoogle&query=%24.downloads&label=downloads&color=blue)](https://registry.terraform.io/modules/altissimo-hq/billing-export-views/google/latest)
[![Terraform >=1.3](https://img.shields.io/badge/Terraform-%3E%3D1.3-844FBA?logo=terraform&logoColor=white)](https://github.com/altissimo-hq/terraform-google-billing-export-views/blob/main/versions.tf)
[![Google Provider >=6.0](https://img.shields.io/badge/google-%3E%3D6.0-4285F4?logo=googlecloud&logoColor=white)](https://registry.terraform.io/providers/hashicorp/google/latest)
[![Agent Skill](https://img.shields.io/badge/Agent_Skill-altissimo--hq%2Fagent--skills-0A7EA4)](https://github.com/altissimo-hq/agent-skills)
[![License](https://img.shields.io/github/license/altissimo-hq/terraform-google-billing-export-views)](https://github.com/altissimo-hq/terraform-google-billing-export-views/blob/main/LICENSE)

A Terraform module that sets up the **consumer side** of BigQuery Authorized Datasets and Authorized Views over a centralized or reseller-hosted Google Cloud Billing export, inside an **existing** GCP project.

Published on the Terraform Registry as [`altissimo-hq/billing-export-views/google`](https://registry.terraform.io/modules/altissimo-hq/billing-export-views/google).

## Use cases

* **Resold GCP customers:** your reseller hosts the single allowed Standard and Detailed Cloud Billing export in a central project and authorizes your consumer dataset (`target_types = ["VIEWS"]`).
* **Centralized FinOps teams:** a central billing export project gives each product team isolated read-only views (optionally filtered with `filter_projects`) inside the team's own project so teams manage their own viewer and Looker Studio IAM locally.
* **Billing-account migrations:** combine multiple `export_sources` with `UNION ALL` behind stable `standard_usage` and `detailed_usage` view names so dashboards and queries never break.

## Usage

```hcl
module "billing_export_views" {
  source  = "altissimo-hq/billing-export-views/google"
  version = "~> 1.0"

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
}
```

More in [`examples/`](examples):

* [`basic`](examples/basic): consumer dataset, views, and reader service account inside an existing GCP project.
* [`with-project`](examples/with-project): pairs this module with [`altissimo-hq/project/google`](https://registry.terraform.io/modules/altissimo-hq/project/google) to create the consumer project, enable `bigquery.googleapis.com` and `iam.googleapis.com`, and filter views to specific projects.

## Two-phase onboarding (Day-0 bootstrap)

BigQuery validates a view's SQL query when the view is created. On a brand-new setup, the central or reseller admin cannot authorize your dataset until it exists, and Cloud Billing takes a few hours to create the underlying `gcp_billing_export_v1_*` tables after export is enabled.

1. **Phase 1 — Create the consumer dataset:** apply with `create_views = false`:

   ```hcl
   module "billing_export_views" {
     source  = "altissimo-hq/billing-export-views/google"
     version = "~> 1.0"

     project_id   = "my-billing-views-project"
     create_views = false

     export_sources = [
       {
         project_id         = "central-billing-exports"
         dataset_id         = "team_billing_export"
         billing_account_id = "012345-6789AB-CDEF01"
       },
     ]
   }
   ```

2. **Authorize the dataset on the source side:** hand the `authorized_dataset` output (`{ project_id, dataset_id }`) to the central FinOps or reseller admin so they add it as an Authorized Dataset (`target_types = ["VIEWS"]`) on the source billing export dataset, and confirm initial billing rows have materialized the source tables.
3. **Phase 2 — Create the views:** remove `create_views = false` (or flip it to `true`) and apply again.

## Billing-account migrations (`UNION ALL`)

Pass multiple entries in `export_sources` to seamlessly union historical and current billing accounts behind the same `standard_usage` and `detailed_usage` view names:

```hcl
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
```

By default, table IDs are derived from `billing_account_id` (`replace(billing_account_id, "-", "_")`):

* Standard: `gcp_billing_export_v1_<SUFFIX>`
* Detailed: `gcp_billing_export_resource_v1_<SUFFIX>`

Override `standard_table_id` or `detailed_table_id` on any source entry when the source uses custom table names.

## Things to know

* **Existing project required:** this module does not create a GCP project. `project_id` must already exist with `bigquery.googleapis.com` enabled (and `iam.googleapis.com` when `create_reader_service_account = true`). See [`examples/with-project`](examples/with-project) for pairing with `altissimo-hq/project/google`.
* **Location must match the source dataset:** `location` defaults to `"US"` and **must** match the BigQuery location of every dataset in `export_sources` (for example, `"US"` or `"EU"`). BigQuery rejects cross-location queries and authorized views.
* **Authoritative project IAM (`grant_job_user = false`):** by default, `grant_job_user = true` creates additive `google_project_iam_member` bindings granting `roles/bigquery.jobUser` on `project_id` to `dataset_readers` and the reader service account. If `project_id` is managed with an authoritative `google_project_iam_policy` (such as `altissimo-hq/project/google` with `iam_policy` set), set `grant_job_user = false` to avoid Terraform fighting over project IAM, and wire the `job_user_members` output into your authoritative policy instead.
* **Dataset ownership safety:** the module always includes `special_group = "projectOwners"` with `OWNER` access on the consumer dataset so project owners can never be locked out when configuring `dataset_owners`.
* **Project filtering (`filter_projects`):** when non-empty, each entry is validated against the GCP project ID format (`^[a-z][a-z0-9-]{4,28}[a-z0-9]$`) and appended as `WHERE project.id IN (...)` to every source `SELECT`.
* **Keyless BI access:** set `reader_service_account_impersonators` to grant `roles/iam.serviceAccountTokenCreator` on the reader service account so Looker Studio, analytics notebooks, or users can impersonate it without JSON keys.
* **Provider settings come from the caller:** the module has no `provider` block of its own, so it inherits credentials and quota settings from your `google` provider and works with `count`, `for_each`, and `depends_on`.

---

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.3 |
| <a name="requirement_google"></a> [google](#requirement\_google) | >= 6.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_google"></a> [google](#provider\_google) | >= 6.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [google_bigquery_dataset.this](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/bigquery_dataset) | resource |
| [google_bigquery_table.views](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/bigquery_table) | resource |
| [google_project_iam_member.dataset_reader_job_user](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/project_iam_member) | resource |
| [google_project_iam_member.reader_job_user](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/project_iam_member) | resource |
| [google_service_account.reader](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/service_account) | resource |
| [google_service_account_iam_member.reader_impersonators](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/service_account_iam_member) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_create_detailed_view"></a> [create\_detailed\_view](#input\_create\_detailed\_view) | Whether to create the detailed usage cost view when create\_views = true. | `bool` | `true` | no |
| <a name="input_create_reader_service_account"></a> [create\_reader\_service\_account](#input\_create\_reader\_service\_account) | Whether to create a dedicated reader service account in project\_id with READER access on the consumer dataset. | `bool` | `true` | no |
| <a name="input_create_standard_view"></a> [create\_standard\_view](#input\_create\_standard\_view) | Whether to create the standard usage cost view when create\_views = true. | `bool` | `true` | no |
| <a name="input_create_views"></a> [create\_views](#input\_create\_views) | Whether to create the BigQuery views. Set to false on Day-0 apply so the consumer dataset exists first for the central or reseller admin to authorize (and for initial billing export rows to materialize the source tables), then flip to true on the second apply. | `bool` | `true` | no |
| <a name="input_dataset_description"></a> [dataset\_description](#input\_dataset\_description) | Description for the consumer BigQuery dataset. | `string` | `"Authorized views over GCP Cloud Billing export tables."` | no |
| <a name="input_dataset_friendly_name"></a> [dataset\_friendly\_name](#input\_dataset\_friendly\_name) | Friendly display name for the consumer BigQuery dataset. | `string` | `"GCP Billing Export"` | no |
| <a name="input_dataset_id"></a> [dataset\_id](#input\_dataset\_id) | BigQuery dataset ID to create in project\_id for the authorized views. | `string` | `"billing_export"` | no |
| <a name="input_dataset_labels"></a> [dataset\_labels](#input\_dataset\_labels) | Labels to apply to the consumer BigQuery dataset and created views. | `map(string)` | `{}` | no |
| <a name="input_dataset_owners"></a> [dataset\_owners](#input\_dataset\_owners) | IAM principals granted OWNER access on the consumer dataset (must be prefixed with user:, group:, or serviceAccount:). The projectOwners special group is always kept as OWNER so project owners cannot be locked out. | `list(string)` | `[]` | no |
| <a name="input_dataset_readers"></a> [dataset\_readers](#input\_dataset\_readers) | IAM principals granted READER access on the consumer dataset (must be prefixed with user:, group:, or serviceAccount:). Automatically split into group\_by\_email vs user\_by\_email. | `list(string)` | `[]` | no |
| <a name="input_delete_contents_on_destroy"></a> [delete\_contents\_on\_destroy](#input\_delete\_contents\_on\_destroy) | Whether destroying the dataset removes all views and tables inside it. | `bool` | `false` | no |
| <a name="input_detailed_view_id"></a> [detailed\_view\_id](#input\_detailed\_view\_id) | BigQuery table/view ID for the detailed usage cost view. | `string` | `"detailed_usage"` | no |
| <a name="input_export_sources"></a> [export\_sources](#input\_export\_sources) | Non-empty list of source GCP Cloud Billing BigQuery export tables to expose behind the views.<br/>When standard\_table\_id or detailed\_table\_id is omitted (or empty), table names default from billing\_account\_id:<br/>  - Standard: gcp\_billing\_export\_v1\_<BILLING\_ACCOUNT\_ID\_WITH\_UNDERSCORES><br/>  - Detailed: gcp\_billing\_export\_resource\_v1\_<BILLING\_ACCOUNT\_ID\_WITH\_UNDERSCORES><br/>Provide multiple entries to UNION ALL across billing accounts (for example, during a billing-account migration) behind stable view names. | <pre>list(object({<br/>    project_id         = string<br/>    dataset_id         = string<br/>    billing_account_id = string<br/>    standard_table_id  = optional(string)<br/>    detailed_table_id  = optional(string)<br/>  }))</pre> | n/a | yes |
| <a name="input_filter_projects"></a> [filter\_projects](#input\_filter\_projects) | Optional list of GCP project IDs to restrict view output to. When non-empty, appends WHERE project.id IN (...) to each source SELECT statement. | `list(string)` | `[]` | no |
| <a name="input_grant_job_user"></a> [grant\_job\_user](#input\_grant\_job\_user) | When true, creates additive google\_project\_iam\_member bindings granting roles/bigquery.jobUser on project\_id to dataset\_readers and the created reader service account. Set to false if project\_id uses an authoritative google\_project\_iam\_policy, and wire the job\_user\_members output into that policy instead. | `bool` | `true` | no |
| <a name="input_location"></a> [location](#input\_location) | BigQuery dataset location (for example, US or EU). Must match the location of every source billing export dataset in export\_sources, otherwise BigQuery rejects queries against the views. | `string` | `"US"` | no |
| <a name="input_project_id"></a> [project\_id](#input\_project\_id) | Existing GCP project ID hosting the consumer BigQuery dataset, views, and optional reader service account. Must have bigquery.googleapis.com enabled (and iam.googleapis.com when create\_reader\_service\_account = true). | `string` | n/a | yes |
| <a name="input_reader_service_account_display_name"></a> [reader\_service\_account\_display\_name](#input\_reader\_service\_account\_display\_name) | Display name for the reader service account when create\_reader\_service\_account = true. | `string` | `"Billing Export Reader"` | no |
| <a name="input_reader_service_account_id"></a> [reader\_service\_account\_id](#input\_reader\_service\_account\_id) | Account ID (prefix before @<project\_id>.iam.gserviceaccount.com) for the reader service account when create\_reader\_service\_account = true. | `string` | `"billing-reader"` | no |
| <a name="input_reader_service_account_impersonators"></a> [reader\_service\_account\_impersonators](#input\_reader\_service\_account\_impersonators) | IAM principals granted roles/iam.serviceAccountTokenCreator on the reader service account (must be prefixed with user:, group:, or serviceAccount:) for keyless impersonation (for example, Looker Studio or analytics workloads). Only applies when create\_reader\_service\_account = true. | `list(string)` | `[]` | no |
| <a name="input_standard_view_id"></a> [standard\_view\_id](#input\_standard\_view\_id) | BigQuery table/view ID for the standard usage cost view. | `string` | `"standard_usage"` | no |
| <a name="input_view_deletion_protection"></a> [view\_deletion\_protection](#input\_view\_deletion\_protection) | Whether Terraform is prevented from destroying the created BigQuery views. | `bool` | `false` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_authorized_dataset"></a> [authorized\_dataset](#output\_authorized\_dataset) | Dataset coordinates ({ project\_id, dataset\_id }) to hand to the payer or reseller admin to register as an Authorized Dataset (target\_types = ["VIEWS"]). |
| <a name="output_dataset_id"></a> [dataset\_id](#output\_dataset\_id) | BigQuery dataset ID of the consumer dataset. |
| <a name="output_dataset_location"></a> [dataset\_location](#output\_dataset\_location) | BigQuery location of the consumer dataset. |
| <a name="output_job_user_members"></a> [job\_user\_members](#output\_job\_user\_members) | All IAM principals that require roles/bigquery.jobUser on project\_id to query the views (dataset\_readers plus the reader service account when created). Wire this list into an authoritative project IAM policy when grant\_job\_user = false. |
| <a name="output_reader_service_account_email"></a> [reader\_service\_account\_email](#output\_reader\_service\_account\_email) | Email address of the created reader service account, or null when create\_reader\_service\_account = false. |
| <a name="output_views"></a> [views](#output\_views) | Map of created BigQuery views (keyed by "standard" and "detailed") with each view's resource id and table\_id. Empty map when create\_views = false. |
<!-- END_TF_DOCS -->

## Using this module with an AI agent

Altissimo publishes an [agent skill](https://github.com/altissimo-hq/agent-skills) for its
Terraform modules. It teaches AI coding agents how this module behaves, what to check
before an apply, how to upgrade it, and how to report a problem.

- **Claude Code:** `/plugin marketplace add altissimo-hq/agent-skills`, then
  `/plugin install terraform-modules@altissimo-skills`
- **Codex:** `codex plugin marketplace add https://github.com/altissimo-hq/agent-skills.git`,
  then `codex plugin add terraform-modules@altissimo-skills`
- **Other agents:** see the [agent-skills README](https://github.com/altissimo-hq/agent-skills#readme).
