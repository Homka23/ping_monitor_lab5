variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "prefix" {
  type = string
}

resource "google_storage_bucket" "source_bucket" {
  name                        = "${var.prefix}-src-bucket"
  location                    = var.region
  project                     = var.project_id
  uniform_bucket_level_access = true
  force_destroy               = true
}

resource "google_storage_bucket" "config_bucket" {
  name                        = "${var.prefix}-config-bucket"
  location                    = var.region
  project                     = var.project_id
  uniform_bucket_level_access = true
  force_destroy               = true
}

resource "google_storage_bucket" "logs_bucket" {
  name                        = "${var.prefix}-logs-bucket"
  location                    = var.region
  project                     = var.project_id
  uniform_bucket_level_access = true
  force_destroy               = true
}

resource "google_storage_bucket_object" "urls_config" {
  name   = "urls.json"
  bucket = google_storage_bucket.config_bucket.name
  source = "${path.root}/../../config/urls.json"
}

resource "google_project_iam_member" "log_writer" {
  project = var.project_id
  role    = "roles/storage.objectCreator"
  member  = google_logging_project_sink.logs_sink.writer_identity
}

resource "google_logging_project_sink" "logs_sink" {
  name                   = "${var.prefix}-logs-sink"
  destination            = "storage.googleapis.com/${google_storage_bucket.logs_bucket.name}"
  unique_writer_identity = true
}

output "source_bucket_name" {
  value = google_storage_bucket.source_bucket.name
}

output "config_bucket_name" {
  value = google_storage_bucket.config_bucket.name
}

output "logs_bucket_name" {
  value = google_storage_bucket.logs_bucket.name
}