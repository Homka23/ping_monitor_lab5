terraform {
  required_providers {
    google-beta = {
      source = "hashicorp/google-beta"
    }
  }
}

variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "api_id" {
  type = string
}

variable "gateway_id" {
  type = string
}

variable "backend_url" {
  type = string
}

locals {
  openapi_spec = <<EOT
swagger: "2.0"
info:
  title: "Ping Monitor API"
  description: "API for monitor status and OCR screenshot analysis"
  version: "1.0.0"
schemes:
  - https
produces:
  - application/json
paths:
  /monitor/status:
    get:
      operationId: getMonitorStatus
      x-google-backend:
        address: "${var.backend_url}"
        path_translation: CONSTANT_ADDRESS
      responses:
        200:
          description: OK
    post:
      operationId: runMonitorCheck
      x-google-backend:
        address: "${var.backend_url}"
        path_translation: CONSTANT_ADDRESS
      responses:
        200:
          description: OK

  /monitor/{url}/screenshot:
    post:
      operationId: runScreenshotOcr
      parameters:
        - name: url
          in: path
          required: true
          type: string
      x-google-backend:
        address: "${var.backend_url}"
        path_translation: APPEND_PATH_TO_ADDRESS
      responses:
        200:
          description: OK
EOT
}

resource "google_api_gateway_api" "api" {
  provider = google-beta
  project  = var.project_id
  api_id   = var.api_id
}

resource "google_api_gateway_api_config" "api_cfg" {
  provider      = google-beta
  project       = var.project_id
  api           = google_api_gateway_api.api.api_id
  api_config_id = "${var.api_id}-cfg"

  openapi_documents {
    document {
      path     = "openapi.yaml"
      contents = base64encode(local.openapi_spec)
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "google_api_gateway_gateway" "gateway" {
  provider   = google-beta
  project    = var.project_id
  region     = "europe-west1"
  gateway_id = var.gateway_id
  api_config = google_api_gateway_api_config.api_cfg.id
}

output "gateway_default_hostname" {
  value = google_api_gateway_gateway.gateway.default_hostname
}

output "gateway_url" {
  value = "https://${google_api_gateway_gateway.gateway.default_hostname}"
}