terraform {
  backend "gcs" {
    bucket = "khomutnyk-anna-22-tfstate"
    prefix = "khomutnyk-anna-22/ping-monitor/dev"
  }
}