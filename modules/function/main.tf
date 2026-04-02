variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "function_name" {
  type = string
}

variable "source_bucket_name" {
  type = string
}

variable "config_bucket_name" {
  type = string
}

variable "screenshots_bucket_name" {
  type = string
}

variable "config_file" {
  type    = string
  default = "urls.json"
}

variable "collection_name" {
  type    = string
  default = "monitor_results"
}

variable "runtime" {
  type    = string
  default = "python312"
}

variable "entry_point" {
  type    = string
  default = "app"
}

variable "source_dir" {
  type = string
}

data "archive_file" "function_source" {
  type        = "zip"
  source_dir  = var.source_dir
  output_path = "/tmp/${var.function_name}.zip"
}

resource "google_storage_bucket_object" "function_archive" {
  name   = "${var.function_name}.zip"
  bucket = var.source_bucket_name
  source = data.archive_file.function_source.output_path
}

resource "google_service_account" "function_sa" {
  account_id   = replace(var.function_name, "_", "-")
  display_name = "Service Account for ${var.function_name}"
}

resource "google_project_iam_member" "firestore_access" {
  project = var.project_id
  role    = "roles/datastore.user"
  member  = "serviceAccount:${google_service_account.function_sa.email}"
}

resource "google_project_iam_member" "storage_access" {
  project = var.project_id
  role    = "roles/storage.objectViewer"
  member  = "serviceAccount:${google_service_account.function_sa.email}"
}

resource "google_project_iam_member" "logging_access" {
  project = var.project_id
  role    = "roles/logging.logWriter"
  member  = "serviceAccount:${google_service_account.function_sa.email}"
}

resource "google_cloudfunctions2_function" "function" {
  name     = var.function_name
  location = var.region
  project  = var.project_id

  build_config {
    runtime     = var.runtime
    entry_point = var.entry_point

    source {
      storage_source {
        bucket = var.source_bucket_name
        object = google_storage_bucket_object.function_archive.name
      }
    }
  }

  service_config {
    available_memory               = "256M"
    timeout_seconds                = 60
    max_instance_count             = 1
    ingress_settings               = "ALLOW_ALL"
    all_traffic_on_latest_revision = true
    service_account_email          = google_service_account.function_sa.email

    environment_variables = {
      BUCKET_NAME             = var.config_bucket_name
      CONFIG_FILE             = var.config_file
      COLLECTION_NAME         = var.collection_name
      SCREENSHOTS_BUCKET_NAME = var.screenshots_bucket_name
      OCR_MODE                = "TEXT_DETECTION"
    }
  }
}

resource "google_cloud_run_service_iam_member" "invoker" {
  location = google_cloudfunctions2_function.function.location
  service  = google_cloudfunctions2_function.function.name
  role     = "roles/run.invoker"
  member   = "allUsers"
}

output "function_name" {
  value = google_cloudfunctions2_function.function.name
}

output "function_url" {
  value = google_cloudfunctions2_function.function.service_config[0].uri
}