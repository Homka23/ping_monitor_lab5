variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "job_name" {
  type = string
}

variable "schedule" {
  type    = string
  default = "*/5 * * * *"
}

variable "function_url" {
  type = string
}

resource "google_cloud_scheduler_job" "monitor_job" {
  project   = var.project_id
  region    = var.region
  name      = var.job_name
  schedule  = var.schedule
  time_zone = "Europe/Kyiv"

  http_target {
    uri         = var.function_url
    http_method = "POST"

    headers = {
      "Content-Type" = "application/json"
    }

    body = base64encode(jsonencode({
      trigger = "scheduler"
    }))
  }
}

output "scheduler_job_name" {
  value = google_cloud_scheduler_job.monitor_job.name
}