variable "project_id" {
  type = string
}

variable "location_id" {
  type    = string
  default = "eur3"
}

resource "google_firestore_database" "default" {
  project     = var.project_id
  name        = "(default)"
  location_id = var.location_id
  type        = "FIRESTORE_NATIVE"
}

output "database_name" {
  value = google_firestore_database.default.name
}