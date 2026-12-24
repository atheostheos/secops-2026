resource "yandex_storage_bucket" "devsecops-tfstate" {
  bucket                = var.bucket_name
  folder_id             = var.folder_id
  default_storage_class = "STANDARD"

  anonymous_access_flags {
    read        = false
    list        = false
    config_read = false
  }

  versioning {
    enabled = true
  }

  lifecycle_rule {
    id      = "expire-old-state-versions"
    enabled = true

    noncurrent_version_expiration {
      days = 30
    }
  }
}
