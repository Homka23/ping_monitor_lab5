terraform {
  required_version = ">= 1.5.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }

    google-beta = {
      source  = "hashicorp/google-beta"
      version = "~> 6.0"
    }

    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.4"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

provider "google-beta" {
  project = var.project_id
  region  = var.region
}

module "storage" {
  source     = "../../modules/storage"
  project_id = var.project_id
  region     = var.region
  prefix     = var.prefix
}

module "database" {
  source      = "../../modules/database"
  project_id  = var.project_id
  location_id = "eur3"
}

module "function" {
  source                  = "../../modules/function"
  project_id              = var.project_id
  region                  = var.region
  function_name           = "${var.prefix}-monitor-fn"
  source_bucket_name      = module.storage.source_bucket_name
  config_bucket_name      = module.storage.config_bucket_name
  screenshots_bucket_name = "khomutnyk-anna-22-screenshots-bucket"
  config_file             = "urls.json"
  collection_name         = "ocr_results"
  source_dir              = "${path.root}/../../src"
}

module "api_gateway" {
  source      = "../../modules/api_gateway"
  project_id  = var.project_id
  region      = var.region
  api_id      = "${var.prefix}-api"
  gateway_id  = "${var.prefix}-gw"
  backend_url = module.function.function_url

  providers = {
    google-beta = google-beta
  }
}

module "scheduler" {
  source       = "../../modules/scheduler"
  project_id   = var.project_id
  region       = var.region
  job_name     = "${var.prefix}-scheduler"
  function_url = module.function.function_url
}