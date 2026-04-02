output "function_url" {
  value = module.function.function_url
}

output "gateway_url" {
  value = module.api_gateway.gateway_url
}

output "config_bucket_name" {
  value = module.storage.config_bucket_name
}

output "logs_bucket_name" {
  value = module.storage.logs_bucket_name
}

output "scheduler_job_name" {
  value = module.scheduler.scheduler_job_name
}

output "screenshots_bucket_name" {
  value = "khomutnyk-anna-22-screenshots-bucket"
}